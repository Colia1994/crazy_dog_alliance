# godot --headless --fixed-fps 60 --script res://tests/enemy_cost.gd
# 固定数量敌人和六个移动武器判定区。只度量怪群场景，排除伤害、掉落和玩家 UI。
extends SceneTree

class Target extends CharacterBody2D:
	var hits := 0

	func take_damage(_amount: int) -> void:
		hits += 1


var scene: PackedScene
var body_entries := 0
var area_entries := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	scene = load("res://scenes/enemies/enemy_base.tscn")
	var player := Target.new()
	player.collision_mask = 0
	_circle(player, 12)
	root.add_child(player)
	player.add_to_group("player")
	await _check_contact(player)
	player.hits = 0
	body_entries = 0
	area_entries = 0
	var data := EnemyData.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 410
	var enemies: Array[Node2D] = []
	for i in 63:
		var enemy := scene.instantiate()
		root.add_child(enemy)
		enemy.setup(data, GameEnums.DangerLevel.D0, 17, rng)
		enemy.position = Vector2(i % 9 - 4, floori(i / 9.0) - 3) * 41.0
		enemies.append(enemy)
	var probes: Array[Area2D] = []
	for i in 6:
		probes.append(_weapon(64))
	var times: Array[int] = []
	var poses: Array[float] = []
	for sample in 7:
		var pose_start := Time.get_ticks_usec()
		for j in 120:
			for enemy in enemies:
				enemy._process(1.0 / 60)
		poses.append((Time.get_ticks_usec() - pose_start) / 120.0)
	poses.sort()
	print("63 enemies idle animation median us/frame: %.1f" % poses[3])
	var start := Time.get_ticks_usec()
	for frame in 420:
		player.position = Vector2.from_angle(frame * 0.019) * 47.0
		for i in 6:
			probes[i].position = player.position + Vector2.from_angle(frame * 0.105 + i * TAU / 6) * 60.0
		await physics_frame
		var now := Time.get_ticks_usec()
		if frame >= 120:
			times.append(now - start)
		start = now
	times.sort()
	var positions := PackedVector2Array()
	for enemy in enemies:
		positions.append(enemy.position)
	print("63 enemies, 6 probes us/frame p50=%d p95=%d hits=%d bodies=%d areas=%d position hash=%d" % [
			times[150], times[285], player.hits, body_entries, area_entries, hash(positions)])
	_check(player.hits > 0 and body_entries > 0 and area_entries > 0, "all three collision paths active")
	quit(int(failures > 0))


func _circle(node: CollisionObject2D, radius: float) -> void:
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = radius
	node.add_child(shape)


func _weapon(radius: float) -> Area2D:
	var area := Area2D.new()
	area.collision_layer = 4
	area.collision_mask = 2
	_circle(area, radius)
	area.body_entered.connect(func(_body): body_entries += 1)
	area.area_entered.connect(func(_area): area_entries += 1)
	root.add_child(area)
	return area


func _check_contact(player: Target) -> void:
	var enemy := scene.instantiate()
	enemy.position = Vector2(23,0)
	enemy.speed = 0
	root.add_child(enemy)
	var shot := _weapon(4)
	shot.position = Vector2(8,0)
	for i in 4: await physics_frame
	_check(player.hits == 0 and body_entries == 0 and area_entries == 1,
			"12 px hurtbox reaches the 4 px shot first, 10 px contact radius excludes player")
	enemy.position.x = 21
	for i in 58: await physics_frame
	_check(player.hits == 2 and body_entries == 1, "sustained contact and body hits")
	var hurtbox: Area2D = enemy.get_node("HurtboxArea")
	_check(shot.overlaps_area(hurtbox) and not hurtbox.monitoring,
			"weapon sees the hurtbox without a second weapon list on each enemy")
	shot.free()
	enemy.free()
