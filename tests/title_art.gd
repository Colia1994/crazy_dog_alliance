# godot --headless --fixed-fps 60 --script res://tests/title_art.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	var sprites := root.get_node("SpriteGenerator")
	root.get_node("GameManager").go_to_main_menu()
	await scene_changed
	await process_frame
	var menu = current_scene
	_check(menu._start_btn.has_focus(), "start has default focus")
	_press(KEY_RIGHT)
	_check(menu._quit_btn.has_focus(), "right reaches quit")
	_press(KEY_LEFT)
	_press(KEY_DOWN)
	_check(menu._music_btn.has_focus(), "down reaches music")
	_press(KEY_UP)
	_check(menu._start_btn.has_focus(), "up returns to start")

	var moved := {}
	var blinked := {}
	var initial := {}
	for id in ["well_rounded","apprentice","ranger"]:
		var dog: TextureRect = menu._dogs[id]
		_check(dog.texture != null and dog.texture == sprites.get_sprite("dog_" + id), id + " open eyes")
		_check(dog.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, id + " smooth sampling")
		initial[id] = dog.get_transform()
	seed(257)
	var expected := randi()
	seed(257)
	for frame in 180:
		menu._process(1.0/60.0)
		for id in initial:
			var dog: TextureRect = menu._dogs[id]
			if not dog.get_transform().is_equal_approx(initial[id]):
				moved[id] = true
			if dog.texture != null and dog.texture == sprites.get_sprite("blink_" + id) and not blinked.has(id):
				_check(not frame in blinked.values(), id + " blinks independently")
				blinked[id] = frame
			var bounds := dog.get_global_transform() * Rect2(Vector2.ZERO,dog.size)
			_check(menu.get_global_rect().encloses(bounds), id + " stays on screen")
			_check(not bounds.intersects(menu._quit_btn.get_global_rect()), id + " clears controls")
	_check(moved.size() == 3 and blinked.size() == 3, "each teammate moves and blinks")
	_check(randi() == expected, "animations preserve gameplay RNG")
	_press(KEY_ENTER)
	await scene_changed
	_check(current_scene._buttons_by_id.size() == 11, "enter starts character selection")
	print("Title art checks failed: ", failures)
	quit(1 if failures else 0)
