extends SceneTree

# Verify the combat budget, real spawns, HUD handoff and rewards in the gameplay scene.
var failures := 0
var game


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var gm = root.get_node("GameManager")
	change_scene_to_file(gm.CHARACTER_SELECT_SCENE)
	await scene_changed
	current_scene.set_run_seed(12345)
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	game = current_scene
	_check_rates()
	var last_damage := 0.0
	for wave in range(1, 20):
		game._start_wave(wave)
		var data: WaveData = game.wave_manager.get_current_wave_data()
		var expected := ""
		if wave in [10, 14, 18]:
			expected = "elite_ram"
		if wave in [12, 16, 19]:
			expected = "elite_oracle"
		_check(data.has_elite == (expected != "") and data.elite_id == expected, "schedule %d" % wave)
		var samples: Array = []
		for i in 3 * data.enemy_types.size():
			game.spawner._spawn_one()
			var e = get_nodes_in_group("enemies").back()
			samples.append(e.enemy_data.id)
			if e.enemy_data.id == "basic" and samples.count("basic") == 1:
				_check(e.damage > last_damage, "no rounded contact damage plateau at wave %d" % wave)
				last_damage = e.damage
				if wave == 14:
					_check(is_equal_approx(e.damage, 3.575), "W14 unrounded contact")
					_check(DamageCalculator.apply_armor(e.damage, 10) / e.HIT_COOLDOWN > 8.0 / 5.0,
							"sustained contact outpaces eight regen and ten armor")
			if e.enemy_data.id == "ranged":
				var index := samples.count("ranged")
				var interval := 2 if wave >= 15 else 3
				if wave in [6, 7, 8]:
					interval = [6, 5, 4][wave - 6]
				_check(e.lead_strike == (wave >= 6 and index % interval == 0), "prediction %d" % wave)
		_check(samples.count("elite_ram") + samples.count("elite_oracle") == int(data.has_elite), "elite count %d" % wave)
		if data.has_elite:
			var n := data.enemy_types.size()
			_check(samples.slice(n, n * 2).has(expected), "elite in second formation %d" % wave)
			_check(samples.count("fast") == 3 * data.enemy_types.count("fast") - 1, "elite replaces a fast enemy")
			_check(samples.count("ranged") == 3, "caster quota preserved")
			var elite = game.hud._encounter
			_check(is_instance_valid(elite) and elite.enemy_data.id == expected, "HUD follows elite")
			_check(game.hud._encounter_panel.visible and not game.hud._enemy_hint.text.is_empty(), "elite warning")
		else:
			_check(not game.hud._encounter_panel.visible, "ordinary wave HUD")
		game.spawner.clear_wave()
		await process_frame

	_check(gm.enemies_killed == 0 and get_nodes_in_group("drops").is_empty(), "retiring gives no rewards")
	game._start_wave(10)
	for i in 16:
		game.spawner._spawn_one()
	var guard = game.hud._encounter
	_check(guard.max_hp == 2792 and guard.damage == 3, "first elite has introductory stats")
	guard.take_damage(guard.max_hp)
	for i in 3:
		await process_frame
	_check(gm.enemies_killed == 1 and game.wave_manager.is_wave_active(), "elite kill does not skip the wave")
	_check(not game.hud._encounter_panel.visible and game.hud._counters.visible, "HUD returns to loot")
	var rewards := {}
	for drop in get_nodes_in_group("drops"):
		var kind: String = drop.DropType.find_key(drop.drop_type)
		rewards[kind] = rewards.get(kind, 0) + drop.value
	_check(rewards == {"MATERIAL": 22, "XP": 6, "CHEST": 1}, "fixed elite bounty once")
	game.wave_manager._advance(61.0)
	await game._sweep.finished
	_check(game.level_up_manager.get_current_xp() == 6, "elite XP collected at timeout")
	_check(gm.current_materials >= 22, "elite bounty collected at timeout")
	_check(game.chest_ui.visible and game._chest_options.size() == 3, "one small chest after sweep")
	game.chest_ui._choices[0].pressed.emit()
	game.chest_ui._claim_btn.pressed.emit()
	game._start_wave(19)
	for i in 16:
		game.spawner._spawn_one()
	game.wave_manager._advance(61.0)
	await game._sweep.finished
	_check(gm.enemies_killed == 1 and not gm.last_run_victory and game.shop_ui.visible, "elite survival counts")
	_check(not game.hud._encounter_panel.visible and gm.waves_survived == 19, "timeout clears elite HUD")

	game._start_wave(20)
	var boss = get_first_node_in_group("enemies")
	_check(boss == game.hud._encounter and boss.max_hp == 117390 and boss.damage == 6, "boss endurance without higher burst")
	boss.take_damage(boss.max_hp * 0.5)
	_check("二阶段" in game.hud._enemy_stage.text, "second stage")
	game.wave_manager._advance(91.0)
	_check(not gm.last_run_victory and game.game_over_ui.visible, "boss still must die before timeout")
	print("Pressure checks failed: ", failures)
	quit(1 if failures else 0)


func _check_rates() -> void:
	for wave in range(1, 21):
		var config: WaveData = game.wave_manager.get_wave_config(wave)
		var original := (config.spawn_rate_start + config.spawn_rate_end) * 0.5
		var budget := ceili(config.duration * original) + int(wave == 20)
		_check(config.total_enemies == budget, "unchanged headcount cap %d" % wave)
		var sum := 0.0
		for i in 600:
			var rate := config.spawn_rate_at((i + 0.5) / 600.0)
			_check(rate > 0.0, "positive rate")
			sum += rate
		_check(is_equal_approx(sum / 600.0, original), "same budget at wave %d" % wave)
		for peak in [1.0 / 6.0, 0.5, 5.0 / 6.0]:
			var base := lerpf(config.spawn_rate_start, config.spawn_rate_end, peak)
			var lift := config.spawn_rate_at(peak) - base
			if wave >= 9 and wave < 20:
				_check(lift > 0, "three surges each late wave %d" % wave)
			else:
				_check(is_zero_approx(lift), "no early or boss surge")
