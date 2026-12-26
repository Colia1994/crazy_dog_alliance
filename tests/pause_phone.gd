# godot --headless --fixed-fps 60 --script res://tests/pause_phone.gd
extends "res://tests/pause_items.gd"

var ui
var game
var info: Dictionary
var capsule: Dictionary


func _settle() -> void:
	for i in 5:
		await process_frame


func _tap(button: Button) -> void:
	for down in [true, false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.position = button.get_global_rect().get_center()
		press.pressed = down
		press.device = InputEvent.DEVICE_ID_EMULATION
		root.push_input(press, true)


func _check_safe() -> void:
	var xf := root.get_final_transform()
	var safe := Rect2(info.safeArea.left, 0, info.safeArea.right - info.safeArea.left, root.size.y)
	# 胶囊左边还要避开“更多游戏”。下方保持原屏幕宽度。
	var left := float(capsule.left - capsule.height - 12)
	var bottom := float(capsule.top + capsule.height)
	for control in [ui._life, ui._wallet, ui._crew_status, ui._stats_label, ui._weapons_scroll,
			ui._items_scroll, ui._question, ui._cancel, ui._confirm.get_child(-1), ui._resume_button]:
		if not control.is_visible_in_tree():
			continue
		var area: Rect2 = xf * control.get_global_rect()
		_check(safe.encloses(area), "safe area " + str(area))
		_check(area.end.x <= left or area.position.y >= bottom + 4.9, "under capsule " + str(area))
		if control is Label:
			_check(control.get_visible_line_count() == 1, "full line " + control.text)
	_check(ui._wallet.get_global_rect().end.y < ui._weapons_scroll.get_global_rect().position.y,
			"wallet remains above weapons")


func _measure(size: Vector2i, top: int, height: int, data: Dictionary) -> void:
	root.size = size
	await process_frame
	var notch := 0 if size.x == 1024 else 47
	info = {"windowWidth":size.x, "windowHeight":size.y,
			"safeArea":{"left":notch, "right":size.x-notch}}
	capsule = {"left":size.x - 100, "top":top, "height":height}
	ui._fit_phone({}, {})
	ui.show_pause(data)
	await _settle()
	var area: Rect2 = ui._center_panel.get_global_rect()
	var resume: Rect2 = ui._resume_button.get_global_rect()
	var wallet: Rect2 = ui._wallet.get_global_rect()
	ui._fit_phone(info, capsule)
	await _settle()
	_check_safe()
	_check(ui._center_panel.get_global_rect() == area and ui._resume_button.get_global_rect() == resume,
			"wallet clearance never moves the panel or resume")
	if size.x > 667:
		_check(ui._wallet.get_global_rect() == wallet, "wide layout does not shift")
	_check(ui._crew_status.text == "本波直击 12345 次，远射增伤 10342 次", "poodle counters")
	_check_weapons(ui._weapons_container, game.player.weapon_manager.weapons)
	var list = ui._items_container
	var scroll = ui._items_scroll
	_check(scroll.get_global_rect().grow(1).encloses(list.get_child(5).get_global_rect()), "two item rows")
	for action in ui._footer.get_children():
		if not action is Button or action.text not in ["重新开局", "重选队员"]:
			continue
		_tap(action)
		await _settle()
		_check(ui._confirm.visible and ui._reselect == (action.text == "重选队员"), "correct confirmation")
		_check_safe()
		_tap(ui._cancel)
		await _settle()
		_check(paused and ui._footer.visible and ui._resume_button.has_focus(), "cancel restores focus")
		_check_safe()
	for i in list.get_child_count():
		_key(KEY_DOWN)
	await _settle()
	_check(scroll.scroll_vertical > 0 and scroll.get_global_rect().grow(1).encloses(list.get_child(-1).get_global_rect()),
			"last item in view")
	print("Pause layout ", size, " capsule bottom ", top + height, " wallet ", root.get_final_transform() * ui._wallet.get_global_rect())
	if top == 20:
		for invalid in [{}, {"top":100, "left":size.x - 100, "height":36}]:
			ui._fit_phone(info, invalid)
			await _settle()
			_check(ui._wallet.get_global_rect() == wallet, "empty or stale capsule restores layout")
			ui._fit_phone(info, capsule)
			await _settle()
			_check_safe()


func _run() -> void:
	var gm = root.get_node("GameManager")
	var dogs := CharacterSystem.new()
	root.add_child(dogs)
	gm.start_new_game(dogs.get_character_by_id("hunter"), 0, 265, "laser_gun")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	ui = game.pause_menu
	root.size = Vector2i(667, 375)
	game._start_wave(2)
	game.spawner.set_physics_process(false)
	game.wave_manager.set_clock_enabled(false)
	game._on_wave_timer_updated(game._tree_roll.remaining - 0.01)
	game._snack_tree.try_unzip(0, 0.58)
	game._trial_pin.get_parent()._on_body_entered(game.player)
	game._pause_game()
	await _settle()
	_check(game._borrowed and game._build_pause_data().items.is_empty(), "trial is not permanent inventory")
	game._return_trial()
	var db = game.item_database
	for id in ["twin_fang", "rubber_ball", "wrench", "pistol", "shotgun"]:
		game.player.weapon_manager.add_weapon(db.get_weapon_by_id(id))
	var items = game.shop_manager.owned_items
	items.append(db.get_item_by_id("return_disc"))
	items.append_array(db.get_all_items().slice(0, 18))
	game._attribute_system.direct_hits = 12345
	game._attribute_system.sniper_hits = 10342
	var data: Dictionary = game._build_pause_data()
	_check(data.items[0].id == "return_disc" and data.weapons.size() == 6, "permanent toy and six weapons")
	data.merge({"wave":1234, "hp":9999, "max_hp":12345, "materials":1234567}, true)
	await _measure(Vector2i(667, 375), 8, 32, data)
	await _measure(Vector2i(667, 375), 20, 36, data)
	await _measure(Vector2i(844, 390), 8, 32, data)
	await _measure(Vector2i(1024, 768), 8, 32, data)
	print("Pause phone failures: ", failures)
	quit(int(failures > 0))
