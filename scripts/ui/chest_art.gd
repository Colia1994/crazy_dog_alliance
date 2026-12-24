extends Control

# 战报按钮与宝箱页共用同一只箱子。只有开盖的 0.36 秒需要重绘。
const A = preload("res://scripts/ui/arcade.gd")
const AMBER := Color("e79131")
const LIGHT := Color("fff2a3")
var _lid := 0.0
var _small := false
var _motion: Tween
var _wood := A.box(Color("b84639"), A.INK, 5)
var _rim := A.box(AMBER, A.INK, 4)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func open(small := false) -> void:
	_small = small
	_wood.bg_color = Color("208e87") if small else Color("b84639")
	if _motion:
		_motion.kill()
	_lift(0)
	_motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_motion.tween_method(_lift, 0.0, 1.0, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _lift(amount: float) -> void:
	_lid = amount
	queue_redraw()


func _draw() -> void:
	var fit := Vector2.ONE * minf(size.x / 144, size.y / 120)
	if _small:
		fit *= 0.86
	var center := size * 0.5 + Vector2(0, 13 * _lid) * fit
	draw_set_transform(center, 0, fit)
	draw_style_box(_wood, Rect2(-54, -7, 108, 49))
	draw_rect(Rect2(-47, 28, 94, 8), Color("185469") if _small else Color("822e3d"))
	for x in [-47, 35]:
		draw_rect(Rect2(x, 2, 12, 34), AMBER)
		draw_circle(Vector2(x + 6, 29), 3, LIGHT)
	# 上盖抬起时露出暖光和骨头，合盖时不需要额外的动画节点。
	draw_set_transform(center - Vector2(0, 24 * _lid) * fit, -0.08 * _lid, fit)
	draw_style_box(_wood, Rect2(-57, -37, 114, 40))
	draw_rect(Rect2(-46, -31, 92, 8), A.MINT if _small else Color("ff7444"))
	for x in [-47, 35]:
		draw_rect(Rect2(x, -32, 12, 28), A.GOLD)
	draw_style_box(_rim, Rect2(-60, -16, 120, 20))
	if _lid > 0.0:
		draw_set_transform(center, 0, fit)
		draw_rect(Rect2(-50, -18 * _lid, 100, 20 * _lid), LIGHT)
		draw_set_transform(center - Vector2(0, 36 * _lid) * fit, -0.37 * _lid, fit * _lid)
		for pass_index in 2:
			var tint := A.INK if pass_index == 0 else A.PAPER
			var width := 18 - 6 * pass_index
			draw_line(Vector2(-20, 0), Vector2(20, 0), tint, width, true)
			for x in [-20, 20]:
				for y in [-6, 6]:
					draw_circle(Vector2(x, y), 11 - 3 * pass_index, tint, true, -1, true)
	draw_set_transform(center, 0, fit)
	draw_style_box(_rim, Rect2(-58, -9, 116, 17))
	draw_line(Vector2(-51, -3), Vector2(51, -3), LIGHT, 3)
	draw_circle(Vector2(0, 10), 22, A.INK, true, -1, true)
	draw_circle(Vector2(0, 10), 18, A.GOLD, true, -1, true)
	draw_circle(Vector2(0, 15), 7, A.INK, true, -1, true)
	for toe in [Vector2(-10, 8), Vector2(-4, 2), Vector2(4, 2), Vector2(10, 8)]:
		draw_circle(toe, 3.5, A.INK, true, -1, true)
