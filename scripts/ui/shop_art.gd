extends RefCounted

# 类别看底形和徽记，品质看品名及其下方的菱形刻度。两套标记互不占用颜色。
const A := preload("res://scripts/ui/arcade.gd")
const BLADE := Color("ffac72")
const BAG := Color("69e7ce")
const TEXT := Color("edf2ff")
const MUTED := Color("b6c4dc")
const NIGHT := Color("19233a")


static func _plate(c: Control, r: Rect2, ink: Color, radius: int) -> void:
	var box := A.box(ink, ink, 0)
	box.set_corner_radius_all(radius)
	c.draw_style_box(box, r)


static func _slab(c: Control, rect: Rect2, skew: float, ink: Color) -> void:
	var dx := Vector2(skew, 0)
	c.draw_colored_polygon(PackedVector2Array([rect.position + dx,
			Vector2(rect.end.x, rect.position.y), rect.end - dx, Vector2(rect.position.x, rect.end.y)]), ink)


# 两种剪影在货架和下方管理入口复用。
static func emblem(c: Control, pos: Vector2, weapon: bool, ink: Color, back: Color) -> void:
	if weapon:
		for angle in [-PI / 4, PI / 4]:
			c.draw_set_transform(pos, angle)
			c.draw_colored_polygon(PackedVector2Array([Vector2(0,-14),Vector2(3,-10),
					Vector2(2,5),Vector2(-2,5),Vector2(-3,-10)]), ink)
			c.draw_line(Vector2(-6,6),Vector2(6,6),ink,2.6,true)
			c.draw_line(Vector2(0,6),Vector2(0,12),ink,3.2,true)
			c.draw_circle(Vector2(0,13),2.2,ink,true,-1,true)
	else:
		c.draw_set_transform(pos)
		c.draw_arc(Vector2(0,-7),5,PI,TAU,14,ink,2.6,true)
		_plate(c, Rect2(-10,-9,20,20), ink, 5)
		_plate(c, Rect2(-13,1,26,9), ink, 3)
		_plate(c, Rect2(-7,1,14,7), back, 2)
		c.draw_line(Vector2(-4,-4), Vector2(4,-4), back, 2, true)
		c.draw_line(Vector2(3,3), Vector2(3,6), ink, 2, true)
	c.draw_set_transform(Vector2.ZERO)


static func surface(weapon: bool, tier: int, locked: bool) -> StyleBoxFlat:
	var fill := Color("302337") if weapon else Color("1c2941")
	var box := A.box(fill, A.GOLD if locked else A.TIERS[tier], 3 if locked else 0, 4)
	box.set_corner_radius_all(10 if weapon else 24)
	return box


static func header(c: Panel, weapon: bool, tier: int) -> void:
	var accent := BLADE if weapon else BAG
	var ink := Color("331f27") if weapon else Color("102b32")
	var center := Vector2(61,101)
	var r := Rect2(3,3,c.size.x - 6,151)
	var top := A.box(Color("472b3e") if weapon else Color("1c3749"), Color.TRANSPARENT, 0)
	top.corner_radius_top_left = 8 if weapon else 21
	top.corner_radius_top_right = top.corner_radius_top_left
	top.corner_radius_bottom_left = 0
	top.corner_radius_bottom_right = 0
	c.draw_style_box(top, r)
	# 亮度集中在物件一侧，留出平静的品名区。
	var glow := Color(accent, 0.08)
	c.draw_polygon(PackedVector2Array([Vector2(3,53),Vector2(146,53),Vector2(146,154),Vector2(3,154)]),
			PackedColorArray([Color.TRANSPARENT,Color.TRANSPARENT,Color.TRANSPARENT,glow]))
	if weapon:
		_slab(c, Rect2(9,59,94,95),34,Color("ff884b35"))
		_slab(c, Rect2(77,59,42,95),34,Color("ff995345"))
		_slab(c, Rect2(12,13,143,34),14,BLADE)
		_slab(c, Rect2(145,13,20,34),14,BLADE)
	else:
		c.draw_circle(center,43,Color("79dfd11a"),true,-1,true)
		c.draw_arc(center,43,0.6,4.6,36,Color("6cf9d762"),1.8,true)
		c.draw_circle(center + Vector2(38,-20),3,Color("a5f3dba0"),true,-1,true)
		_plate(c, Rect2(14,13,132,34),BAG,17)
	emblem(c,Vector2(36,30),weapon,ink,accent)
	for n in tier + 1:
		c.draw_set_transform(Vector2(125 + 12*n,119),PI / 4)
		c.draw_rect(Rect2(-3.4,-3.4,6.8,6.8),A.TIERS[tier])
	c.draw_set_transform(Vector2.ZERO)


static func lock_icon(b: Button, locked: bool) -> void:
	var ink := A.INK if locked else Color("c7d3e4")
	var base := A.GOLD if locked else NIGHT
	var center := Vector2(23, b.size.y * 0.5)
	b.draw_set_transform(center)
	b.draw_arc(Vector2(0,-3), 6, PI, TAU, 16, ink, 2.6, true)
	b.draw_line(Vector2(-6,-3), Vector2(-6,1), ink, 2.6, true)
	if locked:
		b.draw_line(Vector2(6,-3), Vector2(6,1), ink, 2.6, true)
	_plate(b,Rect2(-9,0,18,12),ink,3)
	b.draw_circle(Vector2(0,6),2.2,base,true,-1,true)
	b.draw_set_transform(Vector2.ZERO)


static func link_icon(c: Control) -> void:
	var at := Vector2(20, c.size.y * 0.5)
	c.draw_set_transform(at, -PI / 4)
	for side in [-1,1]:
		var x: float = 7.0 * side
		var a := -PI / 2 if side == 1 else PI / 2
		c.draw_arc(Vector2(x,0),4.5,a,a+PI,12,BAG,2.1,true)
		for y in [-4.5,4.5]:
			c.draw_line(Vector2(x,y),Vector2(x-side*5,y),BAG,2.1,true)
	c.draw_line(Vector2(-6,0),Vector2(6,0),BAG,2.3,true)
	c.draw_set_transform(Vector2.ZERO)
