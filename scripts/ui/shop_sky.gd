extends Control

# 夜景只在商店出现或尺寸变化时重绘，左右两端按屏幕边缘对齐。
func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _wash(rect: Rect2, first: Color, last: Color, across := false) -> void:
	var p := rect.position
	var q := rect.end
	draw_polygon(PackedVector2Array([p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)]),
			PackedColorArray([first, last, last, first] if across else [first, first, last, last]))


func _draw() -> void:
	var unit := minf(size.x / 1280.0, size.y / 720.0)
	if unit <= 0.0:
		return
	var view := size / unit
	var horizon := view.y * 0.72
	var margin := clampf((view.x - 1280.0) * 0.5 + 48, 48, 295)
	var feather := margin + 94
	var shade := Color("10152de8")
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
	_wash(Rect2(0, 0, view.x, horizon), Color("192342"), Color("744e76"))
	_wash(Rect2(0, horizon, view.x, view.y - horizon), Color("744e76"), Color("111326"))
	_moon(Vector2(view.x - margin * 0.55, horizon * 0.41) * unit, clampf(margin * 0.17, 12, 32) * unit)
	for side in 2:
		draw_set_transform(Vector2(size.x * side, 0), 0, Vector2(-unit if side else unit, unit))
		for i in 10:
			var star := Vector2(11 + (i * 83 + side * 39) % 227, 40 + (i * 127 + side * 87) % 233)
			draw_circle(star, 1.1 + i % 3 * 0.35, Color("fcdcd884"), true, -1, true)
		_roofs(side, horizon, view.y, feather)
		_wash(Rect2(0, 0, feather, view.y), Color("10152d32"), shade, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
	draw_rect(Rect2(feather, 0, view.x - 2 * feather, view.y), shade)


func _moon(center: Vector2, radius: float) -> void:
	draw_set_transform(center, -0.2, Vector2.ONE * radius / 32)
	for r in [75, 52, 40]:
		draw_circle(Vector2.ZERO, r, Color("ffd7ac0d"), true, -1, true)
	draw_circle(Vector2.ZERO, 32, Color("ffdfa9"), true, -1, true)
	# 月面上印一枚与爪币呼应的浅爪印。
	for p in [Vector2(-15, -4), Vector2(-6, -13), Vector2(6, -13), Vector2(15, -4)]:
		draw_circle(p, 4.3, Color("e5a18c"), true, -1, true)
	for p in [Vector2(-5, 10), Vector2(5, 10), Vector2(0, 5)]:
		draw_circle(p, 7, Color("e5a18c"), true, -1, true)


func _roofs(side: int, horizon: float, bottom: float, extent: float) -> void:
	for layer in 2:
		var color := Color("3c3459") if layer == 0 else Color("1a1c39")
		var x := -17.0
		var i := side * 3 + layer
		while x < extent:
			var w := 40 + (i * 23) % 47
			var top := horizon + layer * 119 - (i * 67 + 49) % 137
			draw_rect(Rect2(x, top, w + 1, bottom - top), color)
			draw_rect(Rect2(x + 8, top - 9, w * 0.49, 10), color)
			if i % 3 == 1:
				draw_line(Vector2(x + 19, top), Vector2(x + 19, top - 47), color, 3)
				draw_circle(Vector2(x + 19, top - 47), 2.5, Color("ff9482"), true, -1, true)
			for j in 4:
				var window := Vector2(x + 9 + (j * 13 + i * 11) % (w - 18), top + 13 + j * 21)
				draw_rect(Rect2(window, Vector2(8, 5)), Color("ffc4858c") if j % 3 == 0 else Color("9489c863"))
			x += w
			i += 1
