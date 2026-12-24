# godot --headless --fixed-fps 60 --script res://tests/projectile_paths.gd
extends SceneTree

const SHOT := "res://scenes/weapons/projectile.tscn"
const ENEMY := "res://scenes/enemies/enemy_base.tscn"
const Art := preload("res://scripts/utils/shot_art.gd")
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var scene := Node2D.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _run() -> void:
	root.add_child(scene)
	root.add_child(db)
	root.add_child(attrs)
	var count := 0
	for w in db.get_all_weapons():
		if w.weapon_type != WeaponData.WeaponType.RANGED:
			continue
		count += 1
		scene.rotation = 0.32
		for tier in 4:
			var dir := Vector2.from_angle(0.7 + PI * 0.5 * tier)
			var shot = _shot(w.id, dir, tier)
			shot.set_physics_process(false)
			var origin := Vector2(50, -42)
			shot.global_position = origin
			var reach := DamageCalculator.reach(w, tier, attrs)
			shot._physics_process(1.0 / 60)
			_check(shot.global_position.is_equal_approx(origin + 10 * dir), w.id + " first step")
			_check(Vector2.from_angle(shot.global_rotation).is_equal_approx(dir), w.id + " heading")
			_check(shot._shot == Art.WEAPON_SHOTS[w.id], w.id + " art")
			shot._physics_process(1.5)
			_check(is_equal_approx(shot.distance_traveled, reach)
					and shot.global_position.is_equal_approx(origin + reach * dir), w.id + " overshot range, tier " + str(tier))
			shot.free()
		scene.rotation = 0.0
		await _flight(w)
	_check(count == 16, "every ranged weapon")
	await _origin()
	await _grazing_hit()
	await _endpoint()
	await _redirect()
	await _turn_trail()
	print("Projectile paths: ", count, " weapons, failures: ", failures)
	quit(int(failures > 0))


func _shot(id: String, dir := Vector2.RIGHT, tier := 0):
	var shot = load(SHOT).instantiate()
	scene.add_child(shot)
	shot.setup(dir, db.get_weapon_by_id(id), tier, attrs)
	return shot


func _target(pos: Vector2):
	var target = load(ENEMY).instantiate()
	target.position = pos
	scene.add_child(target)
	target.set_physics_process(false)
	target.current_hp = 500
	return target


func _clear() -> void:
	for child in scene.get_children():
		child.queue_free()
	await process_frame


func _flight(w: WeaponData) -> void:
	# 反序创建目标，确保同一步横穿多个敌人时，先碰到的先消耗穿透。
	var behind = _target(Vector2(104, 0))
	var near = _target(Vector2(42, 0))
	var edge := 76 if w.id == "rocket_launcher" else 42
	var in_radius = _target(Vector2(42, edge))
	var outside = _target(Vector2(42, edge + 1))
	var shot = _shot(w.id)
	# 隔离第一发爆炸的边界，折返另由独立用例验证。
	if w.id == "gear_hound":
		shot.bounce_remaining = 0
	shot.speed = 6900
	for i in 6:
		await physics_frame
	var amount := DamageCalculator.calculate_damage(w, 0, attrs)
	_check(near.current_hp == 500 - amount, w.id + " skipped first target or hit twice")
	if w.attack_pattern == WeaponData.AttackPattern.AREA:
		_check(in_radius.current_hp == 500 - amount * 0.5 and outside.current_hp == 500,
				w.id + " wrong blast center or radius")
	elif w.bounce == 0:
		_check(behind.current_hp == (500 - amount if w.pierce == 1 else 500), w.id + " pierce order")
	await _clear()


func _origin() -> void:
	# 敌人先入树再摆放时，物理服务器可能暂时还在用默认原点。
	var moved = _target(Vector2.ZERO)
	moved.position = Vector2(63, 72)
	var shot = _shot("pistol")
	shot.position = Vector2(63, -80)
	for i in 10:
		await physics_frame
	_check(moved.current_hp == 500, "ghost contact at spawn")
	await _clear()


func _grazing_hit() -> void:
	# 圆心在两次常规采样之间，只有半径 4+12 的扫掠范围能打中。
	var edge = _target(Vector2(55, 15.6))
	var miss = _target(Vector2(25, 16.4))
	_shot("pistol")
	for i in 10:
		await physics_frame
	_check(edge.current_hp == 493 and miss.current_hp == 500, "grazing hit at 60 Hz")
	await _clear()


func _endpoint() -> void:
	var end = _target(Vector2(195, 0))
	var beyond = _target(Vector2(197, 0))
	var shot = _shot("crossbow")
	shot.max_range = 180.0
	for i in 24:
		await physics_frame
	_check(end.current_hp == 485 and beyond.current_hp == 500 and not is_instance_valid(shot),
			"last physics step was skipped or exceeded range")
	await _clear()


func _redirect() -> void:
	var first = _target(Vector2(50, 0))
	var second = _target(Vector2(36, 50))
	var past_turn = _target(Vector2(100, 0))
	var shot = _shot("rubber_ball")
	shot.speed = 6600
	shot.max_range = 120
	for i in 8:
		await physics_frame
	_check(first.current_hp == 492 and second.current_hp == 492 and past_turn.current_hp == 500,
			"bounce must leave the incoming path and share its original distance budget")
	await _clear()


func _turn_trail() -> void:
	var first = _target(Vector2(88, 0))
	_target(Vector2(72, 100))
	var shot = _shot("rubber_ball")
	_check(shot._trail_length == 0.0, "trail drawn behind muzzle before firing")
	for i in 12:
		await physics_frame
		if first.current_hp < 500:
			break
	_check(first.current_hp == 492 and is_instance_valid(shot) and shot.direction.is_equal_approx(Vector2.DOWN)
			and Vector2.from_angle(shot.global_rotation).is_equal_approx(Vector2.DOWN)
			and is_equal_approx(shot.position.x, 72.0) and is_equal_approx(shot._trail_length, shot.position.y)
			and is_equal_approx(shot.distance_traveled, 72.0 + shot.position.y),
			"incorrect bounce point, trail or remaining travel")
	await _clear()
