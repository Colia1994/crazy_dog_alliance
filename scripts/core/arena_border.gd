class_name ArenaBorder
extends Node2D

# 15 × 8 块钢板铺满竞技场。沿场地外沿绘制护栏，实际走位空间不变。
const ARENA_HALF_WIDTH := 600.0
const ARENA_HALF_HEIGHT := 320.0
const FIELD := Rect2(-ARENA_HALF_WIDTH, -ARENA_HALF_HEIGHT, ARENA_HALF_WIDTH * 2, ARENA_HALF_HEIGHT * 2)
const TILE := 80
const PLATES := [Color("#2a2543"), Color("#2b2645"), Color("#2d2747"), Color("#2b2443")]
const STENCIL := Color("#403659")


func _ready() -> void:
	z_index = -10


func _draw() -> void:
	# 仅在入场时生成静态绘制命令，饰纹由格子坐标决定，不消耗战斗随机数。
	draw_rect(FIELD.grow(100), Color("#100e1e"))
	draw_rect(FIELD, Color("#221d37"))
	for y in range(-320, 320, TILE):
		for x in range(-600, 600, TILE):
			var p := Vector2(x, y)
			var stamp := hash(Vector2i(x, y))
			draw_rect(Rect2(p + Vector2.ONE, Vector2.ONE * (TILE - 2)), PLATES[stamp % 4])
			draw_rect(Rect2(x + 2, y + 1, TILE - 4, 2), Color("#37304f"))
			draw_rect(Rect2(x + 2, y + TILE - 3, TILE - 4, 2), Color("#251f39"))
			if stamp % 6 == 0:
				# 单块钢板的防滑刻纹。
				for i in 3:
					var q := p + Vector2(48 + i * 6, 67)
					draw_line(q, q + Vector2(5, -6), Color("#38304f"), 2)
			if x > -600 and y > -320:
				draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color("#201a33"))
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 3)), Color("#4c4064"))

	_draw_emblem()
	# 靠墙处压暗，边框之外保留一圈低光。
	for i in 6:
		draw_rect(FIELD.grow(-4 - i * 8), Color(0.05, 0.03, 0.11, 0.24 - i * 0.035), false, 8)
	draw_rect(FIELD.grow(7), Color("#090813"), false, 14)
	draw_rect(FIELD.grow(6), Color("#41365d"), false, 10)
	draw_rect(FIELD.grow(9), Color("#63527f"), false, 2)
	draw_rect(FIELD.grow(1), Color("#8b79ae"), false, 2)

	# 对称复用灯带、铆钉与警示角，锚点朝场内。
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			draw_set_transform(Vector2.ZERO, 0, Vector2(sx, sy))
			_draw_corner()
			_draw_lamp(Vector2(300, 326), false)
			_draw_lamp(Vector2(606, 146), true)
	draw_set_transform(Vector2.ZERO)


func _draw_emblem() -> void:
	# 低反差喷漆，中线为爪印留出空间。
	for side in [-1, 1]:
		draw_line(Vector2(0, side * 111), Vector2(0, side * 304), Color("#393151"), 4)
		for i in 3:
			draw_rect(Rect2(side * (124 + i * 14) - 4, -3, 8, 6), STENCIL)
	for i in 4:
		var a := i * PI / 2.0
		draw_arc(Vector2.ZERO, 102, a + 0.09, a + PI / 2.0 - 0.09, 16, STENCIL, 5)
		draw_arc(Vector2.ZERO, 92, a + 0.08, a + PI / 2.0 - 0.08, 16, STENCIL, 2)
	for side in [-1, 1]:
		draw_set_transform(Vector2.ZERO, 0, Vector2(side, 1))
		# 四个脚趾和像素脚垫，中心以负形分隔。
		for toe in [Vector2(18, -39), Vector2(48, -16)]:
			draw_rect(Rect2(toe - Vector2(9, 16), Vector2(18, 32)), STENCIL)
			draw_rect(Rect2(toe - Vector2(14, 10), Vector2(28, 20)), STENCIL)
		var rows := [12, 22, 30, 36, 41, 44, 44, 40, 32]
		for i in rows.size():
			var inset := maxi(0, (i - 6) * 7)
			draw_rect(Rect2(inset, -8 + i * 7, rows[i] - inset, 7), STENCIL)
	draw_set_transform(Vector2.ZERO)


func _draw_corner() -> void:
	# 厚重的护角和地面安全线。
	draw_rect(Rect2(564, 309, 48, 22), Color("#1d1830"))
	draw_rect(Rect2(589, 282, 23, 47), Color("#1d1830"))
	draw_rect(Rect2(568, 313, 40, 14), Color("#68578f"))
	draw_rect(Rect2(593, 286, 15, 41), Color("#68578f"))
	draw_rect(Rect2(597, 316, 7, 7), Color("#2b233e"))
	draw_rect(Rect2(598, 316, 5, 4), Color("#b298c9"))
	for i in 6:
		var start := Vector2(552 - i * 14, 329)
		draw_line(start, start + Vector2(6, -7), Color("#d89a56"), 7)
	for i in 3:
		var p := Vector2(584, 266 - i * 11)
		draw_line(p, p + Vector2(-6, -5), Color("#6b5368"), 4)


func _draw_lamp(center: Vector2, vertical: bool) -> void:
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	var outward := Vector2.RIGHT if vertical else Vector2.DOWN
	for i in range(4, 0, -1):
		var spread := axis * (41 + i * 5) + outward * (i * 8)
		draw_rect(Rect2(center - spread, spread * 2), Color(0.98, 0.66, 0.34, 0.038))
	for i in 3:
		var half_size: Vector2 = axis * [47, 42, 36][i] + outward * [7, 4, 2][i]
		draw_rect(Rect2(center - half_size, half_size * 2), [Color("#392736"), Color("#c27944"), Color("#ffda83")][i])
