extends Control
## A looping attack diagram. Does not create actors, roll damage or touch the combat RNG.

var _weapon: WeaponData
var _dog: Texture2D
var _elapsed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())


func preview(id: String, weapon: WeaponData) -> void:
	if weapon != _weapon:
		_elapsed = 0.0
	_weapon = weapon
	_dog = SpriteGenerator.get_sprite("dog_" + id)
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed = fmod(_elapsed + delta, 1.45)
	queue_redraw()


func _sprite(tex: Texture2D, at: Vector2, width: float, tint := Color.WHITE) -> void:
	draw_texture_rect(tex, Rect2((at - Vector2.ONE * width / 2).round(), Vector2.ONE * width), false, tint)


func _target(at: Vector2, impact: float) -> void:
	var flash := clampf(1.0 - absf(_elapsed - impact) * 6.0, 0, 1)
	_sprite(SpriteGenerator.get_sprite("enemy_basic"), at, 30, Color.WHITE.lerp(Color(2, 1, 1), flash))
	if flash > 0:
		for i in 6:
			var dir := Vector2.from_angle(i * PI / 3 + 0.2)
			draw_line(at + dir * 15, at + dir * (15 + flash * 9), Color("ffda87"), 2)


func _draw() -> void:
	if _weapon == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("1a1730"))
	for x in 12:
		draw_line(Vector2(14 + x * 32, 0), Vector2(14 + x * 32, size.y), Color("292243"), 1)
	for y in 5:
		draw_line(Vector2(0, 6 + y * 32), Vector2(size.x, 6 + y * 32), Color("292243"), 1)
	var ranged := _weapon.weapon_type == WeaponData.WeaponType.RANGED
	var origin := Vector2(55 if ranged else 174, 70)
	var t := clampf((_elapsed - 0.12) / 0.83, 0, 1)
	if ranged:
		_shoot(origin, t)
	else:
		_strike(origin, t)
	_sprite(_dog, origin - Vector2(0, 3 * absf(sin(_elapsed * 4.33))), 54)
	_sprite(SpriteGenerator.get_sprite("icon_" + _weapon.id), origin + Vector2(33 + 8 * sin(t * PI), 5), 36)


func _shoot(origin: Vector2, t: float) -> void:
	var start := origin + Vector2(38, 0)
	if _weapon.id == "rubber_ball":
		var path := PackedVector2Array([start, Vector2(186, 80), Vector2(247, 30), Vector2(300, 98)])
		for i in 3:
			var a := path[i]
			var b := path[i + 1]
			draw_dashed_line(a, b, Color("ce7a96"), 2, 5)
			_target(b, 0.12 + (i + 1) * 0.83 / 3)
			if int(t * 3) == i:
				_sprite(SpriteGenerator.get_sprite("bullet_ball"), a.lerp(b, t*3 - i), 16)
		return
	var end := Vector2(291, 70)
	var rays := [0]
	if _weapon.id == "shotgun":
		rays = [-1, 0, 1]
	elif _weapon.pierce > 0:
		_target(Vector2(205, 70), 0.58)
	for side in rays:
		var tip := end + Vector2(0, side * 48)
		draw_dashed_line(start, tip, Color("776152"), 2, 5)
		_target(tip, 0.95)
		if t > 0 and t < 1:
			var shot := start.lerp(tip, t)
			draw_line(shot, shot - (tip-start).normalized()*19, Color("fdac56"), 3)
			draw_circle(shot, 5, Color("fff1b7"))
	if _weapon.attack_pattern == WeaponData.AttackPattern.AREA and t >= 1:
		draw_arc(end, 41, 0, TAU, 24, Color("ff925bad"), 3)


func _strike(origin: Vector2, t: float) -> void:
	var strength := sin(PI * t)
	if _weapon.attack_pattern == WeaponData.AttackPattern.THRUST:
		for dx in [1, -1] if _weapon.id == "twin_fang" else [1]:
			var axis := Vector2(dx, 0)
			_target(origin + axis * 105, 0.54)
			draw_line(origin, origin + axis * strength * 118, Color("ff9078"), 9)
			draw_line(origin, origin + axis * strength * 118, Color("fff3c2"), 3)
		return
	var tint := Color("ffcf75")
	if _weapon.id == "frost_bell": tint = Color("73edfb")
	if _weapon.id == "tesla_coil": tint = Color("c897ff")
	var radius := 0.4 + strength * 0.6
	if _weapon.id != "tesla_coil":
		draw_set_transform(origin, 0, Vector2(1.7, 1))
		draw_circle(Vector2.ZERO, 63 * radius, Color(tint, 0.14 * strength))
		draw_arc(Vector2.ZERO, 63 * radius, 0, TAU, 36, Color(tint, strength), 3)
		draw_set_transform(Vector2.ZERO)
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			var offset := Vector2(dx*74, dy*38)
			if _weapon.id == "riot_shield" and t >= 0.5:
				offset *= 1.0 + (t - 0.5) * 0.8
			_target(origin + offset, 0.54)
			if _weapon.id == "tesla_coil" and strength > 0.25:
				var bend := Vector2(0, 8 * sin(t * 22))
				var bolt := PackedVector2Array([origin, origin+offset*0.35+bend, origin+offset*0.62-bend, origin+offset])
				draw_polyline(bolt, Color(tint, strength), 5)
				draw_polyline(bolt, Color(Color.WHITE, strength), 2)
