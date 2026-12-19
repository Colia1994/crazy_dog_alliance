extends Node2D

# 所有打击共用绘制节点。同一处短时间内的伤害合并显示，保留玩家受伤提示。
const LIMIT := 32
enum Kind { HIT, KILL, PLAYER }
const PALETTE := [Color("#fff7df"), Color("#ffd675"), Color("#ff6378")]
const SHADOW := Color("#110d20")


class Impact:
	var origin: Vector2
	var age := 0.0
	var amount := 0.0
	var kind := Kind.HIT
	var direction := 1.0


var _impacts: Array[Impact] = []
var _direction := 1.0


func _ready() -> void:
	z_index = 10
	set_process(false)


func hit(world_pos: Vector2, amount: float, lethal: bool, player_hit: bool) -> void:
	if amount <= 0:
		return
	var p := to_local(world_pos)
	var kind := Kind.PLAYER if player_hit else (Kind.KILL if lethal else Kind.HIT)
	for impact in _impacts:
		if impact.age > 0.075 or player_hit != (impact.kind == Kind.PLAYER):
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
	impact.direction = _direction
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


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for impact in _impacts:
		var t := impact.age / _duration(impact.kind)
		var color: Color = PALETTE[impact.kind]
		var burst := minf(impact.age / 0.24, 1.0)
		if burst < 1:
			var rays := 4 if impact.kind == Kind.HIT else 8
			var radius := (14 + impact.kind * 8) * (1 - pow(1 - burst, 2))
			var size := Vector2.ONE * ceilf(4 * (1 - burst))
			for i in rays:
				var angle := TAU * i / rays + impact.direction * 0.32
				var offset := Vector2.from_angle(angle) * radius
				draw_rect(Rect2((impact.origin + offset).round(), size), color)
		var player_hit := impact.kind == Kind.PLAYER
		var text := ("-" if player_hit else "") + str(maxi(1, roundi(impact.amount)))
		var font_size := 16 + 3 * impact.kind
		var pos := impact.origin + Vector2(impact.direction * 15 * t, -19 - 30 * (1 - pow(1 - t, 2)))
		pos.y = maxf(pos.y, -320 + font_size)
		pos.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2
		var alpha := 1.0 - smoothstep(0.56, 1.0, t)
		draw_string_outline(font, pos.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(SHADOW, alpha))
		draw_string(font, pos.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))
