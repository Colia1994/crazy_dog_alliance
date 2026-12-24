# godot --headless --fixed-fps 60 --script res://tests/intermission_latency.gd
# Test the frame at which the UI changes. Timings are diagnostic and exclude rendering.
extends SceneTree

const Links := preload("res://scripts/core/item_links.gd")
var failures := 0
var picks := []
var timings := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _tap(name: String, button: Button) -> void:
	var start := Time.get_ticks_usec()
	button.pressed.emit()
	timings.get_or_add(name, []).append(Time.get_ticks_usec() - start)


func _click(position: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	var gm := root.get_node("GameManager")
	var chars := CharacterSystem.new()
	root.add_child(chars)
	gm.start_new_game(chars.get_character_by_id("schnauzer"), 0, 218, "revolver")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	game.economy_manager.add_materials(100000)
	game.level_up_manager.add_xp(19)
	game.wave_manager._complete_wave()
	game._sweep.finish()
	await process_frame
	var level = game.level_up_ui
	level.upgrade_chosen.connect(func(i): picks.append(i))
	_tap("swap", level._reroll_button)
	_check(level._option_buttons.all(func(b): return b.modulate.a >= 0.8), "swap visible on release")
	for i in 2:
		# The last card overlaps a shop buy button. Touch can repeat without a double-click flag.
		var position: Vector2 = game.shop_ui._offers[i].buy.get_global_rect().get_center()
		_click(position)
		level._option_buttons[3].pressed.emit()
		_check(level._option_buttons[i].modulate.r > 1.0, "picked card highlighted on release")
		var frames := 0
		while picks.size() == i and frames < 20:
			await process_frame
			frames += 1
		print("Upgrade %d frames = %d" % [i + 1, frames])
		_check(frames <= 2 and picks.size() == i + 1 and picks[i] == i, "one pick within two frames")
		if frames <= 2:
			var balance: int = game.economy_manager.get_materials()
			_click(position)
			_check((not level.visible or not level._choosing) and game.economy_manager.get_materials() == balance,
					"repeat tap does not pick the next card or buy through the modal")
	var shop = game.shop_ui
	_check(shop.visible and shop._offers.all(func(o): return o.panel.modulate.a >= 0.8), "shop visible immediately")
	await _shop(game)
	for label in timings:
		var samples: Array = timings[label]
		samples.sort()
		print("%s us n=%d median=%d max=%d" % [label, samples.size(), samples[samples.size()/2], samples[-1]])
	print("Intermission response checks failed: ", failures)
	quit(int(failures > 0))


func _shop(game) -> void:
	var shop = game.shop_ui
	var mgr = game.shop_manager
	var db = game.item_database
	var attrs = game.player.attribute_system
	var weapons = game.player.weapon_manager
	for id in ["fist", "pistol", "laser_gun", "wrench", "smg"]:
		weapons.add_weapon(db.get_weapon_by_id(id))
	for item in db.get_all_items().slice(0, 20):
		mgr.owned_items.append(item)
		attrs.apply_item_bonuses(item)
	_check(weapons.get_weapon_count() == 6 and mgr.owned_items.size() == 20, "late shop fixture")
	for i in 4:
		var slot = mgr.get_slot(i)
		slot.item_data = db.get_item_by_id(["coffee", "hawk_lens", "drum_mag", "focus"][i])
		slot.is_weapon = false
		slot.item_tier = slot.item_data.tier
		slot.price = 10
	game._refresh_shop_ui()
	shop._build_button.pressed.emit()
	_check_links(game)
	var first = shop._offers[0]
	for i in 20:
		_tap("lock", first.lock)
		_check(first.locked == (i % 2 == 0), "lock reflected immediately")
		await process_frame
	var before: int = game.economy_manager.get_materials()
	_tap("buy", first.buy)
	first.buy.pressed.emit()
	_check(game.economy_manager.get_materials() == before - 10 and first.preview.text == "已买下", "one debit with receipt")
	_check_links(game)
	var held = shop._offers[1]
	_tap("lock", held.lock)
	for i in 20:
		_tap("reroll", shop._reroll_button)
		_check(held.locked and held.item.id == "hawk_lens", "keep locked item")
		_check(first.panel.modulate.a >= 0.8, "reroll visible on release")
		await process_frame
	_check_links(game)
	var selected = shop._bag_buttons[1]
	selected.mouse_entered.emit()
	var preview: Dictionary = shop._bag_links
	selected.grab_focus()
	selected.pressed.emit()
	_check(shop._link_panel.visible and is_same(preview, shop._bag_links), "one preview for hover, focus and press")
	shop._link_panel.close()


func _check_links(game) -> void:
	var shop = game.shop_ui
	var attrs = game.player.attribute_system
	var slots = game.player.weapon_manager.weapons
	var bag = game.shop_manager.owned_items
	for offer in shop._offers:
		if offer.item:
			_check(offer.links == Links.describe(offer.item, attrs, slots, bag), "batched links " + offer.item.id)
	var selected = shop._bag[shop._selected_item].data
	_check(shop._bag_links == Links.describe(selected, attrs, slots, bag, true), "bag preview excludes one copy")
