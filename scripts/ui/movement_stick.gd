extends Node2D

const IDLE := -2
const MOUSE := -1
const RADIUS := 58.0
const KNOB_TRAVEL := 40.0
const DEAD_ZONE := 7.0

var direction := Vector2.ZERO
var _pointer := IDLE


func _ready() -> void:
	hide()


# Let the HUD handle button presses first. A drag already in progress can
# cross a button without losing its release event.
func _unhandled_input(event: InputEvent) -> void:
	if _pointer != IDLE or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch and event.pressed:
		_begin(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_begin(MOUSE, event.position)


func _begin(pointer: int, origin: Vector2) -> void:
	if origin.y < 76.0:
		return
	_pointer = pointer
	position = origin
	queue_redraw()
	show()


func _input(event: InputEvent) -> void:
	if _pointer == IDLE or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch and event.index == _pointer and (event.canceled or not event.pressed):
		_reset()
	elif event is InputEventScreenDrag and event.index == _pointer:
		_drag(event.position)
	elif _pointer == MOUSE:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_reset()
		elif event is InputEventMouseMotion:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_drag(event.position)
			else:
				_reset()


func _drag(point: Vector2) -> void:
	var offset := point - position
	var distance := offset.length()
	var next := Vector2.ZERO
	if distance > DEAD_ZONE:
		var axis := offset / distance
		if distance >= KNOB_TRAVEL:
			# 长滑时保持摇柄中心在指下，回拉一个行程即停。
			position = point - axis * KNOB_TRAVEL
			next = axis
		else:
			next = axis * smoothstep(DEAD_ZONE, KNOB_TRAVEL, distance)
	if next != direction:
		direction = next
		queue_redraw()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_reset()


func _reset() -> void:
	_pointer = IDLE
	direction = Vector2.ZERO
	hide()


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, Color("15243455"), true, -1, true)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 64, Color("fff4d999"), 2, true)
	draw_circle(direction * KNOB_TRAVEL, 19, Color("fff4d9cc"), true, -1, true)
