# godot --headless --fixed-fps 60 --script res://tests/seed_retry.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _state(game) -> Array:
	return [game.spawner._formation_rng.state, game.spawner._position_rng.state,
			game.spawner._loot_rng.state, game.level_up_manager._rng.state,
			game.shop_manager._rng.state, game.player.attribute_system.combat_rng.state,
			game._tree_roll.duplicate(true)]


func _press(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	root.size = Vector2i(667, 375)
	var gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	var chars = load("res://scripts/core/character_system.gd").new()
	root.add_child(chars)
	var dog = chars.get_character_by_id("schnauzer")
	gm.start_new_game(dog, GameEnums.DangerLevel.D2, 997171117, "laser_gun")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	var opening := _state(game)
	game.spawner._spawn_one()
	var first = game.spawner._living.keys().back()
	var pos: Vector2 = first.global_position
	gm.enemies_killed = 33
	game._toys_seen = 2
	game.economy_manager.add_materials(93)
	game.shop_manager._rng.randi()
	game.level_up_manager._rng.randi()
	game.player.weapon_manager.add_weapon(game.item_database.get_weapon_by_id("shotgun"), 2)
	game._end_run(false)
	var result = game.game_over_ui
	_check(result._retry_btn.visible and result._retry_btn.disabled, "retry protected during fade")
	result._retry_btn.pressed.emit()
	_press(result._retry_btn)
	for frame in 16:
		await process_frame
	_check(paused and current_scene == game and result._replay_btn.has_focus(), "ignore carried tap")
	for dim in [Vector2i(844,390), Vector2i(1024,768), Vector2i(667,375)]:
		root.size = dim
		await process_frame
		var view := root.get_visible_rect()
		var pad: Vector2 = Vector2(47,144) * view.size.x / dim.x
		result._place_page(pad)
		var safe := view.grow_side(SIDE_LEFT, -pad.x).grow_side(SIDE_RIGHT, -pad.y)
		_check(safe.encloses(result._card.get_global_rect()), "clear of notch and capsule")
		var end_x := 0.0
		for button in [result._menu_btn, result._pick_btn, result._replay_btn, result._retry_btn]:
			var box: Rect2 = button.get_global_rect()
			_check(result._card.get_global_rect().encloses(box) and box.position.x > end_x, "separate targets")
			_check(box.size.y * dim.y / view.size.y > 35, "larger than 35 logical pixels")
			end_x = box.end.x
	_press(result._retry_btn)
	result._replay_btn.pressed.emit()
	for frame in 4:
		await process_frame
	_check(not paused and current_scene != game and current_scene.scene_file_path == gm.GAME_SCENE,
			"one transition to a live match")
	_check(gm.run_seed == 997171117 and gm.current_character == dog and gm.danger_level == GameEnums.DangerLevel.D2,
			"same seed, character and difficulty")
	game = current_scene
	_check(gm.current_wave == 1 and gm.current_materials == 0 and gm.enemies_killed == 0
			and game._toys_seen == 0 and not game._toy, "progress not carried over")
	_check(game.player.weapon_manager.weapons.size() == 1 and
			game.player.weapon_manager.weapons[0].data.id == "laser_gun", "same starter")
	_check(_state(game) == opening, "identical combat, shop, upgrade, loot, air drop and formation streams")
	game.spawner._spawn_one()
	_check(game.spawner._living.keys().back().global_position == pos, "same first spawn")
	game.game_over_ui.show_result(true, 20, 2300, 40, false, true)
	_check(not game.game_over_ui._retry_btn.visible and game.game_over_ui._chest_btn.visible,
			"boss chest keeps priority")
	print("Same seed restart failures ", failures)
	quit(int(failures > 0))
