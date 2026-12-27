# godot --headless --fixed-fps 60 --script res://tests/chest_preparation.gd
extends SceneTree

var gm
var game
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _start(wave: int) -> void:
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	if wave > 1:
		game._start_wave(wave)
	game.economy_manager.add_materials(50)
	_check(not game.chest_ui, "no chest at entry")


func _settle_box() -> void:
	# 远处漏捡的箱子只在真实波末结清后才进入队列。
	game._drop_chest(Vector2(450, 0), game.SmallChest.ELITE)
	_check(game._small_chests.is_empty(), "uncollected drop")
	game.wave_manager._complete_wave()
	_check(game._small_chests == [game.SmallChest.ELITE], "credit chest once")


func _offers() -> Array:
	return game._chest_options.map(func(o): return [o.data.id, o.tier, o.hint])


func _state() -> Array:
	return [game.economy_manager.get_materials(), game.shop_manager.owned_items.duplicate(),
			game._small_chests.duplicate(), game._toys_seen, gm.loot_motion.state,
			game.shop_manager._rng.state, game.item_database._rng.state, game.player.attribute_system.combat_rng.state]


func _try_input(ui) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_1
		key.pressed = down
		root.push_input(key, true)
		var tap := InputEventScreenTouch.new()
		tap.position = root.get_final_transform() * ui._choices[0].get_global_rect().get_center()
		tap.pressed = down
		root.push_input(tap, false)


func _prepared():
	var sweep = game._sweep
	var before := _state()
	_check(paused and sweep.visible and not game.chest_ui, "defer until after settlement")
	# 无头模式不启动音轨。用静音流监听真实的按键和提示音请求。
	var audio := root.get_node("Soundtrack")
	var old_tap = audio._tap
	var old_tag = audio._tag
	var probe := AudioStreamPlayer.new()
	probe.stream = AudioStreamGenerator.new()
	probe.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(probe)
	audio._tap = probe
	audio._tag = probe
	var ui
	var ready_at := INF
	var exposed := false
	while sweep.visible:
		if not ui and game.chest_ui:
			ui = game.chest_ui
			ready_at = sweep._elapsed
			_try_input(ui)
		exposed = exposed or not game._chest_options.is_empty() or probe.playing
		if ui:
			exposed = exposed or ui.visible or ui._selected != -1 or ui._deal != null or ui._chest._motion != null
		await process_frame
	_check(ready_at >= 0.12 and ready_at <= 0.70 and is_instance_valid(ui) and ui.is_node_ready(),
			"wave %d needs a prepared panel during sweep" % gm.current_wave)
	_check(not exposed and before == _state(), "no early reveal, input, sound, charge or reroll")
	audio._tap = old_tap
	audio._tag = old_tag
	probe.free()
	return ui


func _run() -> void:
	root.size = Vector2i(844, 390)
	gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	await _start(1)
	game.wave_manager._complete_wave()
	await game._sweep.finished
	_check(game.shop_ui.visible and not game.chest_ui and not ResourceLoader.has_cached("res://scripts/ui/boss_chest_ui.gd"),
			"empty wave keeps the panel lazy")

	await _start(10)
	_settle_box()
	var balance: int = gm.current_materials
	var panel = await _prepared()
	var expected = game.SmallChest.roll(gm.run_seed, 10, game.SmallChest.ELITE, game.shop_manager, game.player.weapon_manager)
	_check(game.chest_ui.visible and game._chest_options == expected, "unchanged small chest choices")
	if panel:
		_check(panel == game.chest_ui, "show the prepared small chest")
	var first := _offers()
	game.chest_ui._choices[0].pressed.emit()
	game.chest_ui._claim_btn.pressed.emit()
	_check(game.shop_manager.owned_items == [expected[0].data] and gm.current_materials == balance, "one free reward")

	await _start(10)
	_settle_box()
	game._sweep.finish()
	var immediate = game.chest_ui
	_check(immediate.visible and _offers() == first, "immediate finish opens synchronously")
	immediate._skip_btn.pressed.emit()
	immediate._claim_btn.pressed.emit()
	game._sweep.finish()
	await create_timer(0.80).timeout
	_check(game.shop_ui.visible and immediate == game.chest_ui and not immediate.visible and game._chest_options.is_empty()
			and game._small_chests.is_empty() and game.shop_manager.owned_items.is_empty(), "skip cancels pending callbacks")

	await _start(20)
	var boss = get_first_node_in_group("enemies")
	boss.take_damage(boss.max_hp)
	await game.wave_manager.wave_completed
	panel = await _prepared()
	await create_timer(0.30).timeout
	_check(game.game_over_ui.visible and (not game.chest_ui or not game.chest_ui.visible), "victory opens report first")
	game.game_over_ui._chest_btn.pressed.emit()
	expected = game.BossChest.roll(gm.run_seed, 20, game.shop_manager, game.player.weapon_manager)
	_check(game.chest_ui.visible and game._chest_options == expected, "unchanged boss choices")
	if panel:
		_check(panel == game.chest_ui, "reuse the prepared boss panel")

	await _start(10)
	_settle_box()
	var old = game
	await _start(20)
	game.wave_manager._complete_wave()
	await create_timer(0.80).timeout
	_check(not is_instance_valid(old) and game.game_over_ui.visible and not game.chest_ui
			and game._chest_options.is_empty(), "discard old preparation and never reward a timeout")
	print("Chest preparation failures: ", failures)
	quit(int(failures != 0))
