# godot --headless --fixed-fps 60 --script res://tests/shop_locked_reroll.gd
extends SceneTree

const Links := preload("res://scripts/core/item_links.gd")
var game
var ui
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _offer(index: int, data: Resource, tier := 0) -> void:
	var slot = game.shop_manager.get_slot(index)
	slot.item_data = data
	slot.item_tier = tier if data is WeaponData else data.tier
	slot.is_weapon = data is WeaponData
	slot.price = 30
	slot.is_locked = false


func _snapshot() -> Array:
	var result := [ui._materials_label.text, ui._reroll_button.text, ui._reroll_button.disabled]
	for o in ui._offers:
		result.append([o.title.text, o.tier, o.locked, o.kind.text, o.description.text, o.preview.text,
				o.synergy.text, o.link_summary.text, o.links, o.receipt, o.price.text, o.coin.modulate,
				o.buy.disabled, o.buy.text, o.buy.accessibility_name, o.buy.get_theme_font_size("font_size"),
				o.price.get_theme_color("font_color")])
	return result


func _run() -> void:
	root.size = Vector2i(667, 375)
	var gm = root.get_node("GameManager")
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	ui = game.shop_ui
	game.wave_manager._complete_wave()
	game._sweep.finish()
	for i in 20:
		await process_frame
	var shop = game.shop_manager
	var wm = game.player.weapon_manager
	var sword = game.item_database.get_weapon_by_id("sword")
	wm.add_weapon(sword, 0)
	_offer(0, game.item_database.get_item_by_id("coffee"))
	_offer(1, sword, 1)
	_offer(2, wm.weapons[0].data)
	_offer(3, game.item_database.get_item_by_id("hand_wrap"))
	game.economy_manager.set_materials(30)
	game._free_rerolls = 1
	game._refresh_shop_ui()
	var item = ui._offers[0]
	var extra = ui._offers[1]
	var merge = ui._offers[2]
	for i in 3:
		ui._offers[i].lock.pressed.emit()
	var links: Dictionary = item.links
	var panel = extra.panel.get_theme_stylebox("panel")
	var rows := Links.shelf(shop.get_slots(), ui._attrs, wm.weapons, shop.owned_items, 0, true)
	_check(not links.is_empty() and rows.size() == 4 and rows[0].is_empty() and rows[3] == ui._offers[3].links,
			"skip locked preview without shifting unlocked items")
	ui._reroll_button.pressed.emit()
	_check(ui._balance == 30 and item.buy.text == "买下" and extra.buy.text == "另购 T2" and merge.buy.text == "合成 T2",
			"free refresh preserves all purchase actions")
	var cost: int = shop.get_reroll_cost(game._current_wave)
	ui._reroll_button.pressed.emit()
	_check(is_same(item.links, links) and extra.panel.get_theme_stylebox("panel") == panel,
			"locked links and layout reused")
	_check(ui._balance == 30 - cost and item.buy.disabled and extra.buy.disabled and merge.buy.disabled,
			"fee applied to all three locked buttons")
	_check(item.buy.text == "差 %d 材料" % cost and merge.buy.text == "合成差 %d 材料" % cost
			and "另购 T2" in extra.buy.accessibility_name and "合成 T2" in merge.buy.accessibility_name,
			"insufficient funds still distinguish held tiers")
	var before := _snapshot()
	game._refresh_shop_ui()
	_check(_snapshot() == before and not is_same(item.links, links), "equivalent full refresh rebuilds locked previews")
	game.economy_manager.set_materials(500)
	game._refresh_shop_ui()
	links = item.links
	merge.buy.pressed.emit()
	_check(not merge.locked and "已合成 T2" in merge.preview.text and not is_same(links, item.links),
			"purchase clears lock and recalculates remaining offers")
	wm.add_weapon(sword, 0)
	ui.merge_requested.emit(1)
	_check(extra.buy.text == "合成 T3" and "→" in extra.preview.text, "manual merge updates locked T2")
	ui._reroll_button.pressed.emit()
	_check(extra.buy.text == "合成 T3" and not extra.buy.disabled, "refresh keeps updated action")
	ui.weapon_sold.emit(1)
	_check(extra.buy.text == "买下" and "保留" not in extra.preview.text, "sale removes merge hint")
	links = item.links
	game._current_wave += 1
	shop.generate_shop(game._current_wave, 0.0)
	game._refresh_shop_ui()
	_check(item.locked and not is_same(links, item.links), "new wave reevaluates locked cards")
	print("Locked reroll failures: ", failures)
	quit(int(failures != 0))
