extends SceneTree

var failures := 0
var game
var spawn
var player


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _spawn(id: String, pos: Vector2):
	spawn._formation.append(id)
	spawn._spawn_one()
	var mob = spawn._living.keys().back()
	mob.global_position = pos
	return mob


func _run() -> void:
	root.size = Vector2i(844, 390)
	var gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.go_to_character_select()
	await scene_changed
	current_scene.set_run_seed(12345)
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	game = current_scene
	spawn = game.spawner
	player = game.player
	player.set_physics_process(false)
	player.weapon_manager.set_physics_process(false)
	player.position = Vector2(930, 465)
	for i in 4:
		await process_frame
	_check_spawns()
	_check_crows()
	_check_casters()
	_check_boss()
	print("Rooftop pressure failures: ", failures)
	quit(int(failures != 0))


func _check_spawns() -> void:
	var view: Rect2 = game.camera.play_area()
	for i in 128:
		var point: Vector2 = spawn._random_spawn_position()
		_check(not view.intersection(player.field).has_point(point), "entry outside visible play")
		_check(point.distance_to(player.position) >= 230.0, "clearance at fence")
	game._start_wave(8)
	var scout = _spawn("fast", player.position - Vector2(160, 0))
	_check(not scout._can_cast, "no dive during introduction")
	var previous: float = scout.max_hp
	game._start_wave(9)
	var crow = _spawn("fast", player.position - Vector2(160, 0))
	_check(crow.max_hp > previous and crow._can_cast, "wave nine dive and health scaling")
	var tank = _spawn("tank", player.position - Vector2(300, 0))
	tank.take_damage(1, Vector2.RIGHT, 100)
	_check(tank.knockback_velocity.is_equal_approx(Vector2(35,0)), "barrel resists knockback")
	var first = _spawn("basic", player.position - Vector2(120, 0))
	var second = _spawn("basic", player.position - Vector2(150, 0))
	_check(not first.cut_off and second.cut_off, "alternating chase and intercept")
	var opening: float = first.speed
	var hp: float = first.max_hp
	game._start_wave(19)
	var late = _spawn("basic", player.position - Vector2(120, 0))
	_check(opening < late.speed and late.max_hp > hp, "pursuit grows through wave nineteen")
	_check(late.speed >= player.BASE_MOVE_SPEED * 0.95 and late.speed <= player.BASE_MOVE_SPEED * 1.05,
			"late mice approach a running dog's speed")


func _next_crow(point: Vector2):
	for i in 2:
		_check(not _spawn("fast", point)._can_cast, "two ordinary crows between dives")
	return _spawn("fast", point)


func _check_crows() -> void:
	game._start_wave(9)
	var p: Vector2 = player.position
	var hp: float = player.current_hp
	var crow = _spawn("fast", p - Vector2(215,0))
	var other = _next_crow(p - Vector2(120,0))
	_check(crow._tick_cast(0.0) and crow._dash_end == p, "aim beyond old map")
	_check(not other._tick_cast(0.0), "only one windup")
	player.position += Vector2.UP * 80
	crow._tick_cast(0.63)
	_check(crow._phase == crow.BossPhase.WINDUP and crow._dash_end == p, "fixed lane and reaction time")
	crow._tick_cast(0.02)
	crow._tick_cast(1.0)
	_check(player.current_hp == hp and not has_group("ranged_warning"), "sidestep avoids damage")
	crow._tick_cast(0.5)
	_check(not crow._can_cast, "one dive per crow")
	player.position = p
	other._tick_cast(0.0)
	other._tick_cast(0.65)
	other._tick_cast(1.0)
	_check(is_equal_approx(player.current_hp, hp - other.damage - 2), "one hit on locked lane")
	var third = _next_crow(p - Vector2(218,0))
	third._tick_cast(0.0)
	third.take_damage(third.max_hp)
	_check(not has_group("ranged_warning"), "kill interrupts dive")
	player.position = player.field.end
	var corner = _next_crow(player.position - Vector2(200, 50))
	_check(corner._tick_cast(0.0) and corner._dash_end.distance_to(player.position) <= corner.RADIUS,
			"corners stay in reach")
	player.position = p


func _check_casters() -> void:
	for w in range(5, 10):
		game._start_wave(w)
		var count := 0
		for n in 12:
			var bird = _spawn("ranged", player.position - Vector2(160,0))
			count += int(bird.lead_strike)
		_check(count == [0,2,2,3,4][w-5], "prediction ramp %d" % w)
	var bird = _spawn("ranged", player.position - Vector2(160,0))
	_check(bird._tick_cast(0.0) and bird._strike_position == player.position, "pepper reaches new corner")
	game._start_wave(12)
	var oracle = _spawn("elite_oracle", player.position - Vector2(100,0))
	oracle._lock_attack()
	_check(oracle.marks[1] == player.position, "elite marks beyond old walls")
	_check(player.field.has_point(oracle.marks[2]), "all marks in reach")


func _check_boss() -> void:
	game._start_wave(20)
	var boss = spawn._living.keys()[0]
	boss.position = Vector2(-1030, -550)
	game.hud._update_bearing()
	_check(game.hud._bearing.visible, "locate offscreen boss")
	boss._tick_boss(3.0)
	_check(boss._phase == boss.BossPhase.PURSUE and not boss.seal.is_active(), "no offscreen opener")
	boss.add_to_group("ranged_warning")
	boss._phase_time = 0.05
	boss._tick_boss(0.2)
	_check(boss._phase == boss.BossPhase.PURSUE, "reserved warning still requires a visible attacker")
	boss.position = player.position - Vector2(210, 0)
	game.hud._update_bearing()
	_check(not game.hud._bearing.visible, "hide in view")
	boss._begin_attack()
	_check(boss._dash_end.x > player.position.x and player.field.has_point(boss._dash_end), "dash covers outer roof")
	game.hud.clear_encounter()
	_check(not game.hud._bearing.visible, "clear on retirement")
