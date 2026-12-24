extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/intermission.gd
var failures := 0
var picked: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _key(key: Key, echo := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		event.echo = down and echo
		root.push_input(event, true)


func _click(pos: Vector2, twice := false) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.double_click = down and twice
		root.push_input(event, true)


func _run() -> void:
	var gm := root.get_node("GameManager")
	var chars := CharacterSystem.new()
	root.add_child(chars)
	gm.start_new_game(chars.get_character_by_id("schnauzer"), 0, 218, "revolver")
	gm.go_to_game()
	await scene_changed
	await _pause(current_scene)
	_rarity(current_scene)
	await _level(current_scene)
	print("Intermission checks failed: ", failures)
	quit(int(failures > 0))


func _pause(game) -> void:
	var ui = game.pause_menu
	var bag = game.shop_manager.owned_items
	var grid = ui._items_container
	var scroll = ui._items_scroll
	_key(KEY_ESCAPE)
	for i in 4: await process_frame
	var small: Vector2 = ui._center_panel.size
	_check(ui._dog_name.text == "胡椒" and ui._portrait.texture != null, "active dog on pause")
	_check(ui._resume_button.has_focus() and small.x < 800, "compact initial loadout")
	_check(ui._signature_slot.size.x >= 312 and ui._signature_slot.size.y >= 68, "space for keepsake")
	_key(KEY_ESCAPE)
	for item in game.item_database.get_all_items():
		bag.append(item)
	_key(KEY_ESCAPE)
	for i in 4: await process_frame
	_check(ui._center_panel.size.x > small.x, "expand for three columns")
	for i in bag.size():
		var labels = grid.get_child(i).find_children("*", "Label", true, false)
		var title = labels.filter(func(lbl): return lbl.text == bag[i].display_name)[0]
		_check(title.get_theme_color("font_color") == ui.A.TIERS[bag[i].tier], "item rarity " + bag[i].id)
	var first := grid.get_child(0).get_global_rect() as Rect2
	_click(first.position + Vector2(16, 24))
	_check(ui._link_panel.visible and bag[0].display_name in ui._link_panel._title.text, "click item icon")
	_key(KEY_ESCAPE)
	_check(paused and grid.get_child(0).get_node("Inspect").has_focus(), "return to whole card")
	ui._resume_button.grab_focus()
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_TAB)
	for frame in 2: await process_frame
	_check(grid.get_child(6).get_node("Inspect").has_focus(), "inspect from first visible row")
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	for frame in 2: await process_frame
	var card = grid.get_child(13)
	_check(card.get_node("Inspect").has_focus() and scroll.get_global_rect().encloses(card.get_global_rect()),
			"arrow keys scroll full cards into view")
	_key(KEY_ENTER)
	_check(ui._link_panel.visible and bag[13].display_name in ui._link_panel._title.text, "inspect by keyboard")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	bag.clear()
	_check(not paused, "return to wave")


func _rarity(game) -> void:
	var ui = game.level_up_ui
	var options := []
	for i in 4:
		options.append(game.level_up_manager._templates_by_tier[i].attack_speed)
	ui.show_options(2, options, game.player.attribute_system, game.player.weapon_manager, true)
	for i in 4:
		var btn = ui._option_buttons[i]
		var label = btn.get_child(4)
		var color: Color = ui.A.TIERS[i]
		_check(ui.A.RARITY[i] in label.text and "T%d" % (i+1) in label.text, "quality and tier")
		_check(label.get_theme_color("font_color") == color and btn.get_child(2).get_theme_color("font_color") == color,
				"upgrade rarity %d" % i)
	ui.hide()


func _level(game) -> void:
	var ui = game.level_up_ui
	var cards: Array = ui._option_buttons
	ui.upgrade_chosen.connect(func(index): picked.append(index))
	game.level_up_manager.add_xp(33)
	game.wave_manager._complete_wave()
	game._sweep.finish()
	await process_frame
	_check(paused and cards[0].has_focus() and "3 次" in ui._remaining.text, "show pending picks")
	_key(KEY_LEFT)
	_key(KEY_DOWN)
	_check(ui._reroll_button.has_focus(), "navigate to reroll")
	_key(KEY_UP)
	_check(cards[3].has_focus(), "return to same column")
	_key(KEY_R)
	_check(cards[3].has_focus() and ui._reroll_button.disabled, "reroll retains column")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_key(KEY_4)
	for i in 15: await process_frame
	_check(picked == [0] and "2 次" in ui._remaining.text, "enter picks once and advances")
	var motion := InputEventMouseMotion.new()
	motion.position = cards[2].get_global_rect().get_center()
	root.push_input(motion, true)
	_check(cards[2].has_focus(), "mouse retakes focus")
	_click(motion.position)
	for i in 15: await process_frame
	_click(motion.position, true)
	_key(KEY_3, true)
	for i in 15: await process_frame
	_check(picked == [0, 2] and ui.visible and ui._remaining.text == "", "double click and echo skip no levels")
	_key(KEY_2)
	for i in 15: await process_frame
	_check(picked == [0, 2, 1] and not ui.visible and game.shop_ui.visible, "number key reaches shop")
