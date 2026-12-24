extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/elites.gd
# 测试目标没有受击保护，可发现重复判伤。
class Target extends CharacterBody2D:
	var hits: Array[float] = []

	func take_damage(amount: float) -> void:
		hits.append(amount)


var player := Target.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 12
	player.add_child(shape)
	player.collision_mask = 0
	root.add_child(player)
	await _test_sidestep()
	await _test_intercept()
	await _test_oracle_range()
	await _test_queue()
	await _test_marks()
	await _test_corner()
	await _test_interrupt()
	await _test_late_stats()
	await _test_echo()
	await _test_echo_corner()
	await _test_echo_cancel()
	print("elite tests completed with %d failures" % failures)
	quit(1 if failures > 0 else 0)


func _spawn(id: String, position: Vector2, wave: int = 15):
	var data := EnemyData.new()
	data.id = id
	data.enemy_type = EnemyData.EnemyType.RANGED if id == "ranged" else EnemyData.EnemyType.ELITE
	data.base_speed = 88 if id == "elite_ram" else 78
	if id != "ranged":
		data.base_hp = 510 if id == "elite_ram" else 420
	data.material_drop_min = 0
	data.material_drop_max = 0
	data.xp_value = 0
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	if id != "ranged":
		enemy.set_script(load("res://scripts/core/elite_enemy.gd"))
	root.add_child(enemy)
	enemy.target = player
	enemy.position = position
	enemy.setup(data, GameEnums.DangerLevel.D0, wave)
	if id != "ranged":
		var expected = root.get_node("SpriteGenerator").get_sprite("enemy_" + id)
		_check(expected != null and enemy.get_node("Sprite2D").texture == expected, "unique elite sprite " + id)
		_check(enemy.state == enemy.State.PURSUE, "starts in pursuit")
	return enemy


func _wait_state(enemy, state: int) -> void:
	for i in 180:
		await physics_frame
		if enemy.state == state:
			_check(enemy.encounter_hint().length() in range(1, 11), "short encounter hint")
			return
	_check(false, "%s failed to reach state %d" % [enemy.enemy_data.id, state])


func _test_sidestep() -> void:
	var ram = _spawn("elite_ram", Vector2(645, 0))
	player.velocity = Vector2(0, 160)
	for i in 20:
		await physics_frame
	_check(not has_group("ranged_warning"), "no attack from outside arena")
	await _wait_state(ram, ram.State.WINDUP)
	var aim: Vector2 = ram._dash_end
	_check(ram.is_in_group("ranged_warning") and aim.y > 150, "rush predicts movement")
	player.position = Vector2(0, -180)
	player.velocity = Vector2.ZERO
	ram.apply_frost()
	ram.take_damage(1, Vector2.RIGHT, 300)
	await _wait_state(ram, ram.State.RUSH)
	_check(ram._dash_end == aim and player.hits.is_empty(), "rush locked before target turns")
	await _wait_state(ram, ram.State.RECOVER)
	_check(ram.position == aim and player.hits.is_empty(), "frost and knockback cannot steer a locked rush")
	_check(not has_group("ranged_warning"), "release warning after rush")
	ram.retire()
	await process_frame


func _test_intercept() -> void:
	player.position = Vector2.ZERO
	player.velocity = Vector2(200, 0)
	var ram = _spawn("elite_ram", Vector2(-240, 0))
	await _wait_state(ram, ram.State.WINDUP)
	for i in 120:
		if ram.state == ram.State.RECOVER:
			break
		player.position += player.velocity / 60.0
		await physics_frame
	_check(ram.state == ram.State.RECOVER and player.hits == [ram.damage + 2], "one hit on straight runner")
	player.position = ram.position
	player.velocity = Vector2.ZERO
	for i in 60:
		await physics_frame
	_check(player.hits.size() == 1, "no contact damage during recovery")
	await _wait_state(ram, ram.State.PURSUE)
	await _wait_state(ram, ram.State.WINDUP)
	_check(player.hits == [ram.damage + 2, ram.damage, ram.damage, ram.damage], "resume normal contact before next attack")
	_check(ram._dash_end.distance_to(ram.position) > 48, "point blank rush has a readable lane")
	ram.retire()
	await process_frame


func _test_oracle_range() -> void:
	player.position = Vector2.ZERO
	var oracle = _spawn("elite_oracle", Vector2(570, 0))
	for i in 80:
		if i % 10 == 0:
			oracle.take_damage(1, Vector2.RIGHT, 350)
		await physics_frame
	_check(oracle.position.x > 340 and oracle.position.x < 500, "approach despite repeated knockback")
	_check(oracle.state == oracle.State.PURSUE and not has_group("ranged_warning"), "no distant seals")
	await _wait_state(oracle, oracle.State.WINDUP)
	_check(oracle.position.distance_to(player.position) <= 340, "oracle closes distance before casting")
	oracle.retire()
	await process_frame


func _test_queue() -> void:
	player.position = Vector2.ZERO
	var caster = _spawn("ranged", Vector2(210, 0))
	var guard = _spawn("elite_ram", Vector2(-280, 0))
	for i in 40:
		await physics_frame
	_check(caster._cast_time > 0 and guard.state == guard.State.PURSUE, "never overlap the first fire circle")
	var next = _spawn("ranged", Vector2(0, -220))
	await _wait_state(guard, guard.State.WINDUP)
	_check(caster._cast_time == 0 and next._cast_time == 0, "elite has priority over a second caster")
	guard.retire()
	caster.retire()
	next.retire()
	_check(not has_group("ranged_warning"), "retirement immediately frees the queue")
	await process_frame


func _test_marks() -> void:
	player.hits.clear()
	player.position = Vector2.ZERO
	player.velocity = Vector2(200, 0)
	var oracle = _spawn("elite_oracle", Vector2(240, 0), 12)
	await _wait_state(oracle, oracle.State.WINDUP)
	var marks: Array = oracle.marks.duplicate()
	_check(marks.size() == 3 and marks.back().distance_to(Vector2(210, 0)) < 8.0, "three seals lead the runner")
	var caster = _spawn("ranged", Vector2(0, -190))
	player.position = (marks[0] + marks[1]) * 0.5
	player.velocity = Vector2.ZERO
	for i in 50:
		await physics_frame
	_check(oracle.marks == marks and player.hits.is_empty(), "warning locked with no early damage")
	_check(caster._cast_time == 0, "elite blocks a new ranged warning")
	await _wait_state(oracle, oracle.State.RECOVER)
	_check(player.hits == [oracle.damage + 2], "overlapping seals deal damage only once")
	await physics_frame
	_check(caster._cast_time > 0, "new ranged warning allowed during recovery")
	caster.retire()
	oracle.retire()
	await process_frame


func _test_corner() -> void:
	player.hits.clear()
	player.position = Vector2(585, 305)
	var oracle = _spawn("elite_oracle", Vector2(420, 100))
	await _wait_state(oracle, oracle.State.WINDUP)
	var limit: Vector2 = oracle.RANGED_LIMIT
	for mark in oracle.marks:
		_check(mark == mark.clamp(-limit, limit), "seals stay in arena")
	_check(oracle.marks.front().distance_to(oracle.marks.back()) > 180, "seals do not collapse at edge")
	player.position.y -= 120
	await _wait_state(oracle, oracle.State.RECOVER)
	_check(player.hits.is_empty(), "side exit works at edge")
	oracle.retire()
	await process_frame


func _test_interrupt() -> void:
	player.position = Vector2.ZERO
	for id in ["elite_oracle", "elite_ram"]:
		var enemy = _spawn(id, Vector2(-200, 0))
		await _wait_state(enemy, enemy.State.WINDUP)
		var remaining: float = enemy._remaining
		paused = true
		for i in 5:
			await process_frame
		paused = false
		_check(enemy._remaining == remaining, "pause freezes warning")
		if id == "elite_ram":
			enemy.retire()
		else:
			enemy.take_damage(enemy.max_hp)
		for i in 75:
			await physics_frame
		_check(not has_group("ranged_warning") and player.hits.is_empty(), "retire or kill cancels attack")


func _test_late_stats() -> void:
	var expected := {10: 2792, 12: 3632, 14: 6864, 16: 8421, 18: 14391, 19: 13838}
	var contact := {10: 3, 12: 3, 14: 4, 16: 4, 18: 5, 19: 5}
	for wave in expected:
		var id := "elite_ram" if wave in [10, 14, 18] else "elite_oracle"
		var enemy = _spawn(id, Vector2(-180, 0), wave)
		_check(enemy.max_hp == expected[wave] and enemy.current_hp == enemy.max_hp, "full HP wave %d" % wave)
		_check(enemy.damage == contact[wave], "contact damage wave %d" % wave)
		_check(enemy._has_echo == (wave in [16, 19]), "late oracle only %d" % wave)
		enemy.retire()
	await process_frame


func _test_echo() -> void:
	player.hits.clear()
	player.position = Vector2.ZERO
	player.velocity = Vector2.ZERO
	var oracle = _spawn("elite_oracle", Vector2(210, 0), 16)
	await _wait_state(oracle, oracle.State.WINDUP)
	player.position = Vector2(0, 100)
	await _wait_state(oracle, oracle.State.ECHO)
	var locked: Vector2 = player.position
	_check(oracle.echo_center == locked and player.hits.is_empty(), "echo locks after avoiding first seals")
	_check(oracle.encounter_hint() == "追印 · 离开圆圈" and oracle._remaining == 0.95, "new full echo warning")
	_check(oracle.is_in_group("ranged_warning") and oracle.ECHO_RADIUS == 64, "keep exclusive 64px warning")
	var caster = _spawn("ranged", Vector2(-130, 0))
	player.position.x += 64
	for i in 54:
		await physics_frame
	_check(oracle.echo_center == locked and player.hits.is_empty(), "locked circle without early damage")
	_check(caster._cast_time == 0, "no overlapping caster")
	await _wait_state(oracle, oracle.State.RECOVER)
	for i in 12:
		await physics_frame
	_check(player.hits == [oracle.damage + 3], "boundary hit once during echo")
	_check(caster._cast_time > 0, "caster resumes after echo")
	caster.retire()
	oracle.retire()
	await process_frame


func _test_echo_corner() -> void:
	player.hits.clear()
	player.position = Vector2(585, 305)
	var oracle = _spawn("elite_oracle", Vector2(420, 100), 19)
	await _wait_state(oracle, oracle.State.ECHO)
	_check(player.hits == [oracle.damage + 2], "first seals still strike before echo")
	_check(oracle.echo_center == player.position, "keep echo at visible player center near corner")
	player.position.y -= 65
	await _wait_state(oracle, oracle.State.RECOVER)
	_check(player.hits.size() == 1, "65px inward step dodges follow-up at wall")
	oracle.retire()
	await process_frame


func _test_echo_cancel() -> void:
	for retire in [true, false]:
		player.hits.clear()
		player.position = Vector2.ZERO
		var oracle = _spawn("elite_oracle", Vector2(0, -240), 19)
		await _wait_state(oracle, oracle.State.WINDUP)
		player.position = oracle.position
		await _wait_state(oracle, oracle.State.ECHO)
		_check(player.hits.is_empty(), "target avoids first seals and overlaps oracle")
		paused = true
		var left: float = oracle._remaining
		for i in 5:
			await process_frame
		paused = false
		_check(oracle._remaining == left, "pause freezes echo")
		for i in 48:
			await physics_frame
		_check(player.hits.is_empty(), "no contact damage during echo")
		if retire:
			oracle.retire()
		else:
			oracle.take_damage(oracle.max_hp)
		_check(not has_group("ranged_warning"), "echo cancellation releases warning immediately")
		for i in 20:
			await physics_frame
		_check(player.hits.is_empty(), "retired or dead oracle cannot land its echo")
