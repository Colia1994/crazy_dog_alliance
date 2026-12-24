# godot --headless --fixed-fps 60 --script res://tests/match_modals.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _escape() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event, true)


func _tap(button: Button) -> void:
	var position := button.get_global_rect().get_center()
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = position
		touch.pressed = down
		root.push_input(touch, true)
		var click := InputEventMouseButton.new()
		click.device = InputEvent.DEVICE_ID_EMULATION
		click.position = position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click, true)


func _run() -> void:
	var gm := root.get_node("GameManager")
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	var shop = game.shop_ui
	var menu = game.pause_menu
	var stats = menu._attribute_panel
	_check(shop._offers.is_empty() and game.level_up_ui._option_buttons.is_empty()
			and game.game_over_ui._card == null, "defer hidden cards at match entry")
	for panel in [stats, menu._link_panel, shop._attribute_panel, shop._link_panel]:
		_check(panel.is_inside_tree() and panel.get_child_count() == 0, "only mount the empty panel at entry")

	game._pause_game()
	_check(menu._resume_button.has_focus(), "immediate pause")
	menu._attribute_button.grab_focus()
	menu._attribute_button.pressed.emit()
	var back = stats._back
	_check(stats.visible and stats._buttons[0].has_focus(), "first open focuses the initial stat")
	_escape()
	_check(not stats.visible and menu._attribute_button.has_focus(), "Esc returns to the opener")
	menu._attribute_button.pressed.emit()
	_check(stats._back == back and stats._buttons.size() == 16, "reuse attributes")
	await process_frame
	_tap(stats._back)
	_check(not stats.visible and menu._attribute_button.has_focus(), "back button restores focus")
	await process_frame
	_check(shop._offers.is_empty(), "no shop work while paused")
	game._resume_game()
	for frame in 20:
		var count: int = shop._offers.size()
		await process_frame
		_check(shop._offers.size() <= count + 1, "spread offer creation across frames")
	_check(not shop.is_processing() and shop._offers.size() == 4 and shop._bag_buttons.size() == shop.PAGE_SIZE,
			"finish the full shop once, before opening")
	game.wave_manager._complete_wave()
	game._sweep.finish()
	var slot = game.shop_manager.get_slot(0)
	slot.is_weapon = false
	slot.item_data = game.item_database.get_item_by_id("coffee")
	slot.item_tier = slot.item_data.tier
	game._refresh_shop_ui()
	var offer = shop._offers[0]
	var link = shop._link_panel
	offer.link_button.grab_focus()
	offer.link_button.pressed.emit()
	back = link._back
	_check(link.visible and link._back.has_focus() and link.get_index() > offer.panel.get_index(),
			"item details are above the shelves and focused")
	_escape()
	_check(not link.visible and offer.link_button.has_focus(), "Esc returns to the item")
	offer.link_button.pressed.emit()
	_check(link._back == back and link._back.has_focus(), "reuse item details")
	await process_frame
	_tap(link._back)
	_check(not link.visible and offer.link_button.has_focus(), "back button returns to the item")

	gm.start_new_game(null, 0, 219, "fist")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	game.level_up_manager.add_xp(8)
	game.wave_manager._complete_wave()
	game._sweep.finish()
	var level = game.level_up_ui
	_check(level.visible and level._option_buttons.size() == 4 and game.shop_ui._offers.size() == 4,
			"choices and shelves ready when the sweep closes")
	var first = level._option_buttons[0]
	level._reroll_button.pressed.emit()
	_check(first == level._option_buttons[0] and first.has_focus(), "reuse upgrade cards")
	level.hide()
	var result = game.game_over_ui
	result.show_result(false, 1, 2, 3)
	var card = result._card
	result.show_result(false, 1, 4, 3)
	_check(result.visible and result._card == card and result._stats[1].text == "4", "reuse result card")
	print("Match modal checks failed: ", failures)
	quit(int(failures > 0))
