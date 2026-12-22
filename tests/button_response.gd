# godot --headless --fixed-fps 60 --script res://tests/button_response.gd
extends SceneTree

var failures := 0
var hits := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(5.0, true, false, true).timeout.connect(func(): quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _input_button(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.pressed = down
	root.push_input(event, true)


func _run() -> void:
	var gm := root.get_node("GameManager")
	var music := root.get_node("Soundtrack")
	gm.go_to_main_menu()
	await scene_changed
	print("Menu ready us=", Time.get_ticks_usec())
	var menu = current_scene
	var sprites := root.get_node("SpriteGenerator")
	_check(not sprites.sprites.has("blink_schnauzer"), "unused expressions stay out of startup")
	var blink: Texture2D = sprites.get_sprite("blink_schnauzer")
	_check(blink != null and blink == sprites.get_sprite("blink_schnauzer"), "cache dog expressions")
	_check(menu.modulate.a >= 0.75, "first frame should already be visible")
	for i in 20: await process_frame
	var start: Button = menu._start_btn
	var center := start.get_global_rect().get_center()
	start.pressed.connect(func(): hits += 1)
	_check(start.button_down.is_connected(music.tap) and not start.pressed.is_connected(music.tap),
			"single immediate sound on down")
	_input_button(center, true)
	_check(start.is_pressed() and hits == 0 and current_scene == menu, "down shows feedback only")
	var move := InputEventMouseMotion.new()
	move.position = center + Vector2(0, 110)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(move, true)
	_input_button(move.position, false)
	_check(not start.is_pressed() and hits == 0, "drag off to cancel")
	var before := Time.get_ticks_usec()
	_input_button(center, true)
	_input_button(center, false)
	_check(hits == 1, "one press")
	await scene_changed
	print("Menu to roster ready us=", Time.get_ticks_usec() - before, " first alpha=", current_scene.modulate.a)
	_check(current_scene.modulate.a >= 0.75, "roster first frame")
	for i in 6: await process_frame
	_check(is_equal_approx(current_scene.modulate.a, 1.0), "roster settles in 100 ms")
	for i in 14: await process_frame
	before = Time.get_ticks_usec()
	var launch: Button = current_scene._confirm_button
	center = launch.get_global_rect().get_center()
	_input_button(center, true)
	_input_button(center, false)
	await scene_changed
	print("Roster to battle ready us=", Time.get_ticks_usec() - before)
	_check(gm.current_wave == 1, "battle starts")
	print("Button response failures: ", failures)
	quit(int(failures > 0))
