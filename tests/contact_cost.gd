# godot --headless --fixed-fps 60 --script res://tests/contact_cost.gd
# 每次让六把霰弹枪向重叠目标齐射，只计每组弹丸各物理步的运动、判定、伤害和回收。
extends SceneTree

const STEP := 1.0 / 60.0
const ROUNDS := 125
const PACK := [Vector2(25, 0), Vector2(26, 9), Vector2(26, -9), Vector2(32, 3),
		Vector2(30, -6), Vector2(30, 10), Vector2(35, -2), Vector2(36, 5)]
var attrs := AttributeSystem.new()
var db := ItemDatabase.new()
var manager
var hits := 0
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(valid: bool, message: String) -> void:
	if not valid:
		fails += 1
		if fails < 5:
			push_error(message)


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(attrs)
	arena.add_child(db)
	manager = load("res://scripts/core/weapon_manager.gd").new()
	arena.add_child(manager)
	manager.set_physics_process(false)
	manager.attribute_system = attrs
	for i in 6:
		manager.add_weapon(db.get_weapon_by_id("shotgun"), 2)
	var enemies: Array[Node2D] = []
	for pos in PACK:
		var mob = load("res://scenes/enemies/enemy_base.tscn").instantiate()
		arena.add_child(mob)
		mob.set_physics_process(false)
		mob.current_hp = 1000000.0
		mob.position = pos
		mob.damaged.connect(func(_damage): hits += 1)
		enemies.append(mob)
		if enemies.size() in [1, 4, 8]:
			await _measure(enemies)
	for enemy in enemies:
		enemy.retire()
	await process_frame
	await _separate_colliders()
	print("Contact failures: ", fails)
	quit(int(fails > 0))


func _measure(enemies: Array[Node2D]) -> void:
	var peak := PackedInt64Array()
	var totals := PackedInt64Array()
	manager.target_enemy = enemies.front()
	var before := hits
	for round_index in ROUNDS:
		for i in 6:
			manager._fire_weapon(i)
		var shots := get_nodes_in_group("player_attacks")
		_check(shots.size() == 18, "expected 18 fresh pellets")
		for shot in shots:
			shot.set_physics_process(false)
		var maximum := 0
		var total := 0
		for frame in 10:
			await physics_frame
			var start := Time.get_ticks_usec()
			for shot in shots:
				shot._physics_process(STEP)
			var elapsed := Time.get_ticks_usec() - start
			maximum = maxi(maximum, elapsed)
			total += elapsed
			shots = get_nodes_in_group("player_attacks")
			if shots.is_empty():
				break
		_check(shots.is_empty() and hits - before == 18 * (round_index + 1), "lost pellets or duplicate hit")
		if round_index >= 5:
			peak.append(maximum)
			totals.append(total)
	peak.sort()
	totals.sort()
	var p95 := ceili(peak.size() * 0.95) - 1
	var half := peak.size() >> 1
	print("CONTACT n=%d hits=%d peak_us=%d peak_p95=%d total_us=%d total_p95=%d" % [
		enemies.size(), hits - before, peak[half], peak[p95], totals[half], totals[p95]])


# 同帧只有一个受击区和一个实体，也可能来自不同敌人。先撞到的实体仍要挡住子弹。
func _separate_colliders() -> void:
	var area_only = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	var body_only = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	for mob in [area_only, body_only]:
		current_scene.add_child(mob)
		mob.set_physics_process(false)
		mob.current_hp = 100.0
	area_only.position = Vector2(74, 0)
	area_only.collision_layer = 0
	body_only.position = Vector2(44, 0)
	body_only.get_node("HurtboxArea").monitorable = false
	var data := db.get_weapon_by_id("pistol")
	var damage := DamageCalculator.calculate_damage(data, 0, attrs)
	for index in 2:
		var shot = load("res://scenes/weapons/projectile.tscn").instantiate()
		current_scene.add_child(shot)
		shot.setup(Vector2.RIGHT, data, 0, attrs)
		shot.speed = 6200.0
		for frame in 5:
			await physics_frame
		_check(not is_instance_valid(shot), "a direct hit consumes the shot")
		if index == 0:
			_check(body_only.current_hp == 100.0 - damage and area_only.current_hp == 100.0,
					"single reported area must not hide a closer body")
			body_only.retire()
		else:
			_check(area_only.current_hp == 100.0 - damage, "single area hit without body")
