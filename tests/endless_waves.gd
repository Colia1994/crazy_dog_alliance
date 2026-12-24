extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/endless_waves.gd
var waves
var spawner
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	waves = load("res://scripts/core/wave_manager.gd").new()
	spawner = load("res://scripts/core/enemy_spawner.gd").new()
	spawner.enemy_scene = load("res://scenes/enemies/enemy_base.tscn")
	root.add_child(spawner)
	root.add_child(waves)
	waves.set_spawner(spawner)
	spawner.set_run_seed(218)
	_check_trees()
	var previous_boss := 0.0
	var previous_mouse := 0.0
	for wave in range(20, 36) + [1000000004, 1000000005, 9223372036854775807]:
		waves.start_wave(wave)
		var data: WaveData = waves.get_current_wave_data()
		_check(data.wave_number == wave and data.is_boss_wave == (wave % 5 == 0), "schedule %d" % wave)
		_check(data.total_enemies <= 242 and data.max_enemies_alive <= 63, "bounded spawns %d" % wave)
		for sample in 61:
			var rate := data.spawn_rate_at(sample / 60.0)
			_check(rate > 0 and rate < 9, "bounded rate %d" % wave)
		if data.is_boss_wave:
			var boss = get_first_node_in_group("enemies")
			_check(boss.enemy_data.id == "boss" and data.duration == 90, "timed boss")
			_check(boss.max_hp > previous_boss and boss.speed < 119 and boss.damage <= 13, "boss bounds")
			previous_boss = boss.max_hp
			if wave == 20:
				_check(boss.max_hp == 117390 and boss.damage == 6, "campaign boss unchanged")
			if wave in [25, 30, 35]:
				var factor: float = {25: 1.4, 30: 2.1, 35: 3.1}[wave]
				_check(boss.max_hp == roundf(117390 * factor), "rematch health %d" % wave)
			if wave == 25:
				_check(boss.damage == 7, "first rematch")
				boss.take_damage(boss.max_hp)
				for i in 3:
					await process_frame
				_check(waves.boss_defeated and not waves.is_wave_active(), "kill ends rematch")
			else:
				waves._process(90)
				_check(not waves.boss_defeated, "timeout is not a boss win")
		else:
			_check(data.duration == 40 + wave % 5 * 5, "breather after each boss")
			var hp := _check_formation(wave)
			_check(hp > previous_mouse, "health keeps rising")
			previous_mouse = hp
			spawner._process(1000)
			_check(spawner.get_alive_count() == data.max_enemies_alive, "respect live enemy cap")
			waves._process(data.duration)
		_check(spawner.get_alive_count() == 0 and not has_group("enemies"), "clean handoff")
		await process_frame
	print("Endless wave checks failed: ", failures)
	quit(int(failures != 0))


func _check_formation(wave: int) -> float:
	var hp := 0.0
	var elites := []
	var intercept := false
	var dive := false
	var lead := false
	for i in 16:
		spawner._spawn_one()
		var e = get_nodes_in_group("enemies").back()
		_check(is_finite(e.max_hp) and e.speed < 338 and e.damage < 20, "bounded enemy stats")
		match e.enemy_data.id:
			"basic":
				hp = e.max_hp
				intercept = intercept or e.cut_off
			"fast":
				dive = dive or e._can_cast
			"ranged":
				lead = lead or e.lead_strike
			"elite_ram", "elite_oracle":
				elites.append(e.enemy_data.id)
				_check(e._has_echo == (e.enemy_data.id == "elite_oracle"), "late oracle echo")
	_check(intercept and lead and dive, "endless mobs retain their tactics")
	_check(elites == {3:["elite_ram"], 4:["elite_oracle"]}.get(wave % 5, []), "elite order %d" % wave)
	return hp


func _check_trees() -> void:
	var tree = load("res://scripts/core/snack_tree.gd")
	for run_id in [218, 9721, 12345]:
		var bag := []
		for wave in range(20, 51):
			var roll: Dictionary = tree.plan(run_id, wave, waves.get_wave_config(wave).duration)
			if wave % 5 == 0:
				_check(roll.is_empty(), "no trees while fighting a boss")
				continue
			bag.append(roll.get("kind", -1))
			if bag.size() == 6:
				bag.sort()
				_check(bag == [-1, 0, 0, 1, 1, 2], "one golden tree per six non-boss waves")
				bag.clear()
