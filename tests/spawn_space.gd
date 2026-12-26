# godot --headless --fixed-fps 60 --script res://tests/spawn_space.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		if failures < 4:
			push_error(what)


func _run() -> void:
	var spawner = load("res://scripts/core/enemy_spawner.gd").new()
	root.add_child(spawner)
	spawner.enemy_scene = load("res://scenes/enemies/enemy_base.tscn")
	var wave = load("res://scripts/core/wave_manager.gd").new()
	root.add_child(wave)
	var container := Node2D.new()
	root.add_child(container)
	spawner.enemies_container_path = spawner.get_path_to(container)
	var neighbor := CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	neighbor.add_child(shape)
	neighbor.collision_layer = 8
	neighbor.collision_mask = 8
	root.add_child(neighbor)
	# 使用有偏移的敌人容器，既检查入场顺序也检查世界坐标转换。
	container.position = Vector2(41, -83)
	var entries: Array[Vector2] = []
	container.child_entered_tree.connect(func(node):
		if node is CharacterBody2D:
			entries.append(node.global_position))
	spawner.set_run_seed(53916)
	var checks := 0
	var physics_misses := 0
	var logical_misses := 0
	for w in [1, 9, 19, 20]:
		neighbor.position = container.position + Vector2(0, 7)
		await process_frame
		spawner.start_wave(wave.get_wave_config(w), GameEnums.DangerLevel.D0, w)
		spawner.stop_spawning()
		if w < 20:
			for i in 18:
				spawner._spawn_one()
		for enemy: CharacterBody2D in spawner._living:
			var center := enemy.global_position
			var initial: Vector2 = entries.pop_front()
			var body: Transform2D = PhysicsServer2D.body_get_state(enemy.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
			var hit := PhysicsServer2D.area_get_transform(enemy.get_node("HitboxArea").get_rid())
			var hurt := PhysicsServer2D.area_get_transform(enemy.get_node("HurtboxArea").get_rid())
			_check(not spawner.field.has_point(center), "spawn point outside the field")
			logical_misses += int(initial.distance_to(center) > 0.01)
			physics_misses += int(body.origin.distance_to(center) > 0.01 \
					or hit.origin.distance_to(center) > 0.01 or hurt.origin.distance_to(center) > 0.01)
			checks += 1
		_check(entries.is_empty(), "one entry for every enemy")
		# 这一拍服务器曾在原点多放一个实体，旧怪走 1 像素会被推出十多像素。
		await physics_frame
		var start := neighbor.position
		neighbor.move_and_collide(Vector2.DOWN)
		_check((neighbor.position - start).is_equal_approx(Vector2.DOWN), "distant spawns must not push the central crowd")
		spawner.clear_wave()
		await process_frame
	print("Spawn points checked=", checks, " scene mismatch=", logical_misses," physics mismatch=", physics_misses)
	_check(checks == 55 and logical_misses == 0 and physics_misses == 0, "spawn directly at the assigned point")
	print("Spawn placement failures: ", failures)
	quit(int(failures > 0))
