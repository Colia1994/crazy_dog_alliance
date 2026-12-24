extends SceneTree

# Drive the actual roster, pause menu, shop transactions and replay. Replace only
# the waiting time and the offers so that every threshold is reproducible.
const Keepsake := preload("res://scripts/core/keepsake.gd")
const A := GameEnums.Attribute
var failures := 0
var manager: Node
var sprites: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _view(view, id: String, active: bool) -> void:
	var info := Keepsake.describe(id, [], 1, 1)
	var icon: Texture2D = sprites.get_sprite("keepsake_" + id)
	_check(view.is_visible_in_tree() and icon != null and view._icon.texture == icon, id + " keepsake art")
	_check(info.name in view._name.text and ("已生效" in view._name.text) == active, id + " active label")
	_check(info.condition in view._effect.text and info.effect in view._effect.text, id + " condition and effect")
	for node in [view._icon, view._name, view._effect]:
		_check(view.get_global_rect().encloses(node.get_global_rect()), id + " keepsake inside card")


func _state(active: bool) -> void:
	var game = current_scene
	var id: String = manager.current_character.id
	var rule: Dictionary = Keepsake.RULES[id]
	_check(game._keepsake.active == active and game._keepsake.name == rule.name, id + " live state")
	var mods: Array = game.player.attribute_system._modifiers[rule.attr]
	var entries := mods.filter(func(mod): return mod.source == Keepsake.SOURCE)
	_check(entries.size() == int(active) and (not active or entries[0].value == rule.value), id + " bonus exactly once")
	_check(game.shop_manager.owned_items.is_empty(), id + " outside the inventory")
	if game.shop_ui.visible:
		_view(game.shop_ui._keepsake, id, active)
	else:
		game._toggle_pause()
		_view(game.pause_menu._keepsake, id, active)
		game._toggle_pause()
		_check(not paused, id + " resume")


func _start(id: String) -> void:
	manager.go_to_character_select()
	await scene_changed
	current_scene._buttons_by_id[id].grab_focus()
	current_scene.set_run_seed(218)
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	_check(manager.current_character.id == id and manager.current_wave == 1, id + " fresh run")
	_state(false)


func _buy(id: String, tier := 0) -> void:
	var game = current_scene
	var slot = game.shop_manager.get_slot(0)
	slot.item_data = game.item_database.get_weapon_by_id(id)
	slot.item_tier = tier
	slot.is_weapon = true
	slot.price = 10
	game._refresh_shop_ui()
	var wallet: int = game.economy_manager.get_materials()
	game.shop_ui._offers[0].buy.pressed.emit()
	_check(game.economy_manager.get_materials() == wallet - 10, "bought " + id)


func _sell(index: int) -> void:
	var shop = current_scene.shop_ui
	shop._equipped[index].sell.pressed.emit()
	_check(shop._confirm_sale.visible and current_scene._keepsake.active, "sale preview preserves bonus")
	shop._confirm_sale.pressed.emit()
	_state(false)


func _run() -> void:
	manager = root.get_node("GameManager")
	manager.progress.wins = {"schnauzer":true, "ranger":true, "mage":true, "engineer":true}
	sprites = root.get_node("SpriteGenerator")
	manager.go_to_character_select()
	await scene_changed
	var roster = current_scene
	_check(roster._buttons_by_id.size() == 16, "full roster")
	for id in roster._buttons_by_id:
		roster._buttons_by_id[id].grab_focus()
		await process_frame
		_view(roster._keepsake, id, false)
		_check(not roster._keepsake.get_rect().intersects(roster._cost.get_rect()), id + " clears restrictions")
	roster._buttons_by_id.schnauzer.grab_focus()
	var hover := InputEventMouseMotion.new()
	hover.position = roster._buttons_by_id.well_rounded.get_global_rect().get_center()
	hover.relative = Vector2(4, 2)
	root.push_input(hover, true)
	_view(roster._keepsake, "well_rounded", false)
	_check(roster._selected_character.id == "schnauzer", "hover only previews the other keepsake")
	for id in Keepsake.RULES:
		if id in ["schnauzer", "ranger", "well_rounded", "apprentice"]:
			continue
		await _start(id)
		current_scene.wave_manager._complete_wave()
		current_scene._sweep.finish()
		_state(false)
	await _pepper()
	await _reverse_merge()
	await _pair()
	await _waves()
	await _levels()
	print("Keepsake flow checks failed: ", failures)
	quit(int(failures > 0))


func _pepper() -> void:
	await _start("schnauzer")
	var game = current_scene
	var attrs: AttributeSystem = game.player.attribute_system
	game.wave_manager._complete_wave()
	game._sweep.finish()
	game.economy_manager.add_materials(60)
	_buy("revolver")
	_state(false)
	_buy("revolver", 1)
	_state(true)
	_check(game.player.weapon_manager.weapons[0].tier == 2 and attrs.get_attribute(A.CRIT_CHANCE) == 16, "T3 unlocks comb")
	game.shop_ui._open_attribute(A.CRIT_CHANCE)
	var panel = game.shop_ui._attribute_panel
	var cells := {}
	for cell in panel._sources.get_children():
		cells[cell.get_child(0).text] = cell.get_child(1).text
	_check(cells.get("专属") == "+4%" and cells.get("角色") == "+12%", "comb has a separate source")
	panel.close()
	_buy("knife")
	_state(true)
	_sell(0)
	_check(attrs.get_attribute(A.CRIT_CHANCE) == 12, "selling only T3 preserves base critical chance")


func _reverse_merge() -> void:
	await _start("schnauzer")
	var weapons = current_scene.player.weapon_manager
	var revolver = current_scene.item_database.get_weapon_by_id("revolver")
	_check(weapons.merge_weapon_at(0) and weapons.add_weapon(revolver, 1), "prepare two T2 revolvers")
	_state(false)
	_check(weapons.merge_weapons(1, 0) and weapons.weapons.size() == 1, "merge higher slot into lower")
	_state(true)


func _pair() -> void:
	await _start("ranger")
	var game = current_scene
	game.wave_manager._complete_wave()
	game._sweep.finish()
	game.economy_manager.add_materials(60)
	_buy("laser_gun")
	_state(false)
	_buy("revolver")
	_state(true)
	var attrs: AttributeSystem = game.player.attribute_system
	_check(attrs.get_attribute(A.SPEED) == 5 and attrs.get_attribute(A.CRIT_CHANCE) == 4, "disc and pair stack")
	_sell(2)
	_check(attrs.get_attribute(A.SPEED) == 0 and attrs.get_attribute(A.CRIT_CHANCE) == 0, "pair removed")


func _waves() -> void:
	await _start("well_rounded")
	var game = current_scene
	for wave in range(1, 5):
		var before: int = game.economy_manager.get_materials()
		game.wave_manager._complete_wave()
		game._sweep.finish()
		_state(wave >= 4)
		var earned: int = game.economy_manager.get_materials() - before
		_check(earned == (10 if wave == 4 else 8), "bowl payout at wave %d" % wave)
		game.shop_ui._next_wave_button.pressed.emit()
		_state(wave + 1 >= 4)


func _levels() -> void:
	await _start("apprentice")
	var game = current_scene
	for level in range(2, 6):
		game.player.xp_collected.emit(game.level_up_manager.xp_to_next_level())
		_state(level >= 5)
	_check(game.player.attribute_system.get_attribute(A.ATTACK_SPEED) == 5, "spring active before pending choices")
	game.wave_manager._complete_wave()
	game._sweep.finish()
	for i in 4:
		game.level_up_ui.upgrade_chosen.emit(0)
	_check(game.shop_ui.visible, "upgrades complete")
	_state(true)
	game.shop_ui._next_wave_button.pressed.emit()
	game._end_run(false)
	for frame in 16:
		await process_frame
	game.game_over_ui._replay_btn.pressed.emit()
	await scene_changed
	_state(false)
	_check(manager.current_level == 1 and manager.current_wave == 1
		and current_scene.player.attribute_system.get_attribute(A.ATTACK_SPEED) == 0, "reset at replay")
