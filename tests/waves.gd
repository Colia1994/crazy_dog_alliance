extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/waves.gd

var spawner
var waves
var player
var failures := 0
var completion_drops := -1


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	player = load("res://scenes/characters/player.tscn").instantiate()
	root.add_child(player)
	spawner = load("res://scripts/core/enemy_spawner.gd").new()
	spawner.enemy_scene = load("res://scenes/enemies/enemy_base.tscn")
	root.add_child(spawner)
	spawner.set_target_player(player)
	waves = load("res://scripts/core/wave_manager.gd").new()
	root.add_child(waves)
	waves.set_spawner(spawner)
	waves.wave_completed.connect(func(_wave): completion_drops = get_nodes_in_group("drops").size())
	await _test_clock_edges()
	await _test_distribution()
	await _test_contact_and_timeout()
	await _test_last_kill()
	await _test_ranged()
	await _test_lead_strike()
	await _test_boss()
	print("wave tests completed with %d failures" % failures)
	quit(1 if failures > 0 else 0)


func _test_clock_edges() -> void:
	# 同波重开也会换掉配置对象。旧回调不能让新波提前出怪或结束。
	waves.start_wave(9)
	spawner._physics_process(5.0)
	waves._physics_process(90.0)
	waves.start_wave(9)
	var full: float = waves.get_time_remaining()
	await process_frame
	_check(waves.is_wave_active() and waves.get_time_remaining() > full - 0.1
			and spawner.get_spawned_count() == 0, "ignore delayed work from the previous wave instance")
	spawner._physics_process(5.0)
	waves._physics_process(90.0)
	var paused_at: float = waves.get_time_remaining()
	paused = true
	await process_frame
	_check(waves.get_time_remaining() == paused_at and spawner.get_spawned_count() == 0,
			"pause before deferred clock step")
	paused = false
	for number in [9, 19, 20]:
		waves.start_wave(number)
		var ticks := roundi(waves.get_time_remaining() * 60.0)
		for i in ticks - 1:
			waves._advance(1.0 / 60.0)
		_check(waves.is_wave_active(), "no early timeout for wave %d" % number)
		waves._advance(1.0 / 60.0)
		_check(not waves.is_wave_active(), "no extra tick from rounding on wave %d" % number)
	# 最后一拍既命中首领又到达超时边界。必须先算击杀，且只完成一次。
	waves.start_wave(20)
	var cleared: Array[int] = []
	var record := func(wave): cleared.append(wave)
	waves.wave_completed.connect(record)
	await physics_frame
	waves._time_remaining = 0.001
	var boss = spawner._living.keys()[0]
	boss.take_damage(boss.max_hp)
	await physics_frame
	_check(cleared == [20] and waves.boss_defeated and not waves.is_wave_active(),
			"last-step boss kill wins once before timeout")
	waves.wave_completed.disconnect(record)


func _samples(run_seed: int, number: int) -> Array:
	spawner.set_run_seed(run_seed)
	waves.start_wave(number)
	var result: Array = []
	for i in 12:
		spawner._spawn_one()
		var enemy = get_nodes_in_group("enemies").back()
		result.append([enemy.enemy_data.id, enemy.global_position, enemy._material_yield])
	return result


func _test_distribution() -> void:
	for number in range(1, 20):
		await process_frame
		var sample := _samples(941, number)
		for i in 20:
			randi()
		_check(_samples(941, number) == sample, "seeded spawns at wave %d" % number)
		_check(_samples(17, number) != sample, "different seeds produce different spawns")
		var ids: Array = sample.map(func(row): return row[0])
		_check(ids.has("fast") == (number >= 3), "fast introduction")
		_check(ids.has("ranged") == (number >= 4), "ranged introduction")
		if number >= 4:
			var formation: Array = waves.get_current_wave_data().enemy_types
			var ratio := float(formation.count("ranged")) / formation.size()
			_check(ratio >= 0.08 and ratio <= 0.14, "ranged share within each formation")
		_check(ids.has("tank") == (number >= 5), "tank introduction")
		_check(not ids.has("boss"), "no boss outside final wave")
		var sides := {}
		var streak := 0
		for i in sample.size():
			streak = 0 if ids[i] == "basic" else streak + 1
			_check(streak <= 2, "at most two consecutive special enemies")
			var pos: Vector2 = sample[i][1]
			var side := signf(pos.x) if absf(pos.x) > 600 else 2.0 * signf(pos.y)
			sides[side] = true
			if i % 4 == 3:
				_check(sides.size() == 4, "every edge visited once per four spawns")
				sides.clear()
	waves._advance(100.0)
	_check(spawner.get_alive_count() == 0 and get_nodes_in_group("enemies").is_empty(), "enemies cleaned up")
	_check(completion_drops == 0, "timeout must not reward unearned loot")


func _test_contact_and_timeout() -> void:
	waves.start_wave(1)
	spawner._spawn_one()
	var enemy = get_first_node_in_group("enemies")
	enemy.global_position = player.global_position
	var initial_hp: float = player.current_hp
	for i in 58:
		await physics_frame
	_check(is_equal_approx(player.current_hp, initial_hp - 2.0), "persistent overlap hits twice in 58 ticks")
	waves._advance(100.0)
	waves.start_wave(2)
	_check(get_nodes_in_group("enemies").is_empty() and spawner.get_alive_count() == 0, "no survivors in next wave")


func _test_last_kill() -> void:
	# 在真实物理回调中击杀最后一只怪，验证生成掉落先于结算。
	waves.start_wave(1)
	waves.get_current_wave_data().total_enemies = 1
	spawner._advance(2.0)
	var enemy = get_first_node_in_group("enemies")
	enemy.global_position = Vector2(200, 0)
	var trigger := Area2D.new()
	trigger.collision_mask = 2
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	trigger.add_child(shape)
	trigger.position = enemy.position
	trigger.body_entered.connect(func(body): body.take_damage(1000))
	root.add_child(trigger)
	for i in 6:
		await process_frame
	_check(not waves.is_wave_active() and completion_drops == 2, "both drops present before wave completion")
	trigger.queue_free()


func _ranged_at(pos: Vector2):
	spawner._spawn_one()
	var enemy = get_nodes_in_group("enemies").back()
	enemy.global_position = pos
	return enemy


func _test_ranged() -> void:
	waves.start_wave(4)
	waves.get_current_wave_data().enemy_types = ["ranged"] as Array[String]
	spawner.set_physics_process(false)
	player.position = Vector2(600, 320)
	var edge = _ranged_at(Vector2(635, 320))
	for i in 8:
		await physics_frame
	_check(not has_group("ranged_warning"), "wait for visible caster")
	for i in 50:
		await physics_frame
		if has_group("ranged_warning"):
			break
	_check(edge._cast_time > 0.0 and edge._strike_position == player.position, "lock edge position")
	player.position = Vector2.ZERO
	var initial_hp: float = player.current_hp
	for i in 65:
		await physics_frame
	_check(not edge._can_cast and player.current_hp == initial_hp, "walk out to dodge")
	edge.die()

	var caster = _ranged_at(Vector2(300, 0))
	var second = _ranged_at(Vector2(-300, 0))
	for i in 25:
		await physics_frame
	_check(get_nodes_in_group("ranged_warning").size() == 1, "only one simultaneous cast")
	caster.take_damage(caster.max_hp)
	second.die()
	for i in 65:
		await physics_frame
	_check(not has_group("ranged_warning") and player.current_hp == initial_hp, "kill to interrupt")

	var attacker = _ranged_at(Vector2(310, 0))
	for i in 50:
		await physics_frame
	_check(attacker._cast_time > 0 and player.current_hp == initial_hp, "no damage during warning")
	for i in 90:
		await physics_frame
	_check(not attacker._can_cast and is_equal_approx(player.current_hp, initial_hp - 2.345), "one fractional ranged hit")
	_check(attacker.position.x < 300, "chase resumes after strike")
	waves._advance(100.0)


func _test_lead_strike() -> void:
	waves.start_wave(9)
	spawner.set_physics_process(false)
	waves.get_current_wave_data().enemy_types = ["ranged"] as Array[String]
	for i in 2:
		var caster = _ranged_at(Vector2(420, 0))
		_check(not caster.lead_strike, "two normal casts before a prediction")
	var third = _ranged_at(Vector2(-400, 0))
	player.position = Vector2.ZERO
	player.velocity = Vector2(200, 0)
	third._tick_cast(0.0)
	_check(third.lead_strike and third._strike_position == Vector2(200, 0), "third cast aims ahead")
	player.velocity = Vector2(0, 200)
	third._tick_cast(0.5)
	_check(third._strike_position == Vector2(200, 0), "prediction does not home")
	var initial_hp: float = player.current_hp
	third._tick_cast(0.5)
	_check(player.current_hp == initial_hp, "stopping avoids predicted strike")
	waves._advance(100.0)
	await process_frame


func _test_boss() -> void:
	waves.start_wave(20)
	var boss = get_first_node_in_group("enemies")
	_check(boss.enemy_data.id == "boss", "first spawn is boss")
	for i in 10:
		spawner._spawn_one()
	var enemies := get_nodes_in_group("enemies")
	_check(enemies.filter(func(e): return e.enemy_data.id == "boss").size() == 1, "exactly one boss")
	var phases := {}
	var locked := Vector2.ZERO
	for i in 360:
		await physics_frame
		phases[boss._phase] = true
		if boss._phase == boss.BossPhase.WINDUP:
			var limit: Vector2 = boss.BOSS_LIMIT
			_check(boss.global_position == boss.global_position.clamp(-limit, limit), "windup on screen")
			locked = boss._dash_end
			player.position = Vector2(500, 0)
		if boss._phase == boss.BossPhase.RECOVER:
			_check(boss.position == locked, "dash reaches telegraphed location")
			break
	_check(phases.size() == 4, "pursuit, windup, dash and recovery")
	boss.position = boss.BOSS_LIMIT
	player.position = Vector2(600, 320)
	boss._phase = boss.BossPhase.PURSUE
	boss._phase_time = 0
	boss._tick_boss(1.0 / 60)
	_check(boss._dash_end.distance_to(boss.position) > 32, "corner telegraph has a visible direction")
	_check(boss._dash_end == boss._dash_end.clamp(-boss.BOSS_LIMIT, boss.BOSS_LIMIT), "corner attack stays in bounds")
	boss.take_damage(boss.max_hp)
	for i in 3:
		await process_frame
	_check(waves.boss_defeated and not waves.is_wave_active(), "boss kill ends wave")
	_check(spawner.get_alive_count() == 0, "boss adds cleared")
	waves.start_wave(20)
	waves._advance(91.0)
	_check(not waves.is_wave_active() and not waves.boss_defeated, "boss timeout is defeat")
