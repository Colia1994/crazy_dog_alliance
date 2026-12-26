# godot --headless --fixed-fps 60 --script res://tests/sound_controls.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(6.0).timeout.connect(func(): quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)


func _pointer(point: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = down
	root.push_input(touch, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.pressed = down
	event.position = point
	root.push_input(event, true)


func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	_pointer(point, true)
	_pointer(point, false)


func _slide(slider: HSlider, end: float) -> void:
	var bounds := slider.get_global_rect()
	_pointer(bounds.get_center(), true)
	var event := InputEventMouseMotion.new()
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = Vector2(bounds.position.x + end * bounds.size.x, bounds.get_center().y)
	event.relative = event.position - bounds.get_center()
	var drag := InputEventScreenDrag.new()
	drag.position = event.position
	drag.relative = event.relative
	root.push_input(drag, true)
	root.push_input(event, true)
	_pointer(event.position, false)


func _run() -> void:
	var gm := root.get_node("GameManager")
	var sound := root.get_node("Soundtrack")
	sound._start()
	gm.go_to_main_menu()
	await scene_changed
	await process_frame
	var menu = current_scene
	var panel = menu._sound_panel
	_check("声音" in menu._music_btn.text and menu._start_btn.has_focus(), "master switch and initial focus")
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_check(menu._sound_button.has_focus(), "keyboard reaches sound settings")
	_key(KEY_ENTER)
	for i in 3: await process_frame
	_check(panel.visible and panel._music.has_focus(), "first focus is music")
	_check(panel._music.value == sound.music_percent and panel._effects.value == sound.effects_percent,
			"initial volumes")
	_check(panel._music.size.x > 320 and panel._effects.size.y >= 60, "touch targets")
	for i in 2 * (4 + panel._options.size()):
		_key(KEY_TAB)
		_check(panel.is_ancestor_of(root.gui_get_focus_owner()), "tab stays in overlay")
	_check(panel._music.has_focus(), "two tab cycles return to music")
	_key(KEY_DOWN)
	_check(panel._effects.has_focus(), "arrow navigates to effects")
	_key(KEY_LEFT)
	_check(sound.effects_percent < sound.DEFAULT_EFFECTS and sound.music_percent == sound.DEFAULT_MUSIC,
			"keyboard changes only effects")
	_check(sound._attacks._cursor == 1, "keyboard release previews one effect")
	_slide(panel._music, -0.1)
	_check(sound.music_percent == 0 and sound.effects_percent > 0, "drag past left mutes music only")
	_slide(panel._effects, 1.1)
	_check(sound.effects_percent == 100 and sound.music_percent == 0, "drag past right reaches max")
	_check(panel._readouts[panel._effects].text == "100%" and panel._readouts[panel._music].text == "0%",
			"readouts follow drags")
	_check(sound._attacks._cursor == 2, "one preview when the effects drag ends, none for music")
	_click(menu._start_btn)
	_check(panel.visible and current_scene == menu, "overlay blocks start")
	_key(KEY_M)
	_check(not sound.enabled and "恢复" in panel._mute.text, "mute status")
	var point: Vector2 = panel._effects.get_global_rect().get_center()
	_pointer(point, true)
	_pointer(point, false)
	_check(not sound.enabled and sound.effects_percent == 50, "volume edits preserve mute")
	_check(sound._attacks._cursor == 2, "muted slider does not play")
	_click(panel._mute)
	_check(sound.enabled, "restore sound from panel")
	_key(KEY_ESCAPE)
	_check(not panel.visible and menu._sound_button.has_focus(), "close restores focus")
	gm.start_new_game(null, 0, 999999999, "fist")
	gm.go_to_game()
	await scene_changed
	var pause = current_scene.pause_menu
	_key(KEY_ESCAPE)
	for i in 4: await process_frame
	_check(paused and pause.visible and pause._center_panel.size.x < 800, "compact pause layout")
	_click(pause._sound_button)
	panel = pause._sound_panel
	for i in 3: await process_frame
	_check(panel.visible and panel._music.value == 0 and panel._effects.value == 50,
			"settings carry to pause")
	var resume_edge: Vector2 = pause._resume_button.get_global_rect().end - Vector2(6, 15)
	_pointer(resume_edge, true)
	_pointer(resume_edge, false)
	_check(paused and pause.visible and panel.visible, "no click through to resume")
	_slide(panel._music, 0.5)
	_check(sound.music_percent == 50 and sound.effects_percent == 50, "can slide while paused")
	_click(panel._done)
	_check(paused and not panel.visible and pause._sound_button.has_focus(), "done returns to pause")
	_click(pause._sound_button)
	_key(KEY_ESCAPE)
	_check(paused and not panel.visible and pause.visible, "escape closes one layer")
	_key(KEY_ESCAPE)
	_check(not paused and not pause.visible, "resume")
	sound.toggle()
	await create_timer(sound.FADE_SECONDS + 0.1).timeout
	# The audio mixer frees queued streams in real time even with --fixed-fps.
	OS.delay_msec(150)
	await process_frame
	await process_frame
	print("Sound controls failures: ", failures)
	quit(int(failures > 0))
