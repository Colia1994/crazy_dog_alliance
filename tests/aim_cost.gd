extends SceneTree

# Run with --headless --script res://tests/aim_cost.gd. Timings cover only
# nearest-target queries, not the full physics tick or rendering.
class Dummy extends Node2D:
	var current_hp := 10


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var manager = load("res://scripts/core/weapon_manager.gd").new()
	var ball = load("res://scenes/weapons/projectile.tscn").instantiate()
	root.add_child(manager)
	root.add_child(ball)
	var enemies: Array[Dummy] = []
	for i in 63:
		var enemy := Dummy.new()
		root.add_child(enemy)
		enemy.add_to_group("enemies")
		enemy.position = Vector2(20 + (i * 191) % 440, 120 - (i * 17) % 240)
		enemies.append(enemy)
	enemies[0].position = Vector2(1, 0)
	enemies[1].position = Vector2(0, 1)
	enemies[2].position = Vector2(-1, 0)
	enemies[3].position = Vector2(0, -1)
	manager._update_target()
	assert(manager.target_enemy == enemies[0])
	enemies[0].current_hp = 0
	enemies[1].queue_free()
	manager._update_target()
	assert(manager.target_enemy == enemies[2])
	manager.auto_aim_max_distance = 0.5
	manager._update_target()
	assert(manager.target_enemy == null)
	manager.auto_aim_max_distance = 1
	manager._update_target()
	assert(manager.target_enemy == enemies[2])
	ball._hit_targets[enemies[2].get_instance_id()] = true
	assert(ball._redirect_to_next_enemy(enemies[0]))
	assert(ball.direction == Vector2.UP)
	manager.auto_aim_max_distance = 0
	for i in 4:
		enemies[i].position += Vector2(300, 100)
	for trial in 4:
		var start := Time.get_ticks_usec()
		for i in 5000:
			manager._update_target()
		var aim := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for i in 5000:
			ball._redirect_to_next_enemy(enemies[0])
		var bounce := Time.get_ticks_usec() - start
		print("μs/query, 63 enemies: aim %.2f bounce %.2f" % [aim / 5000.0, bounce / 5000.0])
	quit()
