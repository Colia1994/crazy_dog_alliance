extends SceneTree

var failures := 0
var roster


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _move(point: Vector2, relative: Vector2, touch := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = relative
	if touch:
		event.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(event, true)


func _press(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.pressed = down
	root.push_input(event, true)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _only(id: String) -> void:
	_check(roster._selected_character.id == id, "actual selection " + id)
	for key in roster._buttons_by_id:
		var tile: Button = roster._buttons_by_id[key]
		var selected: bool = key == id
		_check(tile.get_global_rect().encloses(roster._marker.get_global_rect()) == selected, "badge " + key)
		var state := "pressed" if tile.is_pressed() else ("hover" if tile.is_hovered() else "normal")
		var style: StyleBoxFlat = tile.get_theme_stylebox(state)
		_check((style.border_width_left > 0) == selected and (style.shadow_size > 0) == selected,
				"unique selection border and glow on " + key + " " + state)
		if tile.has_focus() and not selected:
			var focus: StyleBoxFlat = tile.get_theme_stylebox("focus")
			_check(focus.border_width_left == 0 and focus.border_width_bottom > 0, "distinct focus cue")


func _run() -> void:
	var manager := root.get_node("GameManager")
	manager.progress = manager.Progress.new()
	root.size = Vector2i(844, 390)
	manager.go_to_main_menu()
	await scene_changed
	await process_frame
	# 点击首页的「挑选队员」后，松手的位置落在新页面的毛毛卡片上。
	var point: Vector2 = current_scene._start_btn.get_global_rect().get_center()
	_press(point, true)
	_press(point, false)
	await scene_changed
	roster = current_scene
	await process_frame
	var dogs: Dictionary = roster._buttons_by_id
	_move(point, Vector2.ZERO)
	_check(dogs.entrepreneur.is_hovered(), "pointer rests on a second tile")
	_check(roster._shown == roster._selected_character, "stationary pointer cannot preview")
	_move(point, Vector2.RIGHT, true)
	_check(roster._shown == roster._selected_character, "emulated touch cannot preview")
	_only("well_rounded")
	_move(point, Vector2.RIGHT)
	_check(roster._shown.id == "entrepreneur" and "预览" in roster._breed.text, "explicit mouse preview")
	_only("well_rounded")
	_press(point, true)
	_only("well_rounded")
	_press(point, false)
	_only("entrepreneur")
	_check("预览" not in roster._breed.text, "preview ends on selection")
	_key(KEY_RIGHT)
	_only("chunky")
	_key(KEY_DOWN)
	_check(roster._shown.id == "samoyed" and "未解锁" in roster._breed.text, "locked focus")
	_only("chunky")
	_key(KEY_ESCAPE)
	_only("chunky")
	_key(KEY_R)
	_check(roster._selected_character.id != "chunky", "random changes the actual selection")
	_only(roster._selected_character.id)
	print("Single roster highlight failures: ", failures)
	quit(int(failures != 0))
