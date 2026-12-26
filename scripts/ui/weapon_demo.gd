extends Control
## A looping attack diagram. Does not create actors, roll damage or touch the combat RNG.

const DogRunner = preload("res://scripts/ui/dog_runner.gd")
const Art = preload("res://scripts/utils/dog_portraits.gd")
const CONTACT := 0.54
const PERIOD := 1.45
const RELEASE := 0.12
const FLIGHT := 0.83
const BARREL := Vector2(52, 0)

var _weapon: WeaponData
var _dog_id := ""
var _runner: DogRunner
var _shot: Texture2D
var _pose_clock := 0.0
var _elapsed := 0.0
var _ready_to_run := false
var _anchor := Vector2.ZERO
var _approach := 0.0
var _rest := PackedVector2Array()
var _recoil := 0.0
var _muzzle := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())


func preview(id: String, weapon: WeaponData) -> void:
	if weapon == _weapon and _dog_id == id:
		return
	_elapsed = 0.0
	_weapon = weapon
	_shot = SpriteGenerator.get_sprite(SpriteGenerator.ShotArt.WEAPON_SHOTS.get(weapon.id, "bullet_normal"))
	if _dog_id != id:
		_dog_id = id
		_pose_clock = 0.0
		if _runner:
			_runner.free()
		_runner = DogRunner.new()
		var head := Sprite2D.new()
		_runner.setup(id, head, true)
		_ready_to_run = false
		_runner.add_child(head)
		add_child(_runner)
		_runner.scale = Vector2.ONE * 1.2
		_runner.advance(0, Vector2.ZERO, 0, 0)
		_rest = _runner.paws.duplicate()
	else:
		_runner._strike_left = 0.0
		_runner.advance(0, Vector2.ZERO, 0, 0)
		_runner.paws = _rest.duplicate()
	# 命中位置固定。近战先上步，范围技只稍微靠前，远程原地架枪。
	_anchor = Vector2(174, 70)
	_approach = 19.0 if weapon.attack_pattern == WeaponData.AttackPattern.THRUST else 10.0
	if weapon.weapon_type == WeaponData.WeaponType.RANGED:
		_anchor.x = 55
		_approach = 0.0
		_muzzle = WeaponManager.MUZZLES.get(weapon.id, Vector2.ZERO)
		_recoil = 2.0 if _muzzle == Vector2.ZERO else clampf(WeaponManager.RECOIL.get(weapon.id, 4.0), 2.0, 5.0)
	elif weapon.id in MeleeAttack.EXTENSIONS:
		_anchor.x = 117
		_approach = 22.0
	_runner.position = _anchor - Vector2(_approach, 0)
	queue_redraw()


func _process(delta: float) -> void:
	if not _runner:
		return
	if not _ready_to_run:
		_ready_to_run = DogRunner.prepare(_dog_id)
	_pose_clock += delta
	var previous := _elapsed
	_elapsed = fmod(_elapsed + delta, PERIOD)
	if _weapon.id in MeleeAttack.PAWS:
		# 跨过命中帧时，挥爪只扣除命中后的时间。后台回来跳过已经结束的动作。
		var age := _elapsed - CONTACT
		if age < 0 or age >= DogRunner.SWIPE_DURATION:
			_runner._strike_left = 0.0
		elif previous < CONTACT or previous + delta >= PERIOD:
			_runner.advance(delta - age, Vector2.ZERO, 0, 0)
			_runner.strike(Vector2.RIGHT)
			delta = age
	_step(delta)
	queue_redraw()


func _step(delta: float) -> void:
	var scale_x := _runner.scale.x
	if _approach == 0.0:
		# 先出膛再后坐。爪子固定在地面，弹道从出膛位置开始。
		var recoil := _recoil * (smoothstep(RELEASE, 0.18, _elapsed) - smoothstep(0.18, 0.38, _elapsed))
		_runner.position.x = _anchor.x - recoil
		_runner.advance(delta, Vector2.ZERO, 0, 0)
		for i in 4:
			_runner.pose_demo_paw(i, _rest[i] + Vector2(recoil / scale_x, 0))
		return
	var step_in := smoothstep(0.04, 0.43, _elapsed)
	var back := smoothstep(0.94, 1.32, _elapsed)
	var x := _anchor.x - _approach * (1.0 - step_in + back)
	var speed := maxf(0.0, x - _runner.position.x) / (scale_x * maxf(0.001, delta)) if step_in < 1.0 else 0.0
	_runner.position.x = x
	_runner.advance(delta, Vector2.RIGHT * speed, minf(speed / 120.0, 0.85), 0)
	if _runner._strike_left > 0.0:
		return
	# 演示区只够两小步。面向目标交替抬起对角爪，支撑脚抵消身体位移。
	var progress := back if back > 0.0 else step_in
	var distance := (-_approach if back > 0.0 else _approach) / scale_x
	for i in 4:
		var swing := smoothstep(0.0, 0.5, progress) if i == 1 or i == 2 else smoothstep(0.5, 1.0, progress)
		var lift := sin(PI * swing)
		_runner.pose_demo_paw(i, _rest[i] + Vector2(distance * (swing - progress), -4.0 * lift), lift)


func _sprite(tex: Texture2D, at: Vector2, width: float, tint := Color.WHITE) -> void:
	draw_texture_rect(tex, Rect2((at - Vector2.ONE * width / 2).round(), Vector2.ONE * width), false, tint)


func _target(at: Vector2, impact: float) -> void:
	var flash := clampf(1.0 - (_elapsed - impact) * 5.0, 0, 1) if _elapsed >= impact else 0.0
	var tint := Color.WHITE.lerp(Color(2, 1, 1), flash)
	if _weapon.id == "snow_claw" and _elapsed >= impact:
		tint = Color("74dbff").lerp(Color(2, 2, 2), flash)
	_sprite(SpriteGenerator.battle.enemy_basic, at, 30, tint)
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
	var origin := _runner.position
	draw_set_transform((_anchor if ranged else origin) + Vector2(0, 22), 0, Vector2(1, 0.38))
	draw_arc(Vector2.ZERO, 24, 0.45, PI - 0.45, 16, Color(Art.accent(_dog_id), 0.8), 2.8, true)
	draw_set_transform(Vector2.ZERO)
	var t := clampf((_elapsed - RELEASE) / FLIGHT, 0, 1)
	if ranged:
		# 复用实战枪口标记和霰弹枪倾角，球和飞盘离手后不再重复显示图标。
		if _muzzle != Vector2.ZERO:
			var start := _anchor + BARREL
			_shoot(start, t)
			var tilt := WeaponManager.SHOTGUN_TILT if _weapon.id == "shotgun" else 0.0
			if _weapon.id == "whistle_dart":
				tilt = start.angle_to_point(Vector2(215, 88))
			draw_set_transform(origin + BARREL, tilt)
			var rect := Rect2(-_muzzle * (36.0 / 96.0), Vector2(36, 36))
			draw_texture_rect(SpriteGenerator.get_sprite("icon_" + _weapon.id), rect, false)
			draw_set_transform(Vector2.ZERO)
			return
		_shoot(_anchor + Vector2(38, 0), t)
		if t > 0 and t < 1:
			return
	else:
		_strike(origin, t)
	if _weapon.id in MeleeAttack.EXTENSIONS:
		return
	_sprite(SpriteGenerator.get_sprite("icon_" + _weapon.id), origin + Vector2(36 + 8 * sin(t * PI), 5), 36)


func _shoot(start: Vector2, t: float) -> void:
	if _weapon.id in ["rubber_ball", "fetch_disc", "whistle_dart"]:
		var disc := _weapon.id == "fetch_disc"
		var path := PackedVector2Array([start, Vector2(186, 80), Vector2(247, 30), Vector2(300, 98)])
		if disc:
			# 穿过第一个目标，撞到第二个才折向第三个。
			path = PackedVector2Array([start, Vector2(162, 70), Vector2(231, 70), Vector2(288, 31)])
		if _weapon.id == "whistle_dart":
			path = PackedVector2Array([start, Vector2(215, 88), Vector2(296, 32)])
		var steps := path.size() - 1
		for i in steps:
			var a := path[i]
			var b := path[i + 1]
			draw_dashed_line(a, b, Color("a9d86c" if disc else "ce7a96"), 2, 5)
			_target(b, RELEASE + (i + 1) * FLIGHT / steps)
			if t > 0 and int(t * steps) == i:
				draw_set_transform(a.lerp(b, t * steps - i), (b - a).angle())
				var span := _shot.get_size() * 1.6
				draw_texture_rect(_shot, Rect2(-span * 0.5, span), false)
				draw_set_transform(Vector2.ZERO)
		return
	var end := Vector2(291, 70)
	var snow := _weapon.id == "snowball"
	if snow:
		for side in [-1, 1]:
			_target(end + Vector2(18, side * 30), 0.95)
	var rays := [0]
	if _weapon.id == "shotgun":
		rays = [-1, 0, 1]
	elif _weapon.pierce > 0:
		_target(Vector2(205, 70), 0.58)
		if _weapon.id == "ember_kite" and t > 0.55 and t < 0.84:
			draw_arc(Vector2(205,70), 42 * (t - 0.55) / 0.29, 0, TAU, 28, Color("ffbd59"), 3, true)
	for side in rays:
		var tip := end + Vector2(0, side * 48)
		draw_dashed_line(start, tip, Color("776152"), 2, 5)
		_target(tip, 0.95)
		if t > 0 and t < 1:
			var shot := start.lerp(tip, t)
			draw_set_transform(shot, (tip - start).angle())
			var span := _shot.get_size() * 1.6
			draw_line(Vector2(-26, 0), Vector2.ZERO, Color("aeedffab" if snow else "fdac5677"), 3, true)
			draw_texture_rect(_shot, Rect2(-span * 0.5, span), false)
			draw_set_transform(Vector2.ZERO)
	if _weapon.attack_pattern == WeaponData.AttackPattern.AREA and t >= 1:
		if snow:
			var spread := clampf((_elapsed - 0.95) * 3.5, 0, 1)
			draw_arc(end, 42 * spread, 0, TAU, 40, Color("8eeaff", 1 - spread), 3, true)
			for i in 10:
				var dir := Vector2.from_angle(i * TAU / 10 + 0.4)
				draw_circle(end + dir * (10 + 31 * spread), 4 - 3 * spread, Color(Color.WHITE, 1 - spread), true, -1, true)
		else:
			draw_arc(end, 41, 0, TAU, 24, Color("ff925bad"), 3)


func _strike(origin: Vector2, t: float) -> void:
	if _weapon.id in MeleeAttack.EXTENSIONS:
		var spring := _weapon.id == "spring_bone"
		var end := _anchor + Vector2(130 if spring else 105, 0)
		var push := 24 * smoothstep(CONTACT, CONTACT + 0.25, _elapsed) if spring else 0.0
		_target(end + Vector2(push, 0), CONTACT)
		var phase := (_elapsed - CONTACT) / 0.38
		var wrist := _runner.transform * _runner.paws[_runner.striking_paw]
		MeleeAttack.draw_extension(self, _weapon.id, origin, wrist, end, phase)
		return
	var strength := sin(PI * t)
	if _weapon.attack_pattern == WeaponData.AttackPattern.THRUST:
		for dx in [1, -1] if _weapon.id == "twin_fang" else [1]:
			var axis := Vector2(dx, 0)
			_target(_anchor + axis * 105, CONTACT)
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
			_target(_anchor + offset, CONTACT)
			if _weapon.id == "tesla_coil" and strength > 0.25:
				offset += _anchor - origin
				var bend := Vector2(0, 8 * sin(t * 22))
				var bolt := PackedVector2Array([origin, origin+offset*0.35+bend, origin+offset*0.62-bend, origin+offset])
				draw_polyline(bolt, Color(tint, strength), 5)
				draw_polyline(bolt, Color(Color.WHITE, strength), 2)
