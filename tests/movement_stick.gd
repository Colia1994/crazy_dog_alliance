extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)


func _touch(index: int, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = Vector2(150, 400)
	event.index = index
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)


func _drag(x: float, y := 400.0, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.position = Vector2(x, y)
	event.index = index
	root.push_input(event, true)


func _run() -> void:
	var player = load("res://scenes/characters/player.tscn").instantiate()
	root.add_child(player)
	var stick = player._stick
	_touch(0, true)
	_drag(157)
	_check(stick.visible and stick.direction == Vector2.ZERO, "dead zone")
	_drag(160)
	var fine: float = stick.direction.x
	_check(fine > 0.0 and fine < 0.05, "fine adjustment outside dead zone")
	_drag(156, 408)
	_check(stick.direction.is_equal_approx(Vector2(0.6, 0.8) * fine), "radial fine control")
	_drag(180)
	_check(stick.direction.x > fine and stick.direction.x < 1, "analog")
	_drag(174, 432)
	_check(stick.direction.is_equal_approx(Vector2(0.6, 0.8)), "diagonal full throw")
	_drag(350)
	_touch(1, true)
	_drag(150, 300, 1)
	_touch(1, false)
	player._handle_movement(0)
	_check(player.velocity == Vector2.RIGHT * 200, "full speed, second finger ignored")
	_drag(347)
	_check(stick.direction.x > 0.95, "small pullback keeps heading")
	_drag(310)
	_check(stick.direction == Vector2.ZERO, "pull back to center")
	_drag(303)
	_check(stick.direction == Vector2.ZERO, "no reversal inside dead zone")
	_drag(300)
	_check(is_equal_approx(stick.direction.x, -fine), "fine reverse outside dead zone")
	_drag(270)
	_check(stick.direction == Vector2.LEFT, "full reversal in two throws")
	_drag(220)
	_check(stick.direction == Vector2.LEFT, "floating origin")
	_touch(0, false)
	_drag(340)
	player._handle_movement(0)
	_check(player.velocity == Vector2.ZERO, "release stops immediately")
	_check(not stick.visible and stick.direction == Vector2.ZERO, "touch release")
	_touch(1, true)
	var edge := root.get_visible_rect().end.x
	_drag(edge + 2, 400, 1)
	_drag(edge - 2, 400, 1)
	_check(stick.direction.x > 0.95, "edge reentry keeps heading")
	_touch(1, true, true)
	_check(not stick.visible and stick.direction == Vector2.ZERO, "canceled touch cannot reclaim stick")
	var press := InputEventMouseButton.new()
	press.position = Vector2(100, 300)
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press, true)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(100, 400)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	_check(stick.direction == Vector2.DOWN, "simulator")
	Input.action_press("move_left")
	player._handle_movement(0)
	_check(player.velocity == Vector2.LEFT * 200, "keyboard priority")
	Input.action_release("move_left")
	paused = true
	paused = false
	_check(not stick.visible and stick.direction == Vector2.ZERO, "pause releases")
	press.pressed = false
	root.push_input(press, true)
	_touch(0, true)
	_drag(200)
	stick.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not stick.visible and stick.direction == Vector2.ZERO, "focus loss")
	print("movement stick failures: ", failures)
	quit(failures)
