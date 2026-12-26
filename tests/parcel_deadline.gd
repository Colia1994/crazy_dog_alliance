# godot --headless --fixed-fps 30 --script tests/parcel_deadline.gd
# 同一组用例也在 60 和 120 Hz 跑。游戏物理固定 60 Hz。
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	await _case(32)
	await _case(33)
	await _case(34)
	await _case(33, true)
	print("Parcel deadline failures: ", failures)
	quit(int(failures > 0))


func _case(steps: int, walk_out := false) -> void:
	var gm := root.get_node("GameManager")
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	paused = true
	var game = current_scene
	game.player.weapon_manager.set_physics_process(false)
	game.spawner.set_physics_process(false)
	var wave = game.wave_manager
	# 第一波必出材料包。只跳过空投飞行，拆封进度、移动和回收均由真实场景更新。
	await physics_frame
	game._on_wave_timer_updated(game._tree_roll.remaining)
	var parcel = game._snack_tree
	var value: int = parcel._value
	var direction := -1 if parcel.position.x > 0 else 1
	var action := "move_left" if direction == -1 else "move_right"
	game.player.position = parcel.position + Vector2(67 * direction, 0)
	var trace := {"ticks":0, "opened":[], "ends":0, "paid":0}
	game.player.materials_collected.connect(func(amount): trace.paid += amount)
	wave.wave_timer_updated.connect(func(_t): trace.ticks += 1)
	wave.wave_completed.connect(func(_n): trace.ends += 1)
	parcel.dropped.connect(func(_drop): trace.opened.append(trace.ticks + 1))
	wave._time_remaining = steps / 60.0
	paused = false
	for tick in range(1, steps + 1):
		if tick > 1:
			await physics_frame
		if tick == 14:
			paused = true
			var progress: float = parcel._unzip
			for i in 5:
				await physics_frame
			_check(parcel._unzip == progress and trace.ticks == 13, "pause freezes parcel and clock")
			paused = false
		if walk_out and tick == steps:
			Input.action_press(action)
	await physics_frame
	Input.action_release(action)
	for i in 3:
		await physics_frame
	var expected := steps >= 33 and not walk_out
	_check(trace.paid == (value if expected else 0), "credit the exact parcel value once")
	_check(trace.ticks == steps and trace.ends == 1 and paused, "one close on the last step")
	_check(trace.opened == ([33] if expected else []), "open on step 33 only if still close")
	_check(game._sweep.visible and game._sweep._total.x == (value if expected else 0), "same-step payout")
	_check(not has_group("drops") and not game.is_physics_processing(), "no leftover drops or polling")
	print("PARCEL ", steps, " exit=", walk_out, " ", trace, " material=", game._sweep._total.x)
