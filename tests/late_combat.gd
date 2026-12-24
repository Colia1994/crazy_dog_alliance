# godot --headless --fixed-fps 60 --script res://tests/late_combat.gd
extends SceneTree

var failures := 0


class Target extends CharacterBody2D:
	var hits := 0

	func take_damage(_amount: float) -> void:
		hits += 1


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 6:
			push_error(message)


func _run() -> void:
	# 冷启动时先走正式场景装载顺序，不手工预加载掉落模板。
	var gm := root.get_node("GameManager")
	gm.start_new_game(null, 0, 12345, "shotgun")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	game.spawner.stop_spawning()
	game.spawner._spawn_one()
	game.spawner._spawn_one() # 留一个活目标，防止收波动画提前回收地上的掉落。
	var enemy = get_first_node_in_group("enemies")
	enemy.position = Vector2(350, 200)
	enemy.die()
	await process_frame
	await process_frame
	_check(get_node_count_in_group("drops") == 2, "first kill should drop material and XP")
	game.queue_free()
	await process_frame
	paused = false
	for kind in [EnemyData.EnemyType.BASIC, EnemyData.EnemyType.FAST, EnemyData.EnemyType.TANK]:
		await _trace(kind)
	print("Late combat checks failed: ", failures)
	quit(int(failures > 0))


func _trace(kind: int) -> void:
	var player := Target.new()
	player.collision_mask = 0
	var col := CollisionShape2D.new()
	col.shape = CircleShape2D.new()
	col.shape.radius = 12
	player.add_child(col)
	player.position = Vector2(180, 0)
	root.add_child(player)

	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	root.add_child(enemy)
	enemy.target = player
	var data := EnemyData.new()
	data.enemy_type = kind
	enemy.setup(data, 0, 19)
	enemy.speed = 0
	enemy.set_physics_process(false)
	var sensor: Area2D = enemy.get_node("HitboxArea")
	var active: CollisionShape2D = sensor.get_child(0)
	var hurt: CollisionShape2D = enemy.get_node("HurtboxArea/CollisionShape2D")
	_check(enemy.collision_mask & enemy.collision_layer != 0, "ordinary enemies still block each other")
	_check(enemy.collision_mask & hurt.get_parent().collision_layer == 0, "body ignores other hurtboxes")
	_check(sensor.collision_layer == 0 and not sensor.monitorable, "no duplicate weapon region")

	# 对照原本常开的贴身判定。靠近、持续接触、脱离和再次靠近均逐帧对比，
	# 包括高速跨过唤醒距离和 0.8 秒伤害冷却。
	var reference := Area2D.new()
	reference.collision_mask = 1
	reference.collision_layer = 0
	var shape := CollisionShape2D.new()
	shape.shape = active.shape
	reference.add_child(shape)
	enemy.add_child(reference)
	var expected := 0
	var cooldown := 0.0
	var rested := false
	for frame in 210:
		player.position.x = clampf(180 - 11 * frame, 0, 180)
		if frame >= 100:
			player.position.x = clampf(180 - 11 * absf(frame - 120), 0, 180)
		await physics_frame
		if cooldown > 0:
			cooldown -= 1.0 / 60
		if reference.overlaps_body(player) and cooldown <= 0:
			expected += 1
			cooldown = 0.8
		enemy._physics_process(1.0 / 60)
		rested = rested or active.disabled
		_check(player.hits == expected, "contact changed at frame %s for %s" % [frame, kind])
		_check(not hurt.disabled, "weapons must always hit a distant enemy")
	_check(rested and expected >= 4, "must exercise both idle and repeated contact")
	enemy.queue_free()
	player.queue_free()
	await process_frame
