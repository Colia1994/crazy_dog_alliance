extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/ranged_gear.gd
var manager
var attrs := AttributeSystem.new()
var failures := 0
var shots := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(attrs)
	manager = load("res://scripts/core/weapon_manager.gd").new()
	arena.add_child(manager)
	manager.attribute_system = attrs
	manager.set_physics_process(false)
	manager.weapon_fired.connect(func(_index): shots += 1)
	await _test_shotgun()
	await _test_ball()
	await _test_custom_scene()
	await _test_range()
	await _test_pistol()
	await _test_barrel()
	await _test_signature_shots()
	await _test_offset()
	print("Ranged gear checks failed: ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _target(pos: Vector2):
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	enemy.position = pos
	current_scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.current_hp = 100
	return enemy


func _fire(id: String, reach: int = 200, chance: float = 0.0, custom: PackedScene = null) -> Array:
	var weapon := WeaponData.new()
	weapon.id = id
	weapon.projectile_scene = custom
	weapon.weapon_type = WeaponData.WeaponType.RANGED
	weapon.attack_pattern = WeaponData.AttackPattern.PROJECTILE
	weapon.damage_scaling = WeaponData.DamageScaling.RANGED_DMG
	weapon.base_damage.fill(5)
	weapon.range_value.fill(reach)
	weapon.crit_chance.fill(chance)
	weapon.bounce = 2 if id == "rubber_ball" else 0
	shots = 0
	manager.add_weapon(weapon)
	manager._update_target()
	manager._tick_weapons(0)
	manager._tick_weapons(0)
	_check(shots == 1, "one trigger per cooldown")
	return get_nodes_in_group("player_attacks")


func _reset() -> void:
	manager.remove_weapon(0)
	call_group("enemies", "retire")
	call_group("player_attacks", "queue_free")
	await physics_frame
	await process_frame


func _test_shotgun() -> void:
	var target = _target(Vector2(32, 24))
	attrs.combat_rng.seed = 44
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	var expected := 100
	for i in 3:
		expected -= 10 if rng.randf() < 0.5 else 5
	_check(expected in [75, 80], "test includes both crit and normal pellets")
	var pellets := _fire("shotgun", 160, 0.5)
	_check(pellets.size() == 3, "shotgun emits three pellets")
	var aim: Vector2 = (target.position - Vector2.UP * manager.WEAPON_ORBIT_RADIUS).normalized()
	for i in pellets.size():
		var angle: float = [0.0, -14.0, 14.0][i]
		_check(pellets[i].direction.is_equal_approx(aim.rotated(deg_to_rad(angle))), "fixed spread")
		var tip: Vector2 = pellets[i].position + pellets[i].max_range * pellets[i].direction
		_check(is_equal_approx(tip.length(), 160) and pellets[i].damage == 5, "per-pellet stats")
		_check(pellets[i].position == pellets[0].position, "one barrel per trigger")
	for i in 8: await physics_frame
	_check(target.current_hp == expected and attrs.combat_rng.state == rng.state, "three independent close hits")
	await _reset()
	var distant = _target(Vector2(120, 0))
	_fire("shotgun")
	for i in 24: await physics_frame
	_check(distant.current_hp == 95, "only central pellet hits at long range")
	await _reset()


func _test_ball() -> void:
	var first = _target(Vector2(50, 0))
	var second = _target(Vector2(50, 48))
	var third = _target(Vector2(95, 48))
	var extra = _target(Vector2(145, 48))
	var ball = _fire("rubber_ball")[0]
	for i in 7: await physics_frame
	_check(first.current_hp == 95 and is_instance_valid(ball) and ball.direction.y > 0.8, "one hit, then aim at nearest unhit enemy")
	_check(is_instance_valid(ball) and ball.bounce_remaining == 1, "body and hurtbox use the same hit record")
	for i in 18: await physics_frame
	_check(first.current_hp == 95 and second.current_hp == 95 and third.current_hp == 95, "two distinct bounces")
	_check(extra.current_hp == 100 and not has_group("player_attacks"), "stop after third enemy")
	_check(is_instance_valid(ball) and not ball.is_inside_tree() and manager._reserve.count(ball) == 1,
			"last bounce returns one inactive ball to the reserve")
	await _reset()


func _test_custom_scene() -> void:
	# 场景不同但脚本相同，也不能取用或写入默认弹丸池。
	var scene := PackedScene.new()
	var template = manager.DEFAULT_SHOT.instantiate()
	_check(scene.pack(template) == OK, "pack custom projectile")
	template.free()
	var stock: Array = manager._reserve.duplicate()
	var first = _target(Vector2(50, 0))
	var shot = _fire("rubber_ball", 200, 0, scene)[0]
	_check(not stock.is_empty() and not stock.has(shot) and not shot.recycle.is_valid(), "custom pool isolation")
	for i in 16: await physics_frame
	_check(first.current_hp == 95 and not is_instance_valid(shot) and stock == manager._reserve,
			"custom scene handles its own retirement")
	await _reset()


func _test_range() -> void:
	var first = _target(Vector2(70, 0))
	var far = _target(Vector2(70, 85))
	_fire("rubber_ball", 100)
	for i in 18: await physics_frame
	_check(first.current_hp == 95 and far.current_hp == 100, "bounces share one travel budget")
	_check(not has_group("player_attacks"), "ball expires at maximum range")
	await _reset()
	var same = _target(Vector2.ZERO)
	_target(Vector2.ZERO)
	var ball = _fire("rubber_ball")[0]
	_check(ball._redirect_to_next_enemy(same) and ball.direction.is_normalized(), "no stall on overlap")
	await _reset()


func _test_pistol() -> void:
	var first = _target(Vector2(50, 0))
	var next = _target(Vector2(90, 0))
	_check(_fire("pistol").size() == 1, "ordinary shot count")
	for i in 14: await physics_frame
	_check(first.current_hp == 95 and next.current_hp == 100, "ordinary shot stops at first hit")
	await _reset()


func _test_barrel() -> void:
	var tank = _target(Vector2(80, 0))
	var neighbor = _target(Vector2(95, 0))
	var data := EnemyData.new()
	data.enemy_type = EnemyData.EnemyType.TANK
	tank.enemy_data = data
	neighbor.enemy_data = data
	var shot = _fire("pistol")[0]
	shot.weapon.attack_pattern = WeaponData.AttackPattern.AREA
	shot._try_hit(tank)
	_check(tank.current_hp == 92.5 and neighbor.current_hp == 97.5, "barrel bonus only on direct hit")
	await _reset()
	tank = _target(Vector2(80, 0))
	tank.enemy_data = data
	shot = _fire("pistol")[0]
	shot.weapon.damage_scaling = WeaponData.DamageScaling.ENGINEERING
	shot._try_hit(tank)
	_check(tank.current_hp == 95, "engineering projectile has no barrel bonus")
	await _reset()


func _test_signature_shots() -> void:
	var db := ItemDatabase.new()
	current_scene.add_child(db)
	var disc := db.get_weapon_by_id("fetch_disc")
	var first = _target(Vector2(50, 0))
	var second = _target(Vector2(100, 0))
	var third = _target(Vector2(100, 56))
	var extra = _target(Vector2(100, 96))
	manager.add_weapon(disc)
	manager._update_target()
	manager._tick_weapons(0)
	for i in 8: await physics_frame
	_check(first.current_hp == 90 and second.current_hp == 100, "disc pierces first target")
	for i in 26: await physics_frame
	_check(first.current_hp == 90 and second.current_hp == 90 and third.current_hp == 90
			and extra.current_hp == 100, "disc turns after second target, no repeat hits")
	await _reset()
	first = _target(Vector2(55, 0))
	second = _target(Vector2(55, 42))
	third = _target(Vector2(55, -43))
	manager.add_weapon(db.get_weapon_by_id("snowball"))
	manager._update_target()
	manager._tick_weapons(0)
	for i in 18: await physics_frame
	_check(first.current_hp == 90 and second.current_hp == 95 and third.current_hp == 100,
			"snowball deals full damage once and half damage within 42px")
	await _reset()


func _test_offset() -> void:
	manager.position = Vector2(300, 150)
	var origin = _target(Vector2.ZERO)
	var target = _target(manager.position + Vector2(90, 0))
	await physics_frame
	_fire("shotgun")
	for i in 18: await physics_frame
	_check(origin.current_hp == 100 and target.current_hp == 95, "fire from player position")
	await _reset()
