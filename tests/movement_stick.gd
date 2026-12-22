extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)


func _touch(index: int, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = Vector2(150, 400)
	event.index = index
	event.pressed = pressed
	root.push_input(event, true)


func _drag(x: float) -> void:
	var event := InputEventScreenDrag.new()
	event.position = Vector2(x, 400)
	root.push_input(event, true)


func _run() -> void:
	var player = load("res://scenes/characters/player.tscn").instantiate()
	root.add_child(player)
	var stick = player._stick
	_touch(0, true)
	_drag(155)
	_check(stick.visible and stick.direction == Vector2.ZERO, "dead zone")
	_drag(180)
	_check(stick.direction.x > 0 and stick.direction.x < 1, "analog")
	_drag(350)
	_touch(1, true)
	_touch(1, false)
	player._handle_movement(0)
	_check(player.velocity == Vector2.RIGHT * 200, "full speed, second finger ignored")
	_drag(220)
	_check(stick.direction == Vector2.LEFT, "floating origin")
	_touch(0, false)
	_check(not stick.visible and stick.direction == Vector2.ZERO, "touch release")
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
