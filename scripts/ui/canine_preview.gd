extends Button

# 在头像的固定区域里试跑。按钮不跟着头像摆动，按下后滑出仍可取消。
const A := preload("res://scripts/ui/arcade.gd")
const Runner := preload("res://scripts/ui/dog_runner.gd")
const BADGE := Rect2(113, 149, 86, 36)
const STOP := 1.87
const END := STOP + 0.61

var waiting := false
var _portrait: TextureRect
var _runner: Runner
var _badge: Label
var _face: StyleBoxFlat
var _held: StyleBoxFlat
var _armed := false
var _id := ""
var _time := 0.0
var _distance := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_process(false)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, empty)
	_badge = A.label(self, "试跑", Rect2(140, 149, 52, 36), 21, A.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	button_down.connect(func():
		_armed = true
		Soundtrack.tap())
	button_up.connect(func(): _armed = false)
	pressed.connect(_toggle)
	gui_input.connect(func(event: InputEvent):
		if event.is_canceled():
			stop())
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			stop())
	get_viewport().size_changed.connect(stop)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and (_armed or waiting or _runner):
		stop()


func show_dog(dog: CharacterData, portrait: TextureRect, tint: Color) -> void:
	if _id == dog.id:
		return
	stop()
	_id = dog.id
	_portrait = portrait
	accessibility_name = dog.display_name + "试跑"
	_face = A.box(A.INK, tint, 2)
	_face.set_corner_radius_all(18)
	_held = _face.duplicate() as StyleBoxFlat
	_held.bg_color = A.INK.lerp(tint, 0.36)
	_held.border_color = A.PAPER
	queue_redraw()


func _toggle() -> void:
	if not _armed or not is_visible_in_tree():
		return
	if waiting or _runner:
		stop()
		return
	waiting = true
	_badge.text = "起跑"
	queue_redraw()


func stop() -> void:
	_armed = false
	waiting = false
	set_process(false)
	if _runner:
		_runner.free()
		_runner = null
		_portrait.show()
	_badge.text = "试跑"
	queue_redraw()


# 和出战共用每帧一张的预热，未解锁的队员也只在主动点按后才准备跑姿。
func prepare_step() -> void:
	# DogRunner 入树会用到阴影图集，避免抢在 GameManager 的预热队列之前生成。
	if not Runner.prepare(_id) or (GameManager.is_processing() and SpriteGenerator._battle.is_empty()):
		return
	waiting = false
	_runner = Runner.new()
	var head := Sprite2D.new()
	_runner.setup(_id, head)
	_runner.add_child(head)
	add_child(_runner)
	_runner.scale = Vector2.ONE * 2.18
	_time = 0.0
	_distance = 0.0
	_badge.text = "收起"
	_portrait.hide()
	_process(0.0)
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	if _time >= END:
		stop()
		return
	# 镜头随跑动平移。路面按实际步幅后移，迎面转弯时放慢，收住后留一拍。
	var turn := smoothstep(0.72, 1.24, _time)
	var direction := Vector2.from_angle(PI * turn)
	var pace := smoothstep(0.0, 0.19, _time) * (1.0 - smoothstep(1.54, STOP, _time))
	var motion := direction * (170.0 - direction.y * 91.0) * pace
	_distance += motion.x * delta
	_runner.position = Vector2(94 + _distance * 0.13, 87 + turn * 7)
	_runner.advance(delta, motion, motion.length() / 175.0, 0)
	queue_redraw()


func _draw() -> void:
	if not _face:
		return
	if _runner:
		var offset := fposmod(_distance * _runner.scale.x - _runner.position.x, 50.0)
		for i in 4:
			var x := 22 + 50.0 * i - offset
			if x > 10 and x < 174:
				draw_line(Vector2(x, 142), Vector2(x + 17, 142), Color(_face.border_color, 0.48), 2.5, true)
	draw_style_box(_held if waiting or (_armed and is_pressed()) else _face, BADGE)
	var tint := _face.border_color
	if _runner:
		draw_rect(Rect2(126, 161, 12, 12), tint)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(126, 159), Vector2(139, 167), Vector2(126, 175)]), tint)
