extends Node2D

# 扇叶只画一次，由变换驱动。每对反向转动，场地本身保持静态缓存。
class Rotor extends Node2D:
	func _draw() -> void:
		for blade in 6:
			var v := Vector2.from_angle(blade * TAU / 6.0) * 32.0
			var n := v.orthogonal()
			draw_colored_polygon(PackedVector2Array([v * 0.31, v * 0.75 - n * 0.23,
				v, v * 0.90 + n * 0.38, v * 0.41 + n * 0.35]), Color("58698f97"))


var _fans: Array[Rotor] = []
var _clock := 0.0


func setup(bounds: Rect2) -> void:
	z_index = -6
	for at: Vector2 in ArenaBorder.VENTS:
		if not bounds.has_point(at):
			continue
		for sign_x in [-1, 1]:
			var rotor := Rotor.new()
			rotor.position = at + Vector2(43 * sign_x, 0)
			add_child(rotor)
			_fans.append(rotor)


func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta * 2.8, TAU)
	for i in _fans.size():
		_fans[i].rotation = _clock if i % 2 else -_clock
