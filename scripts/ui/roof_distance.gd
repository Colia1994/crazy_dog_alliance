extends Node2D

# 全景镜头才露出的天际线。与楼面分开绘制，不扩大常驻地板贴图。
const NIGHT := ArenaBorder.DISTANCE
const AMBER := Color("ffbf86")
const INDIGO := Color("a293ff")
const EDGE := 1145


func _ready() -> void:
	z_index = -20


func _wash(rect: Rect2, a: Color, b: Color) -> void:
	var p := rect.position
	var q := rect.end
	draw_polygon(PackedVector2Array([p, Vector2(q.x,p.y), q, Vector2(p.x,q.y)]),
		PackedColorArray([a, a, b, b]))


func _draw() -> void:
	draw_rect(Rect2(-3500,-2400,7000,4900), NIGHT)
	_wash(Rect2(-3500,-1770,7000,1240), Color("161836"), Color("835579"))
	# 右侧的月亮与屋面积水的倒影呼应。
	var moon := Vector2(660, -731)
	for i in range(6, 0, -1):
		draw_circle(moon, 45 + 16 * i, Color(AMBER, 0.049))
	draw_circle(moon, 45, Color("ffdb9e"), true, -1, true)
	draw_texture_rect(SpriteGenerator.battle.paw, Rect2(moon - Vector2(27, 27), Vector2(54, 54)), false, Color("f4b384"))
	for i in 28:
		var star := Vector2(-1850 + i * 141, -775 + (i * 37) % 72)
		draw_circle(star, 1.8, Color("ffe6da85"))
	for layer in 2:
		var x := -2240
		var i := 10 + layer * 16
		while x < 2250:
			var w := 57 + (i * 57) % 97
			var y := -687 - (i * 71 % 81) + 59 * layer
			if abs(x - moon.x) < 185:
				y += 42
			var body := Color("493759") if layer == 0 else Color("2a2547")
			draw_rect(Rect2(x, y, w + 1, 530), body)
			draw_rect(Rect2(x+10, y-7, w * 0.58, 8), body)
			if i % 3 == 2:
				draw_line(Vector2(x+19, y), Vector2(x+19, y-41), body, 4)
				draw_circle(Vector2(x+19, y-41), 3, Color("ff9684"))
			for j in 7:
				if (i * j + 2) % 5 < 3:
					draw_rect(Rect2(x+11 + (j % 4) * 11, y+8 + (j / 4) * 18, 6, 10), Color(AMBER, 0.45))
			x += w
			i += 1
	_wash(Rect2(-2350,-689,4700,62), Color(NIGHT,0), NIGHT)
	draw_rect(Rect2(-2350,-627,4700,606), NIGHT)
	for side: int in [-1, 1]:
		draw_set_transform(Vector2.ZERO, 0, Vector2(side, 1))
		for layer in 3:
			var x := EDGE - 4
			for i in 6:
				var key := i * 37 + layer * 9 + (3 + side) * 5
				var w := 114 + key * 31 % 91
				var y := -460 + layer * 447 - (key * 53) % 189
				_block(x, y, w, key, layer)
				x += w + 6
		_wash(Rect2(EDGE,-180,1120,930), Color(NIGHT,0), Color(NIGHT,0.78))


func _block(x: int, y: int, w: int, key: int, layer: int) -> void:
	var body := Color("322f51").lerp(NIGHT, 0.26 + layer * 0.29)
	var tint := AMBER if key % 3 == 0 else INDIGO
	var front := 0.79 * w
	draw_rect(Rect2(x, y, w, 543), body)
	draw_rect(Rect2(x + front, y, w - front, 543), Color("110f26bc"))
	draw_rect(Rect2(x + 14, y - 21, front * 0.57, 22), body)
	draw_rect(Rect2(x, y, front, 7), Color(tint, 0.27))
	if key % 3 == 0:
		draw_line(Vector2(x+31, y-20), Vector2(x+31, y-76), body, 6)
		draw_circle(Vector2(x+31,y-77), 4, Color("ff8876"))
	if key % 2:
		draw_rect(Rect2(x+front+7, y+19, 5, 135), Color(tint, 0.54))
	for row in 11:
		for col in 4:
			var pattern := (key + row * 17 + col * 23 + col * row) % 11
			if pattern < 6:
				draw_rect(Rect2(x + 11 + col * (front - 16) / 4, y + 25 + 35 * row,
						front * 0.145, 13), Color(tint if pattern > 0 else AMBER, 0.20 + 0.07 * pattern))
