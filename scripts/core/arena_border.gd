class_name ArenaBorder
extends Node2D

const ARENA_HALF_WIDTH := 600.0
const ARENA_HALF_HEIGHT := 320.0
const FIELD := Rect2(-ARENA_HALF_WIDTH, -ARENA_HALF_HEIGHT, ARENA_HALF_WIDTH * 2, ARENA_HALF_HEIGHT * 2)
const FULL_FIELD := Rect2(-1080, -600, 2160, 1200)
const VIEW_MARGIN := 72.0
const PAINT := Color("b9bce027")
const FAINT := Color("b9bce015")
const WEST := Color("87cff6")
const EAST := Color("ffb888")
const STEEL := Color("4e476e")
const INK := Color("131225")

var field := FIELD
var _light := GradientTexture2D.new()


static func field_for(compact: bool) -> Rect2:
	return FIELD if compact else FULL_FIELD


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
	var half := get_viewport_rect().size * 0.5
	var camera := get_viewport().get_camera_2d()
	if camera:
		half /= camera.zoom
	else:
		half /= get_viewport().canvas_transform.get_scale()
	if field != FIELD:
		half = half.max(field.end + Vector2.ONE * VIEW_MARGIN)
	draw_rect(Rect2(-half, half * 2).grow(10), Color("17162e"))
	var side_edge := int(field.end.x) + 40
	var top_edge := int(field.end.y) + 18
	for side in [-1,1]:
		draw_set_transform(Vector2.ZERO, 0, Vector2(side,1))
		if half.x > side_edge:
			_city(side_edge, half, side, WEST if side < 0 else EAST)
		if half.y > top_edge:
			draw_set_transform(Vector2.ZERO, side * PI / 2)
			_city(top_edge, Vector2(half.y, field.end.x + 28), side, Color("9783c2"))
		draw_set_transform(Vector2(field.end.x * side, 0), 0, Vector2(side,1))
		_rooftop()
	draw_set_transform(Vector2.ZERO)
	# 看台外墙、金属包边与内侧压条。
	_panel(field.grow(18), 44, INK, Color("564b75"), 1)
	_panel(field.grow(12), 38, Color("40395d"), Color("73658f"), 2)
	_panel(field.grow(6), 32, INK)
	_panel(field, 26, Color("23213f"))
	_glow(Vector2(-136,-74),Vector2(710,490),Color("6b74b429"))
	_glow(Vector2(465,193),Vector2(538,420),Color("a3659333"))
	_panel(field, 26, Color.TRANSPARENT, Color("887ead"), 2)
	_panel(field.grow(-23), 19, Color.TRANSPARENT, PAINT, 2)
	_center()
	for side in [-1,1]:
		draw_set_transform(Vector2.ZERO, 0, Vector2(side,1))
		var tint := WEST if side < 0 else EAST
		if field != FIELD:
			_wing(tint)
		_end_zone(tint)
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
	# 局部原点在球门中心，通风机、连管和窗灯沿边线铺开。
	var h := field.end.y
	for i in ceili((field.size.y + 60) / 34):
		var y := i * 34 - h - 30
		var x := 19 + (i*11) % 19
		draw_rect(Rect2(x,y,54,32),Color("292744"))
		for col in 4:
			if (i*17+col*3)%7 > 3:
				var window := Vector2(x+5+col*9,y+7)
				draw_rect(Rect2(window,Vector2(5,8)),Color("eea78284"))
				_glow(window + Vector2(2,4),Vector2(10,14),Color("ffa68f2d"))
	draw_line(Vector2(27,-h),Vector2(27,h),INK,12)
	draw_line(Vector2(27,-h),Vector2(27,h),STEEL,4)
	for y in [68 - h, 0, h - 68]:
		_panel(Rect2(8,y-48,57,96),11,INK,Color("443c62"),2)
		_panel(Rect2(24,y-41,34,82),7,Color("343150"))
		for side in [-1,1]:
			draw_circle(Vector2(20,y+side*39),1.8,Color("756790"),true,-1,true)
		for i in range(-3,4):
			draw_line(Vector2(31,y+10*i-2),Vector2(51,y+10*i+2),INK,4,true)


func _center() -> void:
	for side in [-1,1]:
		draw_line(Vector2(0,side*114),Vector2(0,side*(field.end.y - 25)),PAINT,2,true)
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


func _wing(tint: Color) -> void:
	# 大球场的淡色分区和半场标线，镜头摇移时保留方向参照。
	var x := field.end.x * 0.5
	var y := field.end.y - 24.0
	_glow(Vector2(x, 0), Vector2(x, y), Color(tint, 0.04))
	draw_dashed_line(Vector2(x, -y), Vector2(x, y), FAINT, 2.0, 22.0)
	for side in [-1, 1]:
		var center := Vector2(x, side * 302)
		draw_arc(center, 64, 0, TAU, 52, PAINT, 2.0, true)
		draw_circle(center, 5.0, PAINT, true, -1, true)
		for i in range(-2, 3):
			if i == 0:
				continue
			var p := center + Vector2(i * 162, 0)
			draw_polyline(PackedVector2Array([p + Vector2(-6, -10), p + Vector2(6, 0),
					p + Vector2(-6, 10)]), Color(tint, 0.17), 4, true)


func _end_zone(tint: Color) -> void:
	# 运动场半圆与球门区，亮色只用在可走范围以外。
	var x := field.end.x
	_glow(Vector2(x-30,0),Vector2(335,420),Color(tint,0.065))
	draw_arc(Vector2(x-24,0),198,PI/2,3*PI/2,96,PAINT,2.5,true)
	draw_arc(Vector2(x-24,0),172,PI*0.59,PI*1.41,72,FAINT,2,true)
	draw_circle(Vector2(x-128,0),5,PAINT,true,-1,true)
	_panel(Rect2(x-86,-80,62,160),19,Color(tint,0.035),FAINT,2)
	_panel(Rect2(x-11,-57,6,114),3,Color(tint,0.32))
	for side in [-1,1]:
		var y: float = side * (field.end.y + 6.0)
		var strip := Vector2(x*0.55,y)
		_glow(strip,Vector2(235,95),Color(tint,0.17))
		_panel(Rect2(strip-Vector2(87,6),Vector2(174,12)),6,INK)
		_panel(Rect2(strip-Vector2(77,2),Vector2(154,4)),2,tint)
		draw_line(strip - Vector2(69,0),strip + Vector2(69,0),Color("fffbe59c"),1.5,true)
		strip = Vector2(x+6,side*139)
		_glow(strip,Vector2(88,149),Color(tint,0.21))
		_panel(Rect2(strip-Vector2(6,54),Vector2(12,108)),6,INK)
		_panel(Rect2(strip-Vector2(2,45),Vector2(4,90)),2,tint)
		draw_line(strip - Vector2(0,40),strip + Vector2(0,40),Color("fffbe59c"),1.5,true)
		var corner := Vector2(x-26,side*(field.end.y-26))
		draw_arc(corner,33,minf(0,side*PI/2),maxf(0,side*PI/2),24,tint,3,true)
		for i in 3:
			var tick := Vector2(x-119+i*13, y)
			draw_line(tick+Vector2(4,-side*3),tick+Vector2(-2,side*3),tint,4,true)


# Bake the static layers once on WebGL. Keep this viewport GPU-side, with
# no readback, and release it with the arena.
class FloorCache extends Sprite2D:
	var surface := SubViewport.new()
	var field := FIELD

	func _ready() -> void:
		get_viewport().size_changed.connect(_resize)
		_resize()

	func _resize() -> void:
		var camera := get_viewport().get_camera_2d()
		var ratio := camera.zoom if camera else Vector2.ONE
		var view := get_viewport_rect().size
		if camera:
			# 以原本单屏缓存为预算，留出镜头冲击余量。大场地只降低地板
			# 贴图分辨率，覆盖镜头可移动的整个区域，移动时无需重新烘焙。
			view += Vector2(10, 10 - 78)
			if field != FIELD:
				var extent := (view / ratio).max(field.grow(VIEW_MARGIN).size + Vector2(10, 10) / ratio)
				var density := minf(view.x / extent.x, sqrt(view.x * view.y / (extent.x * extent.y)))
				ratio = Vector2.ONE * density
				view = extent * ratio
		surface.size = Vector2i(view.ceil())
		surface.canvas_transform = Transform2D(0, ratio, 0, Vector2(surface.size) * 0.5)
		scale = Vector2.ONE / ratio
		surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func cached_floor() -> Sprite2D:
	var floor_sprite := FloorCache.new()
	floor_sprite.field = field
	floor_sprite.z_index = -10
	floor_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var surface := floor_sprite.surface
	surface.disable_3d = true
	surface.gui_disable_input = true
	floor_sprite.add_child(surface)
	surface.add_child(self)
	floor_sprite.texture = surface.get_texture()
	return floor_sprite
