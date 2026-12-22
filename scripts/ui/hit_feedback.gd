extends Node2D

# 所有打击共用绘制节点。同一处短时间内的伤害合并显示，保留玩家受伤提示。
const LIMIT := 32
enum Kind { HIT, KILL, PLAYER }
const PALETTE := [Color("fff7df"), Color("ffd675"), Color("ff667d")]
const CRIT := Color("ffb13d")
const SHADOW := Color("#110d20")


class Impact:
	var origin: Vector2
	var age := 0.0
	var amount := 0.0
	var kind := Kind.HIT
	var drift := 1.0
	var axis := Vector2.RIGHT
	var critical := false
	var spark: Color
	var offset := 0.0


var _impacts: Array[Impact] = []
var _direction := 1.0


func _ready() -> void:
	z_index = 10
	set_process(false)


func hit(world_pos: Vector2, amount: float, lethal: bool, player_hit: bool,
		critical := false, direction := Vector2.ZERO, source := "") -> void:
	if amount <= 0:
		return
	var p := to_local(world_pos)
	var kind := Kind.PLAYER if player_hit else (Kind.KILL if lethal else Kind.HIT)
	for impact in _impacts:
		if impact.age > 0.075 or impact.critical != critical or player_hit != (impact.kind == Kind.PLAYER):
			continue
		if impact.origin.distance_squared_to(p) <= 12 * 12:
			impact.amount += amount
			if lethal:
				impact.kind = kind
			return
	if _impacts.size() >= LIMIT:
		for i in _impacts.size():
			if _impacts[i].kind != Kind.PLAYER:
				_impacts.remove_at(i)
				break
		if _impacts.size() >= LIMIT:
			_impacts.pop_front()
	var impact := Impact.new()
	impact.origin = p
	impact.amount = amount
	impact.kind = kind
	# 同屏连续命中相邻目标时错开数字，命中光点仍在原位置。
	for other in _impacts:
		if other.age < 0.22 and other.origin.distance_squared_to(p) < 34 * 34:
			impact.offset = maxf(impact.offset, other.offset + 17.0)
	impact.offset = fmod(impact.offset, 51.0)
	impact.drift = _direction
	impact.axis = Vector2(_direction, 0) if direction.is_zero_approx() else direction.normalized()
	impact.critical = critical
	impact.spark = _spark_color(source)
	_direction *= -1.0
	_impacts.append(impact)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	for i in range(_impacts.size() - 1, -1, -1):
		var impact := _impacts[i]
		impact.age += delta
		if impact.age >= _duration(impact.kind):
			_impacts.remove_at(i)
	queue_redraw()
	if _impacts.is_empty():
		set_process(false)


func _duration(kind: int) -> float:
	return 0.42 + kind * 0.08


func _spark_color(source: String) -> Color:
	match source:
		"frost_bell", "laser_gun": return Color("81f9ff")
		"tesla_coil": return Color("d5aaff")
		"rocket_launcher", "flamethrower": return Color("ff9f42")
		"crossbow", "sword", "twin_fang": return Color("83ffd2")
		_: return Color("ffe177")


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# 负数伤害始终浮在怪物伤害之上，固定镜头不抖动。
	for hit_data in _impacts:
		if hit_data.kind != Kind.PLAYER:
			_sparks(hit_data)
			_number(hit_data, font)
	for hit_data in _impacts:
		if hit_data.kind == Kind.PLAYER:
			_player_flash(hit_data)
			_number(hit_data, font)


func _sparks(data: Impact) -> void:
	var kill := data.kind == Kind.KILL
	var hot := data.critical
	var t := data.age / (0.25 if hot or kill else 0.17)
	# 末帧火花的宽度不足 0.08 像素，单精度坐标下三角形会退化。
	if t >= 0.98:
		return
	var tint := CRIT if hot else data.spark
	var light := 1.0 - t
	var reach := (1.0 - light * light) * (29.0 if hot else 22.0)
	var count := 7 if hot or kill else 4
	draw_set_transform(data.origin, data.axis.angle())
	if t < 0.5:
		var flash := (1.0 - 2.0 * t) * (1.45 if hot else 1.0)
		draw_circle(Vector2.ZERO, 13 * flash, Color(tint, 0.31), true, -1, true)
		draw_circle(Vector2.ZERO, 6 * flash, Color.WHITE, true, -1, true)
	for i in count:
		var ray := Vector2.from_angle(TAU * i / count + 0.11 * data.drift)
		var end := ray * (reach + 4.0) + Vector2.RIGHT * (reach * 0.38)
		var side := ray.orthogonal() * light * (2.6 if hot else 1.9)
		var base := end - ray * minf(reach + 4.0, (16.0 if i % 2 == 0 else 10.0) * light)
		draw_colored_polygon(PackedVector2Array([base + side, end, base - side]),
				Color(Color.WHITE if i % 2 == 0 else tint, light))
		if kill:
			draw_circle(ray * reach * 1.45, 2.8 * light, Color(tint, light), true, -1, true)
	draw_set_transform(Vector2.ZERO)


func _player_flash(data: Impact) -> void:
	var t := data.age / 0.26
	if t >= 1.0:
		return
	var intensity := (1.0 - t) * (1.0 - t)
	var color := Color(PALETTE[Kind.PLAYER], intensity)
	# 只照亮边缘，保留脚下的落点和冲锋路线。
	for side in [-1, 1]:
		var corner := Vector2(600 * side, 320)
		var top := Vector2(corner.x, -320)
		var inward := Vector2(-46 * side, 0)
		var edge := Color(color, 0.5 * intensity)
		var fade := Color(color, 0.0)
		draw_polygon(PackedVector2Array([corner, corner + inward, top + inward, top]), PackedColorArray([edge, fade, fade, edge]))
		var a := -0.88 + (PI if side < 0 else 0.0)
		draw_arc(data.origin, 26 + 16 * (1.0 - intensity), a, a + 1.76, 24, color, 4.5, true)


func _number(data: Impact, font: Font) -> void:
	var player_hit := data.kind == Kind.PLAYER
	var t := data.age / _duration(data.kind)
	var color: Color = CRIT if data.critical else PALETTE[data.kind]
	var text := ("-" if player_hit else "") + str(maxi(1, roundi(data.amount))) + ("!" if data.critical else "")
	var size := 16 + 3 * data.kind + (5 if data.critical else 0)
	if player_hit or data.critical:
		size += roundi(6.0 * (1.0 - smoothstep(0.02, 0.34, t)))
	var pos := data.origin + Vector2(data.drift * 18 * t, -22 - data.offset - 33 * (1.0 - (1.0 - t) * (1.0 - t)))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	pos.x = clampf(pos.x - width / 2, -594.0, 594.0 - width)
	pos.y = maxf(pos.y, -316 + size)
	var alpha := 1.0 - smoothstep(0.56, 1.0, t)
	draw_string_outline(font, pos.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(SHADOW, alpha))
	draw_string(font, pos.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, alpha))
