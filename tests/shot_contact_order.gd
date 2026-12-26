# godot --headless --fixed-fps 60 --script res://tests/shot_contact_order.gd
extends SceneTree

var attrs := AttributeSystem.new()
var db := ItemDatabase.new()
var hits := ""
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	root.add_child(db)
	root.add_child(attrs)
	await _shotgun()
	for child in scene.get_children():
		child.queue_free()
	await process_frame
	await _contacts()
	print("Shot contact order failures: ", failures)
	quit(int(failures > 0))


func _enemy(label: String, pos: Vector2):
	var e = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	e.position = pos
	current_scene.add_child(e)
	e.set_physics_process(false)
	e.current_hp = 500
	e.damaged.connect(func(_amount): hits += label)
	return e


func _shotgun() -> void:
	var arm = load("res://scripts/core/weapon_manager.gd").new()
	current_scene.add_child(arm)
	arm.set_physics_process(false)
	arm.attribute_system = attrs
	arm.add_weapon(db.get_weapon_by_id("shotgun"))
	var gun = arm.weapon_sprites[0]
	var muzzle: Vector2 = gun.get_meta("base_pos") + Vector2.DOWN * float(gun.get_meta("barrel"))
	# 两个实体相距 22，枪口落在两个受击圆内。自瞄选离玩家近的那只。
	var a = _enemy("A", muzzle + Vector2.UP * 11)
	var b = _enemy("B", muzzle + Vector2.DOWN * 11)
	var first := []
	for volley in 2:
		hits = ""
		if volley == 1:
			a.position = muzzle + Vector2.DOWN * 11
			b.position = muzzle + Vector2.UP * 11
		arm._update_target()
		_check(arm.target_enemy == (b if volley == 0 else a), "auto aim before firing")
		arm._fire_weapon(0)
		arm.target_enemy = a if volley == 0 else b  # 离膛后换目标不能影响飞行中的三颗子弹。
		var shots := get_nodes_in_group("player_attacks")
		_check(shots.size() == 3, "three pellets")
		for shot in shots:
			_check(shot.global_position.is_equal_approx(muzzle), "muzzle contact")
			if volley == 1:
				_check(shot in first, "second volley must exercise pooled pellets")
		first = shots
		for frame in 5:
			await physics_frame
		_check(hits == ("BBB" if volley == 0 else "AAA"), "shotgun hit " + hits)
	_check(a.current_hp == 476 and b.current_hp == 476, "three full hits per volley")


func _shot(id: String, aim_id: int):
	var shot = load("res://scenes/weapons/projectile.tscn").instantiate()
	current_scene.add_child(shot)
	shot.setup(Vector2.RIGHT, db.get_weapon_by_id(id), 0, attrs, aim_id)
	return shot


func _contacts() -> void:
	# 三个受击圆与空投都覆盖弹头，C 离触点最近，场景顺序则为 A、B、C。
	var a = _enemy("A", Vector2(14, 0))
	var b = _enemy("B", Vector2(-7, 12))
	var c = _enemy("C", Vector2(-6, -10))
	var parcel = load("res://scripts/core/snack_tree.gd").new()
	var roll = parcel.plan(12345, 1, 24)
	roll.hp = 500
	parcel.setup(roll, Vector2.ZERO)
	parcel.position = Vector2.ZERO
	current_scene.add_child(parcel)
	parcel.approach(1.0)
	parcel.struck.connect(func(_at, _loss, _broken): hits += "P")
	await process_frame

	var probe = _shot("pistol", c.get_instance_id())
	for node in [b, a, parcel, c]:
		probe._contacts[node] = 1.0
	var order := [parcel, c, a, b]
	for i in order.size():
		for j in order.size():
			_check(probe._closer(order[i], order[j]) == (i < j), "strict contact order")
	probe._contacts[a] = 0.99999999
	_check(probe._closer(a, parcel) and probe._closer(a, c), "no epsilon for separate contacts")
	probe.free()

	await _fire("pistol", 0, "PA")
	await _fire("pistol", parcel.get_instance_id(), "PA")
	await _fire("crossbow", b.get_instance_id(), "PBA")
	await _fire("rubber_ball", a.get_instance_id(), "PACB")
	await _fire("fetch_disc", c.get_instance_id(), "PCAB")
	# 一个物理步扫过所有目标。即便锁定 B，严格在前的 A 也挡住后方的空投。
	a.position = Vector2(35, 0)
	b.position = Vector2(56, 0)
	c.position = Vector2(100, 0)
	parcel.position = Vector2(80, 0)
	await _fire("pistol", b.get_instance_id(), "A")


func _fire(id: String, aim_id: int, expected: String) -> void:
	hits = ""
	var rng := RandomNumberGenerator.new()
	rng.state = attrs.combat_rng.state
	for label in expected:
		if label != "P":
			rng.randf()
	var shot = _shot(id, aim_id)
	shot.speed = 6600
	for frame in 8:
		await physics_frame
	_check(hits == expected, id + " hit " + hits + ", expected " + expected)
	_check(not is_instance_valid(shot), id + " shot not consumed")
	_check(attrs.combat_rng.state == rng.state, id + " crit RNG must count enemy hits only")
