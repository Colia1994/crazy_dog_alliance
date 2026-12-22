extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(3.0, true, false, true).timeout.connect(func(): quit(1))


func _click(button: Button) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = button.get_global_rect().get_center()
	root.push_input(motion, true)
	for down in [true, false]:
		var click := InputEventScreenTouch.new()
		click.position = button.get_global_rect().get_center()
		click.pressed = down
		root.push_input(click, true)
		var mouse := InputEventMouseButton.new()
		mouse.position = click.position
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.device = InputEvent.DEVICE_ID_EMULATION
		mouse.pressed = down
		root.push_input(mouse, true)
		if not button.is_inside_tree():
			push_error("Scene detached while dispatching button release")
			failures += 1


func _run() -> void:
	var gm = root.get_node("GameManager")
	change_scene_to_file(gm.MAIN_MENU_SCENE)
	await scene_changed
	await process_frame
	_click(current_scene._start_btn)
	await scene_changed
	await process_frame
	_click(current_scene._confirm_button)
	await scene_changed
	await process_frame
	print("wave ", gm.current_wave)
	quit(0 if gm.current_wave == 1 and failures == 0 else 1)
