extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _run() -> void:
	var gm := root.get_node("GameManager")
	var sprites := root.get_node("SpriteGenerator")
	gm.go_to_character_select()
	await scene_changed
	var pepper: CharacterData = current_scene._character_system.get_character_by_id("schnauzer")
	gm.start_new_game(pepper, GameEnums.DangerLevel.D1, 218, "laser_gun")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	var result = game.game_over_ui
	gm.sync_wave_ended(7)
	gm.sync_wave(8)
	gm.enemies_killed = 193
	game.economy_manager.add_materials(485)
	game.player.weapon_manager.add_weapon(game.item_database.get_weapon_by_id("shotgun"), 2)
	seed(222)
	var expected := randi()
	seed(222)
	game._end_run(false)
	_check(paused and result.visible and result._title_label.text == "第 8 波失守", "failed wave")
	_check(result._stats[0].text == "7 / 20" and result._stats[1].text == "193"
			and result._stats[2].text == "1" and "218" in result._seed_label.text, "final stats on first frame")
	_check(result._portrait.texture == sprites.get_sprite("dog_schnauzer")
			and result._starter.texture == sprites.get_sprite("icon_laser_gun"), "chosen dog and custom starter")
	_click(result._replay_btn)
	_key(KEY_ENTER)
	await _frames(16)
	_check(current_scene == game and paused and result._replay_btn.has_focus(), "ignore early click, focus replay")
	_check(randi() == expected, "result animation leaves random sequence untouched")
	_key(KEY_LEFT)
	_check(result._pick_btn.has_focus(), "keyboard reaches roster")
	_key(KEY_LEFT)
	_check(result._menu_btn.has_focus(), "keyboard reaches menu")
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	var fresh_seed: int = gm.run_seed
	result._replay_btn.pressed.emit()
	result._pick_btn.pressed.emit()
	await _frames(3)
	_check(not paused and current_scene.scene_file_path == gm.GAME_SCENE and gm.current_wave == 1,
			"single scene transition to live first wave")
	_check(fresh_seed > 0 and fresh_seed != 218 and gm.run_seed == fresh_seed, "one new seed")
	_check(gm.enemies_killed == 0 and gm.waves_survived == 0 and gm.current_materials == 0, "clear prior run")
	var slots = current_scene.player.weapon_manager.weapons
	_check(gm.current_character == pepper and gm.danger_level == GameEnums.DangerLevel.D1
			and slots.size() == 1 and slots[0].data.id == "laser_gun" and slots[0].tier == 0,
			"same dog, difficulty and chosen weapon only")
	current_scene._end_run(false)
	await _frames(16)
	_click(current_scene.game_over_ui._pick_btn)
	await _frames(3)
	_check(not paused and current_scene.scene_file_path == gm.CHARACTER_SELECT_SCENE, "back to roster")
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	current_scene._start_wave(20)
	get_first_node_in_group("enemies").take_damage(99999)
	await _frames(20)
	result = current_scene.game_over_ui
	_check(result.visible and not result._boss_tip.visible and result._stats[0].text == "20 / 20",
			"victory report")
	_click(result._menu_btn)
	await _frames(3)
	_check(not paused and current_scene.scene_file_path == gm.MAIN_MENU_SCENE, "menu after victory")
	print("Result flow checks failed: ", failures)
	quit(int(failures > 0))
