class_name ArenaBorder
extends Node2D

const ARENA_HALF_WIDTH := 600.0
const ARENA_HALF_HEIGHT := 320.0
const FIELD := Rect2(-ARENA_HALF_WIDTH, -ARENA_HALF_HEIGHT, ARENA_HALF_WIDTH * 2, ARENA_HALF_HEIGHT * 2)
const PAINT := Color("b9bce027")
const FAINT := Color("b9bce015")
const WEST := Color("87cff6")
const EAST := Color("ffb888")
const STEEL := Color("4e476e")
const INK := Color("131225")

var _light := GradientTexture2D.new()


func _ready() -> void:
	z_index = -10
	get_viewport().size_changed.connect(queue_redraw)
	# 一张柔光贴图供天光、地面反射和灯带共用。
	_light.gradient = Gradient.new()
	_light.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0)])
	_light.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5,0.5)
	_light.fill_to = Vector2(1,0.5)
	_light.width = 256
	_light.height = 256
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


# 场地使用 CanvasItem 缓存的静态绘制命令，不需要逐帧刷新。
func _draw() -> void:
	draw_rect(FIELD.grow(720), Color("17162e"))
	var half := get_viewport_rect().size * 0.5
	var camera := get_viewport().get_camera_2d()
	if camera:
		half /= camera.zoom
	else:
		half /= get_viewport().canvas_transform.get_scale()
	for side in [-1,1]:
		draw_set_transform(Vector2.ZERO, 0, Vector2(side,1))
		if half.x > 640:
			_city(640, half, side, WEST if side < 0 else EAST)
		if half.y > 360:
			draw_set_transform(Vector2.ZERO, side * PI / 2)
			_city(338, Vector2(half.y, 628), side, Color("9783c2"))
			draw_set_transform(Vector2.ZERO, 0, Vector2(side,1))
		_rooftop()
	draw_set_transform(Vector2.ZERO)
	# 看台外墙、金属包边与内侧压条。
	_panel(FIELD.grow(18), 44, INK, Color("564b75"), 1)
	_panel(FIELD.grow(12), 38, Color("40395d"), Color("73658f"), 2)
	_panel(FIELD.grow(6), 32, INK)
	_panel(FIELD, 26, Color("23213f"))
	_glow(Vector2(-136,-74),Vector2(710,490),Color("6b74b429"))
	_glow(Vector2(465,193),Vector2(538,420),Color("a3659333"))
	_panel(FIELD, 26, Color.TRANSPARENT, Color("887ead"), 2)
	_panel(FIELD.grow(-23), 19, Color.TRANSPARENT, PAINT, 2)
	_center()
	for side in [-1,1]:
		draw_set_transform(Vector2.ZERO, 0, Vector2(side,1))
		_end_zone(WEST if side < 0 else EAST)
	draw_set_transform(Vector2.ZERO)


func _panel(rect: Rect2, radius: int, color: Color, edge := Color.TRANSPARENT, width := 0) -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = color
	panel.set_corner_radius_all(radius)
	panel.set_border_width_all(width)
	panel.border_color = edge
	panel.corner_detail = 16
	draw_style_box(panel,rect)


func _glow(center: Vector2, radius: Vector2, color: Color) -> void:
	draw_texture_rect(_light, Rect2(center-radius, radius*2), false, color)


# 场外是低一层的城市。只在宽屏或平板露出的方向画，窗灯不消耗战斗随机数。
func _city(edge: int, limit: Vector2, side: int, tint: Color) -> void:
	_glow(Vector2(edge + 170, -135 * side), Vector2(280, 490), Color(tint, 0.12))
	for block in ceili((limit.x - edge) / 124.0):
		var x := edge + 12 + block * 124
		var rows := ceili(limit.y / 146.0)
		for i in range(-rows - 1, rows + 1):
			var key := absi(50 + i * 7 + block * 13 + side * 9)
			var y := i * 146 + (key * 3) % 45
			if y > limit.y or y < -limit.y - 146:
				continue
			var width := 85 + (key * 23) % 29
			var height := 88 + (key * 17) % 41
			draw_rect(Rect2(x, y, width, height + 17), Color("121124"))
			draw_rect(Rect2(x, y, width, height), Color("282542"))
			draw_rect(Rect2(x + 3, y + 3, width - 6, height - 6), Color("201e39"))
			draw_rect(Rect2(x + 12, y + 12, 31, 24), Color("16152a"))
			for slat in 4:
				draw_rect(Rect2(x + 16, y + 15 + slat * 5, 23, 2), Color("36314f"))
			for window in 6:
				if (key + window * 3) % 7 < 3:
					draw_rect(Rect2(x + 6 + window * 13, y + height + 3, 8, 6), Color(tint, 0.43))
			if key % 3 == 0:
				var light := Vector2(x + width - 6, y + height * 0.5)
				draw_rect(Rect2(light - Vector2(1, 21), Vector2(2, 42)), Color(tint, 0.7))
				_glow(light, Vector2(44, 73), Color(tint, 0.24))


func _rooftop() -> void:
	# 边线外的屋顶通风机、连管和零星窗灯。位置只由下标决定。
	for i in 21:
		var y := i * 34 - 350
		var x := 619 + (i*11) % 19
		draw_rect(Rect2(x,y,54,32),Color("292744"))
		for col in 4:
			if (i*17+col*3)%7 > 3:
				var window := Vector2(x+5+col*9,y+7)
				draw_rect(Rect2(window,Vector2(5,8)),Color("eea78284"))
				_glow(window + Vector2(2,4),Vector2(10,14),Color("ffa68f2d"))
	draw_line(Vector2(627,-320),Vector2(627,320),INK,12)
	draw_line(Vector2(627,-320),Vector2(627,320),STEEL,4)
	for y in [-252,0,252]:
		_panel(Rect2(608,y-48,57,96),11,INK,Color("443c62"),2)
		_panel(Rect2(624,y-41,34,82),7,Color("343150"))
		for side in [-1,1]:
			draw_circle(Vector2(620,y+side*39),1.8,Color("756790"),true,-1,true)
		for i in range(-3,4):
			draw_line(Vector2(631,y+10*i-2),Vector2(651,y+10*i+2),INK,4,true)


func _center() -> void:
	for side in [-1,1]:
		draw_line(Vector2(0,side*114),Vector2(0,side*295),PAINT,2,true)
		for i in 3:
			var p := Vector2(side*(131+i*13),0)
			draw_line(p+Vector2(side*6,-7),p+Vector2(-side*2,7),PAINT,4,true)
	for i in 4:
		var a := i * PI / 2.0
		draw_arc(Vector2.ZERO,107,a+0.05,a+PI/2-0.05,48,PAINT,3,true)
		draw_arc(Vector2.ZERO,98,a+0.16,a+PI/2-0.16,48,FAINT,1.5,true)
	# 弧形肉垫由四段贝塞尔曲线组成，和主菜单的小爪印呼应。
	var pad := PackedVector2Array()
	var points := [Vector2(0,-8), Vector2(22,-8), Vector2(66,47), Vector2(35,54),
			Vector2(25,58), Vector2(11,48), Vector2(0,48),
			Vector2(-11,48), Vector2(-25,58), Vector2(-35,54),
			Vector2(-66,47), Vector2(-22,-8), Vector2(0,-8)]
	for i in range(0,12,3):
		var start: Vector2 = points[i]
		for j in 20:
			pad.append(start.bezier_interpolate(points[i+1],points[i+2],points[i+3],j/20.0))
	draw_colored_polygon(pad, PAINT)
	pad.append(pad[0])
	draw_polyline(pad, FAINT, 1.0, true)
	for side in [-1,1]:
		draw_set_transform(Vector2(side*21,-39),side*0.21,Vector2(0.76,1))
		draw_circle(Vector2.ZERO,22,PAINT,true,-1,true)
		draw_set_transform(Vector2(side*52,-9),side*0.56,Vector2(0.76,1))
		draw_circle(Vector2.ZERO,19,PAINT,true,-1,true)
	draw_set_transform(Vector2.ZERO)


func _end_zone(tint: Color) -> void:
	# 运动场半圆与球门区，亮色只用在可走范围以外。
	_glow(Vector2(570,0),Vector2(335,420),Color(tint,0.065))
	draw_arc(Vector2(576,0),198,PI/2,3*PI/2,96,PAINT,2.5,true)
	draw_arc(Vector2(576,0),172,PI*0.59,PI*1.41,72,FAINT,2,true)
	draw_circle(Vector2(472,0),5,PAINT,true,-1,true)
	_panel(Rect2(514,-80,62,160),19,Color(tint,0.035),FAINT,2)
	_panel(Rect2(589,-57,6,114),3,Color(tint,0.32))
	for side in [-1,1]:
		var y: float = side*326.0
		var strip := Vector2(331,y)
		_glow(strip,Vector2(235,95),Color(tint,0.17))
		_panel(Rect2(strip-Vector2(87,6),Vector2(174,12)),6,INK)
		_panel(Rect2(strip-Vector2(77,2),Vector2(154,4)),2,tint)
		draw_line(strip - Vector2(69,0),strip + Vector2(69,0),Color("fffbe59c"),1.5,true)
		strip = Vector2(606,side*139)
		_glow(strip,Vector2(88,149),Color(tint,0.21))
		_panel(Rect2(strip-Vector2(6,54),Vector2(12,108)),6,INK)
		_panel(Rect2(strip-Vector2(2,45),Vector2(4,90)),2,tint)
		draw_line(strip - Vector2(0,40),strip + Vector2(0,40),Color("fffbe59c"),1.5,true)
		var corner := Vector2(574,side*294)
		draw_arc(corner,33,minf(0,side*PI/2),maxf(0,side*PI/2),24,tint,3,true)
		for i in 3:
			var tick := Vector2(481+i*13, y)
			draw_line(tick+Vector2(4,-side*3),tick+Vector2(-2,side*3),tint,4,true)


# Bake the static layers once on WebGL. Keep this viewport GPU-side, with
# no readback, and release it with the arena.
class FloorCache extends Sprite2D:
	var surface := SubViewport.new()

	func _ready() -> void:
		get_viewport().size_changed.connect(_resize)
		_resize()

	func _resize() -> void:
		var camera := get_viewport().get_camera_2d()
		var ratio := camera.zoom if camera else Vector2.ONE
		var view := get_viewport_rect().size
		if camera:
			# 缓存仅覆盖计量栏下方的可见区域，另留出镜头冲击的余量。
			view += Vector2(10, 10 - 78)
		surface.size = Vector2i(view.ceil())
		surface.canvas_transform = Transform2D(0, ratio, 0, Vector2(surface.size) * 0.5)
		scale = Vector2.ONE / ratio
		surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func cached_floor() -> Sprite2D:
	var floor_sprite := FloorCache.new()
	floor_sprite.z_index = -10
	floor_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var surface := floor_sprite.surface
	surface.disable_3d = true
	surface.gui_disable_input = true
	floor_sprite.add_child(surface)
	surface.add_child(self)
	floor_sprite.texture = surface.get_texture()
	return floor_sprite
