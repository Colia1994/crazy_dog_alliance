extends Control
## 宝箱内的一次走位示范。直接用场内四足动作和当前犬种，不生成战斗实体。

signal finished

const Runner := preload("res://scripts/ui/dog_runner.gd")
const Toys := preload("res://scripts/economy/toy_box.gd")
const DURATION := 1.65
const START := Vector2(48, 63)
const END := Vector2(288, 63)
const GOLD := Color("ffd675")

var _runner: Runner
var _toy: String
var _icon: Texture2D
var _mouse: Texture2D
var _t := 0.0


func _ready() -> void:
	stop()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(350, 110)
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mouse = SpriteGenerator.get_sprite("enemy_fast")


func play(id: String, icon: Texture2D, hero: CharacterData) -> void:
	if not _runner:
		_runner = Runner.new()
		var head := Sprite2D.new()
		_runner.setup(hero.id if hero else "well_rounded", head)
		_runner.add_child(head)
		add_child(_runner)
		_runner.scale = Vector2.ONE * 1.25
	_toy = id
	_icon = icon
	_t = 0
	_runner.cycle = 0
	_runner.position = _dog_at(0)
	_runner.advance(0, Vector2.ZERO, 0, 0)
	show()
	set_process(true)
	queue_redraw()


func stop() -> void:
	set_process(false)
	hide()


func _dog_at(t: float) -> Vector2:
	match _toy:
		Toys.DISC: return Vector2(48 + 91 * smoothstep(0.0, 0.9, t), 46 + 32 * smoothstep(0.35, 0.67, t))
		Toys.BALL: return START.lerp(Vector2(246, 63), smoothstep(0.08, 0.80, t))
		_: return START.lerp(END, smoothstep(0.05, 0.71, t))


func _process(delta: float) -> void:
	_t = minf(1, _t + delta / DURATION)
	if _t >= 1:
		finished.emit()
		return
	var next := _dog_at(_t)
	var speed := (next - _runner.position) / (maxf(0.001, delta) * _runner.scale.x)
	_runner.position = next
	_runner.advance(delta, speed, minf(1, speed.length() / 175.0), 0)
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var dog := _runner.position
	var treat := END
	var target := Vector2(250, 60)
	var flash := 0.0
	match _toy:
		Toys.DISC:
			var end := Vector2(316, 58)
			var phase := clampf((_t - 0.06) / 0.43, 0, 2)
			var offset := Vector2(36, 0)
			treat = (START + Vector2(36, -17)).lerp(end, phase * (2 - phase))
			if phase > 1:
				treat = end.lerp(dog + offset, (phase - 1) * (phase - 1))
			flash = 1.0 - smoothstep(0, 31, target.distance_to(treat))
			target.x += (1 if phase < 1 else -1) * flash * 9
			draw_line(START + Vector2(36, -17), end, Color(GOLD, 0.55), 3, true)
			draw_line(end, Vector2(175, 78), Color("61e3cc"), 3, true)
		Toys.BALL:
			var pulse := smoothstep(0.56, 0.8, _t)
			target = Vector2(267 + 58 * pulse, 56)
			treat = Vector2(245, 73)
			if _t > 0.56:
				flash = 1.0 - pulse
				draw_circle(treat, 20 + 58 * pulse, Color(GOLD, flash), false, 4, true)
				var at := Vector2(166, 50)
				draw_line(at - Vector2(11,0), at + Vector2(11,0), Color("61e3cc"), 6)
				draw_line(at - Vector2(0,11), at + Vector2(0,11), Color("61e3cc"), 6)
		Toys.ROPE:
			treat = START
			var snap := smoothstep(0.63, 0.85, _t)
			var tip := dog.lerp(START, snap)
			draw_line(treat, tip, GOLD if _t > 0.48 else Color("d0abff"), 5, true)
			draw_circle(tip, 7.0, Color("fff4e4"), true, -1, true)
			target = Vector2(185 - 76 * snap, 56)
			flash = sin(snap * PI)
	draw_texture_rect(_mouse, Rect2(target - Vector2(25, 25), Vector2(50, 50)), false, Color.WHITE * (1 + flash))
	if _toy != Toys.BALL or _t <= 0.56:
		draw_texture_rect(_icon, Rect2(treat - Vector2(23, 23), Vector2(46, 46)), false)
