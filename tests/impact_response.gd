extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failures += 1


func _run() -> void:
	var manager := root.get_node("GameManager")
	manager.start_new_game(null, 0, 218, "fist")
	manager.go_to_game()
	await scene_changed
	var game = current_scene
	# 保持波次进行，避免最后一击触发收波全景而干扰震屏归位的检查。
	game.spawner.set_physics_process(false)
	game.player.weapon_manager.set_physics_process(false)
	var camera = game.camera
	var home: Vector2 = camera.offset
	var pause_button: Rect2 = game.hud._pause.get_global_rect()
	var traces = game._knockouts
	var time_scale := Engine.time_scale
	var enemies := []
	for i in 9:
		game.spawner._formation.append("tank")
		game.spawner._spawn_one()
		enemies.append(game.spawner._living.keys().back())
		enemies.back().position = Vector2(200 + i * 20, 140)
	var target = enemies[0]
	target.take_weapon_hit(1, Vector2.LEFT, 0, false, "fist")
	_check(camera.offset == home and not traces.is_processing(), "light hits stay local")
	target.take_weapon_hit(1, Vector2.LEFT, 120, true, "hammer")
	var peak: Vector2 = camera.offset
	_check(peak.x < home.x and is_equal_approx((home.x - peak.x) * camera.zoom.x, 2.1), "directional punch")
	_check(target.knockback_velocity.is_equal_approx(Vector2(-42, 0)) and not paused and Engine.time_scale == time_scale,
			"barrel armor absorbs 65% of knockback without slowing time")
	camera._process(1.0 / 30)
	camera.punch(Vector2.DOWN, 3.0)
	_check(camera.offset == peak and game.hud._pause.get_global_rect() == pause_button, "peak held, cooldown and stable HUD")
	game.player.take_damage(2)
	_check(is_equal_approx((camera.offset.y - home.y) * camera.zoom.y, 3.0), "player hurt takes priority")
	game._toggle_pause()
	_check(paused and camera.offset == home, "no frozen camera shake")
	game._toggle_pause()
	for enemy in enemies:
		enemy.take_weapon_hit(999, Vector2.RIGHT, 0, false, "hammer")
	_check(traces._pool.size() == 6 and traces.get_child_count() == 0, "bounded trace pool")
	for trace in traces._pool:
		_check(trace.texture != null and trace.travel == Vector2(14, 0), "finisher moves along the hit")
	for i in 10:
		await process_frame
	_check(game.spawner.get_alive_count() == 0 and not traces.is_processing(), "no phantom enemies or lingering traces")
	_check(camera.offset == home, "camera recentered")
	camera.punch(Vector2.LEFT, 3.0)
	_check(camera.offset == home, "no repeat during cooldown")
	for i in 22:
		await process_frame
	_check(not camera.is_processing() and camera.offset == home, "camera sleeps after cooldown")
	print("Impact response checks failed: ", failures)
	quit(int(failures != 0))
