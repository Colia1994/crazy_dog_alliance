class_name ArenaBorder
extends Node2D

const ARENA_HALF_WIDTH := 600.0
const ARENA_HALF_HEIGHT := 320.0
const FIELD := Rect2(-ARENA_HALF_WIDTH, -ARENA_HALF_HEIGHT, ARENA_HALF_WIDTH * 2, ARENA_HALF_HEIGHT * 2)
const FULL_FIELD := Rect2(-1080, -600, 2160, 1200)
const VIEW_MARGIN := 72.0
const WEST := Color("80ccff")
const EAST := Color("ffbd86")
const INK := Color("101228")
const DISTANCE := Color("13152e")
const VENTS := [Vector2(-407, -168), Vector2(776, 381)]
const POOLS := [Vector2(329, 138), Vector2(-761, 293)]
const SHADE := Color("0e122f65")

var field := FIELD
var _light := GradientTexture2D.new()


static func on_water(foot: Vector2, bounds: Rect2) -> bool:
	if ((foot - POOLS[0]) / Vector2(128, 57)).length_squared() < 1.0:
		return true
	return bounds == FULL_FIELD and ((foot - POOLS[1]) / Vector2(97, 42)).length_squared() < 1.0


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
	_city(half + Vector2.ONE * 12)
	_deck()
	_utilities()
	_parapet()
	_fade_edge(half)


# 远处楼群隐入和收波远景相同的夜色，避免镜头拉开时看到截断的墙体。
func _fade_edge(half: Vector2) -> void:
	for i in 4:
		var horizontal := i % 2 == 0
		var extent := half.x if horizontal else half.y
		var outer := half.y if horizontal else half.x
		var floor_end := field.end.y if horizontal else field.end.x
		var fade := clampf((outer - floor_end - 22) * 0.47, 4, 44)
		draw_set_transform(Vector2.ZERO, i * PI / 2)
		_wash(Rect2(-extent - 12, outer - fade - 4, extent * 2 + 24, fade),
				Color(DISTANCE, 0), DISTANCE)
		draw_rect(Rect2(-extent - 12, outer - 4, extent * 2 + 24, 16), DISTANCE)
	draw_set_transform(Vector2.ZERO)


func _wash(rect: Rect2, top: Color, bottom: Color) -> void:
	var a := rect.position
	var b := rect.end
	draw_polygon(PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]),
			PackedColorArray([top, top, bottom, bottom]))


func _glow(center: Vector2, radius: Vector2, color: Color) -> void:
	draw_texture_rect(_light, Rect2(center-radius, radius*2), false, color)


# 女儿墙外只有一小段景深。楼顶高度以墙沿为基准，平板扩大视野时露出更多天光。
func _city(half: Vector2) -> void:
	var edge := field.position.y
	_wash(Rect2(-half, 2 * half), Color("865077"), Color("121326"))
	_glow(Vector2(field.end.x * 0.5, edge), Vector2(640, 340), Color("ffb16a8c"))
	for layer in 2:
		var x := -half.x
		var i := layer * 13
		while x < half.x:
			var width := 44 + i * 37 % 67
			var y := edge - 22 - (i * 43 % 80) + layer * 32
			var color := Color("493960") if layer == 0 else Color("211e3d")
			draw_rect(Rect2(x, y, width + 1, half.y - y), color)
			draw_rect(Rect2(x + 8, y - 8, width * 0.36, 9), color)
			if i % 4 == 2:
				draw_line(Vector2(x + 17, y), Vector2(x + 17, y - 32), color, 3)
				draw_circle(Vector2(x + 17, y - 32), 2.5, Color("ff8788"))
			# 场地两侧能看到远楼正面，墙内的整片窗格省略。
			var visible_side := x < field.position.x or x + width > field.end.x
			var last := half.y if layer == 1 and visible_side else edge
			for row in ceili((last - y) / 23.0):
				for col in 3:
					var light := Vector2(x + 8 + (width - 16) * col / 3, y + 8 + 23 * row)
					var key := (i * 11 + row * 3 + col * 6) % 13
					if key < 6:
						draw_rect(Rect2(light, Vector2(8, 10)), Color(EAST if key < 3 else WEST, 0.42))
			x += width
			i += 1


func _deck() -> void:
	_wash(field, Color("363658"), Color("20203d"))
	_glow(Vector2(-310, -155), Vector2(858, 540), Color("4484b13e"))
	_glow(Vector2(437, 56), Vector2(676, 556), Color("be637943"))
	# 防水板错缝，接缝背光侧一条细亮边。
	var pitch := Vector2(240, 160)
	for row in range(-5, 4):
		var y := row * pitch.y + 74
		if y >= field.position.y and y < field.end.y:
			draw_rect(Rect2(field.position.x, y, field.size.x, 3), SHADE)
			draw_rect(Rect2(field.position.x, y + 3, field.size.x, 2), Color("acaed319"))
		var top := maxf(y, field.position.y)
		var height := minf(y + pitch.y, field.end.y) - top
		if height <= 0:
			continue
		for col in range(-5, 5):
			var x := col * pitch.x + (56 if row % 2 == 0 else -64)
			if x < field.position.x or x >= field.end.x:
				continue
			draw_rect(Rect2(x, top, 3, height), Color("10142f57"))
			draw_rect(Rect2(x + 3, top, 2, height), Color("a0b9e716"))
			if (col + row * 3) % 4 == 0:
				draw_rect(Rect2(x, top, minf(pitch.x, field.end.x - x), height), Color("a2b8ec08"))
	# 屋面存在落差的背光带。中心保留大块干净地面给角色和预警。
	_wash(Rect2(field.position, Vector2(field.size.x, 110)), Color("101129a0"), Color("10112900"))
	_wash(Rect2(field.position.x, field.end.y - 100, field.size.x, 100), Color(SHADE, 0), SHADE)
	for side in [-1, 1]:
		draw_set_transform(Vector2(field.end.x * side, 0), 0, Vector2(side, 1))
		_glow(Vector2(-32, 0), Vector2(280, field.end.y), Color(WEST if side < 0 else EAST, 0.11))
		for i in ceili(field.size.y / 112):
			var y := field.position.y + i * 112
			draw_line(Vector2(0, y), Vector2(-54, y + 39), SHADE, 5)
		draw_rect(Rect2(-54, field.position.y, 5, field.size.y), SHADE)
	draw_set_transform(Vector2.ZERO)


func _utilities() -> void:
	var wide := field == FULL_FIELD
	# 从画面外通到机组的管线槽，全部嵌在屋面，脚下不构成障碍。
	var fans: Vector2 = VENTS[0]
	_conduit(Vector2(field.position.x, fans.y), 0, fans.x - field.position.x - 83)
	_conduit(Vector2(fans.x + 43, field.position.y), PI / 2, fans.y - field.position.y - 45)
	_vent(fans)
	_pool(POOLS[0], 1.0, EAST)
	_stencil(Vector2(-378, 159))
	_drain(Vector2(388, -144))
	_wire(Vector2(74, field.position.y), Vector2(field.end.x, -102))
	_wire(Vector2(field.position.x, 89), Vector2(-100, field.end.y))
	if wide:
		_pool(POOLS[1], 0.77, WEST)
		_drain(Vector2(-733, -380))
		_drain(Vector2(-201, 474))
		_drain(Vector2(278, -427))
		_vent(VENTS[1])
		_conduit(Vector2(862, 381), 0, field.end.x - 862)
		_conduit(Vector2(736, 428), PI / 2, field.end.y - 428)
		_stencil(Vector2(816, -321))
	_tracks()
	_tower_shadow(Vector2(-field.end.x * 0.49, field.position.y))
	draw_set_transform(Vector2.ZERO)


func _conduit(start: Vector2, angle: float, length: float) -> void:
	draw_set_transform(start, angle)
	draw_rect(Rect2(0, -15, length, 33), Color("1d213e"))
	for y in [-8, 6]:
		draw_rect(Rect2(0, y - 4, length, 10), Color("3a405f"))
		draw_rect(Rect2(0, y - 4, length, 3), Color("596182"))
	for i in ceili(length / 83):
		var x := 14 + i * 83
		draw_rect(Rect2(x, -17, 10, 35), Color("222541"))
		draw_rect(Rect2(x, -17, 6, 32), Color("505275"))


# 嵌地双排风机。用百叶与压条压住扇叶，和可破坏的场景物件区分。
func _vent(center: Vector2) -> void:
	draw_set_transform(center)
	draw_rect(Rect2(-94, -52, 188, 105), Color("242842"))
	_wash(Rect2(-92, -50, 184, 100), Color("515576"), Color("343857"))
	draw_rect(Rect2(-87, -45, 174, 90), Color("242842"))
	for side in [-1, 1]:
		var p := Vector2(43 * side, 0)
		draw_circle(p, 39, Color("545b7b"), true, -1, true)
		draw_circle(p, 36, Color("171a33"), true, -1, true)
		draw_circle(p, 10, Color("1c1e39"), true, -1, true)
		draw_circle(p, 6, Color("4c526c"), true, -1, true)
		for radius in [20, 29]:
			draw_arc(p, radius, 0, TAU, 30, Color("626982a6"), 1.8, true)
		for i in 3:
			draw_line(p, p + Vector2.from_angle(i * TAU / 3 - PI / 2) * 36, Color("676e8d83"), 2, true)
		for y in [-1, 1]:
			draw_circle(Vector2(81 * side, y * 39), 2.4, Color("727f9d"))
			draw_rect(Rect2(94 * side, y * 54, -18 * side, y * 3).abs(), Color("8e876f"))
			draw_rect(Rect2(94 * side, y * 43, 3 * side, y * 14).abs(), Color("8e876f"))


func _drain(center: Vector2) -> void:
	draw_set_transform(center)
	draw_rect(Rect2(-72, -17, 144, 36), Color("515373"))
	draw_rect(Rect2(-72, -19, 144, 36), Color("212440"))
	for slot in 17:
		draw_rect(Rect2(-66 + 8 * slot, -14, 4, 28), Color("484967"))
	draw_rect(Rect2(-68, -2, 136, 4), Color("383b5a"))


# RF 检修区褪色的喷漆字样。直接画模板，不引入字体与文本布局。
func _stencil(at: Vector2) -> void:
	draw_set_transform(at, -0.03)
	var paint := Color("ddc2a238")
	for x in [-44, 4]:
		draw_rect(Rect2(x, -23, 10, 46), paint)
		draw_rect(Rect2(x + 10, -23, 24, 9), paint)
		draw_rect(Rect2(x + 10, -5, 19, 8), paint)
	draw_rect(Rect2(-18, -14, 9, 11), paint)
	draw_colored_polygon(PackedVector2Array([Vector2(-29, 3), Vector2(-16, 3),
			Vector2(-7, 23), Vector2(-19, 23)]), paint)
	for i in 5:
		draw_line(Vector2(-53 + i * 21, 33), Vector2(-60 + i * 21, 43), paint, 10)
	draw_line(Vector2(-42, 18), Vector2(31, -21), Color("2d314ea8"), 3, true)


# 暖月和楼群的倒影被雨水分成断开的色带，地面反光保持在弹幕亮度以下。
func _pool(at: Vector2, factor: float, tint: Color) -> void:
	draw_set_transform(at, -0.045, Vector2.ONE * factor)
	var silhouette := PackedVector2Array([
			Vector2(-164, -47), Vector2(-71, -58), Vector2(-29, -78), Vector2(91, -75),
			Vector2(115, -50), Vector2(171, -31), Vector2(134, -18), Vector2(154, -2),
			Vector2(117, 12), Vector2(112, 39), Vector2(59, 48), Vector2(21, 82),
			Vector2(-68, 74), Vector2(-123, 54), Vector2(-97, 26), Vector2(-177, 13),
			Vector2(-143, -6), Vector2(-189, -11), Vector2(-117, -34)])
	draw_colored_polygon(silhouette, Color("191e43ad"))
	draw_polyline(silhouette, Color("afb9fe29"), 2, true)
	_glow(Vector2(9, 0), Vector2(199, 96), Color(tint, 0.34))
	# 避免圆形亮斑被误认成可拾取物，将月面分为错开的反光切片。
	if tint == EAST:
		for i in range(-7, 8):
			var w := 47 * sqrt(1.0 - i * i / 64.0)
			draw_rect(Rect2(24 - w + i * 13 % 7, i * 6, 2 * w, 4 if i % 3 else 6), Color(tint, 0.23))
	else:
		for i in 6:
			draw_rect(Rect2(-54 + i * 14, -40, 8, 82 - i * 17 % 30), Color(tint, 0.2))
	for i in 6:
		var height := 31 + (i * 29 if tint == EAST else i * 41 + 11) % 50
		var x := -107 + i * 36
		draw_rect(Rect2(x, -46, 30, height), Color("262744ad"))
		draw_rect(Rect2(x + 7, height - 46, 16, 5), Color("262744ad"))
		for j in 3:
			draw_rect(Rect2(x + 5 + j * 7, height - 59, 4, 6), Color(tint, 0.27))
	for i in 13:
		var x := (i * 113) % 241 - 148
		var y := (i * 37) % 107 - 54
		draw_rect(Rect2(x, y, 20 + i * 17 % 60, 3), Color("acbdf83d"))
	for i in 3:
		var pos := Vector2(141 - 78 * i, 51 + i * 22)
		draw_set_transform(at + pos * factor, -0.04, Vector2(1.0, 0.23) * factor)
		draw_circle(Vector2.ZERO, 16 - i * 4, Color("899cd92b"))


func _wire(start: Vector2, end: Vector2) -> void:
	draw_set_transform(Vector2.ZERO)
	for strand in 2:
		var p := PackedVector2Array()
		for step in 27:
			var t := step / 26.0
			var point := start.lerp(end, t)
			point.y += sin(t * PI) * (0.12 + strand * 0.07) * start.distance_to(end)
			p.append(point)
			if strand == 0 and step % 6 == 3:
				draw_line(point, point + Vector2(-5, 10), SHADE, 11, true)
		draw_polyline(p, SHADE, 5 if strand == 0 else 3, true)


# 水洼旁的湿脚印越走越淡，落叶聚在排水口和墙下，不参与拾取。
func _tracks() -> void:
	for i in 7:
		var x := 388 + cos(i * 0.67) * 19 + (10 if i % 2 else -10)
		var y := 63 - 27 * i
		var tint := Color("101330", 0.48 - i * 0.05)
		draw_set_transform(Vector2(x, y), -sin(i * 0.67) * 0.53)
		draw_circle(Vector2.ZERO, 6, tint, true, -1, true)
		for toe in [Vector2(-7, -6), Vector2(0, -10), Vector2(7, -6)]:
			draw_circle(toe, 2.7, tint, true, -1, true)
	for corner in [Vector2(479, -134), Vector2(-field.end.x + 78, -51), Vector2(-289, 248),
			Vector2(field.end.x - 107, field.end.y - 58)]:
		for i in 5:
			var pos: Vector2 = corner + Vector2(i * 49 % 85 - 21, i * 19 % 53 - 17)
			draw_set_transform(pos, i * 1.8 + corner.x)
			var tint := Color("f5bb7752") if i % 2 else Color("dd836559")
			draw_colored_polygon(PackedVector2Array([Vector2(-11, 1), Vector2(-2, -4),
					Vector2(5, -2), Vector2(10, 1), Vector2(0, 5)]), tint)
			draw_line(Vector2(13, 2), Vector2(-6, 0), SHADE, 2)


func _tower_shadow(origin: Vector2) -> void:
	draw_set_transform(origin)
	for side in [-1, 1]:
		var post := Vector2(side * 32, 0)
		draw_line(post, post + Vector2(63, 101), SHADE, 7)
		draw_line(post, Vector2(-post.x + 57, 94), SHADE, 5)
	draw_colored_polygon(PackedVector2Array([Vector2(11, 95), Vector2(108, 95),
			Vector2(175, 201), Vector2(126, 201), Vector2(92, 198), Vector2(77, 199)]), SHADE)
	draw_line(Vector2(121, 201), Vector2(137, 227), SHADE, 4)


func _parapet() -> void:
	var w := field.end.x
	var h := field.end.y
	# 下沿露出近处的楼体、幕墙和办公室窗灯。
	draw_set_transform(Vector2(0, h))
	draw_rect(Rect2(-w - 19, 0, field.size.x + 38, 256), DISTANCE)
	for i in floori(field.size.x / 36):
		var x := -w + i * 36
		draw_rect(Rect2(x, 23, 30, 57), Color("272747"))
		if i % 7 in [1, 2, 4]:
			var tint := EAST if i % 5 < 3 else WEST
			draw_rect(Rect2(x + 3, 27, 24, 35), Color(tint, 0.49))
			draw_rect(Rect2(x + 11, 26, 4, 36), Color("222344"))
			draw_rect(Rect2(x + 3, 34, 24, 4), Color("222344"))
			_glow(Vector2(x + 15, 43), Vector2(54, 58), Color(tint, 0.13))
	# 墙外斜撑、立柱、双横杆。边缘灯只沿压顶，脚下可走到整块地砖的边缘。
	draw_set_transform(Vector2(0, -h))
	for y in [-41, -30]:
		draw_rect(Rect2(-w - 9, y, field.size.x + 18, 4), INK)
		draw_rect(Rect2(-w - 9, y - 1, field.size.x + 18, 1), Color("a280a0"))
	var count := ceili(field.size.x / 96)
	for i in count + 1:
		var x := -w + field.size.x * i / count
		draw_rect(Rect2(x - 4, -44, 8, 43), INK)
		draw_rect(Rect2(x - 4, -44, 3, 33), Color("615575"))
		draw_line(Vector2(x, -39), Vector2(x + 22, -15), INK, 4)
	_tank(Vector2(-w * 0.49, -h))
	for side in [-1, 1]:
		var tint := WEST if side < 0 else EAST
		draw_set_transform(Vector2(w * side, 0), PI / 2, Vector2(1, -side))
		_coping(h, tint)
		for y in [-h * 0.58, h * 0.45]:
			draw_rect(Rect2(y - 66, 19, 132, 41), INK)
			draw_rect(Rect2(y - 62, 22, 124, 33), Color("35365a"))
			for i in 14:
				draw_rect(Rect2(y - 56 + i * 8, 25, 5, 25), INK)
		draw_set_transform(Vector2(0, h * side), 0, Vector2(1, side))
		_coping(w + 19, tint)
	draw_set_transform(Vector2.ZERO)


func _coping(extent: float, tint: Color) -> void:
	draw_rect(Rect2(-extent, 0, extent * 2, 20), INK)
	draw_rect(Rect2(-extent, 8, extent * 2, 10), Color("585578"))
	draw_rect(Rect2(-extent, 8, extent * 2, 3), Color("9891b5"))
	for i in range(-floori(extent / 120), floori(extent / 120) + 1):
		var x := i * 120
		draw_rect(Rect2(x - 2, 8, 4, 10), INK)
		if i % 3 == 0:
			draw_rect(Rect2(x - 28, 3, 56, 4), tint)
			_glow(Vector2(x, 5), Vector2(118, 108), Color(tint, 0.27))


func _tank(at: Vector2) -> void:
	draw_set_transform(at, 0, Vector2(1, 0.54))
	for side in [-1, 1]:
		draw_rect(Rect2(30 * side, -42, 6, 42), INK)
		draw_line(Vector2(-30 * side, 0), Vector2(30 * side, -40), INK, 5)
	draw_rect(Rect2(-44, -95, 88, 61), INK)
	draw_rect(Rect2(-39, -93, 29, 55), Color("44405f"))
	draw_rect(Rect2(-10, -93, 44, 55), Color("302c4e"))
	draw_rect(Rect2(37, -93, 4, 55), Color("b77873"))
	for y in [-84, -48]:
		draw_rect(Rect2(-46, y, 92, 6), INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-52, -91), Vector2(0, -120), Vector2(52, -91)]), INK)
	draw_line(Vector2(0, -120), Vector2(51, -91), Color("cb9086"), 3, true)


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
