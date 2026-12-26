extends SceneTree

# Run against the actual scenes and UI. Drop and boss fixtures skip long wave timers.
var failures := 0
var gm
var sprites

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	gm = root.get_node("GameManager")
	sprites = root.get_node("SpriteGenerator")
	change_scene_to_file(gm.MAIN_MENU_SCENE)
	await scene_changed
	current_scene._start_btn.pressed.emit()
	await scene_changed
	var select = current_scene
	_check(select._buttons_by_id.size() == 16, "all portraits available")
	for bad in ["abc", "0", "-1", "1.2", "+2"]:
		select._validate_seed(bad)
		_check(select._confirm_button.disabled, "invalid seed accepted " + bad)
	select.set_run_seed(12345)
	_check(not select._confirm_button.disabled, "valid seed")
	_check_assets(select)
	select._buttons_by_id.ranger.pressed.emit()
	select._confirm_button.pressed.emit()
	await scene_changed
	var game = current_scene
	await _frames(2)
	_check(gm.run_seed == 12345 and gm.current_wave == 1, "seed and wave")
	_check(game.player.max_hp == 13 and game.player.current_hp == game.player.max_hp, "full character HP at start")
	var board: Rect2 = game.get_node("Arena/ArenaBorder").field
	_check(board == ArenaBorder.FULL_FIELD and not game.camera.play_area().encloses(board), "camera shows part of the field")
	game._toggle_pause()
	_check(paused and "12345" in game.pause_menu._stats_label.text, "seed on pause screen")
	game._toggle_pause()
	_check(not paused, "unpaused")
	await _check_court(game)
	_check_combat(game)
	await _check_rewards(game)
	game._start_wave(20)
	game.player.take_boss_hit(18)
	_check(game.player.current_hp == 1 and game.hud._hp_label.text.begins_with("1 /"),
			"full-health ranger keeps one HP on a lethal boss hit")
	_check(game.hud._wave_banner.visible and "保命触发" in game.hud._wave_banner.text,
			"guard shows a separate retreat cue")
	await _frames(72)
	_check(not game.hud._wave_banner.visible, "guard cue fades before the next warning")
	game.wave_manager._process(91.0)
	_check(paused and game.game_over_ui.visible and not gm.last_run_victory, "timed out with boss alive")
	_check(game.game_over_ui._title_label.text == "挑战超时", "timeout explained")
	await _frames(16)
	_check(not game.game_over_ui._menu_btn.disabled, "menu unlocked after report entrance")
	game.game_over_ui._menu_btn.pressed.emit()
	await scene_changed
	_check(not paused and current_scene.scene_file_path == gm.MAIN_MENU_SCENE, "return to menu")
	current_scene._start_btn.pressed.emit()
	await scene_changed
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	game = current_scene
	_check(gm.run_seed > 0 and gm.current_materials == 0 and gm.current_level == 1, "fresh random run")
	game._start_wave(20)
	var boss = get_first_node_in_group("enemies")
	_check(boss.enemy_data.id == "boss", "final wave starts with the boss")
	boss.take_damage(boss.max_hp)
	await _frames(5)
	await game._sweep.finished
	_check(gm.last_run_victory and gm.waves_survived == 20 and gm.enemies_killed == 1, "boss victory")
	_check(game.game_over_ui.visible and not game.shop_ui.visible, "no shop on victory")
	print("Integration checks failed: ", failures)
	quit(1 if failures else 0)

func _check_assets(select) -> void:
	var attrs := AttributeSystem.new()
	root.add_child(attrs)
	var db = select._weapons
	for character in select._character_system.get_all_characters():
		attrs.reset()
		attrs.apply_character_bonuses(character)
		select._buttons_by_id[character.id].pressed.emit()
		_check(select._portrait.texture != null, "portrait " + character.id)
		var id: String = character.starting_weapons[0] if character.starting_weapons else "fist"
		var weapon = db.get_weapon_by_id(id)
		_check(DamageCalculator.calculate_damage(weapon, 0, attrs) > 0, "starter " + character.id)
		_check(select._loadout.text.contains(weapon.display_name), "starter preview " + character.id)
	for item in db.get_all_items():
		_check(sprites.get_sprite("item_" + item.id) != null, "item " + item.id)
	for weapon in db.get_all_weapons():
		_check(sprites.get_sprite("icon_" + weapon.id) != null, "weapon " + weapon.id)
	attrs.free()

func _check_court(game) -> void:
	var p = game.player
	var limit: Vector2 = p.field.end
	var visible_court := root.get_visible_rect().grow_side(SIDE_TOP, -78)
	for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN,
			Vector2(-1,-1), Vector2(-1,1), Vector2(1,-1), Vector2(1,1)]:
		p.position = side * (limit - Vector2.ONE)
		var actions := []
		if side.x: actions.append("move_left" if side.x < 0 else "move_right")
		if side.y: actions.append("move_up" if side.y < 0 else "move_down")
		for action in actions:
			Input.action_press(action)
		await physics_frame
		await physics_frame
		var settled: float = p._runner.cycle
		await physics_frame
		_check(p._runner.cycle == settled, "no running in place at boundary %s" % side)
		for action in actions:
			Input.action_release(action)
		_check(p.position == side * limit, "can walk to boundary %s" % side)
		var dog: Sprite2D = p.get_node("Sprite2D")
		var rect := dog.get_global_transform_with_canvas() * dog.get_rect()
		_check(visible_court.encloses(rect), "visible at edge %s" % rect)
	p.position = Vector2.ZERO
	await physics_frame


func _check_combat(game) -> void:
	var p = game.player
	var attrs = p.attribute_system
	var wm = p.weapon_manager
	var pistol = wm.weapons[0].data
	_check(pistol.id == "pistol" and DamageCalculator.reach(pistol, 0, attrs) == 270, "ranger reach")
	_check(is_equal_approx(DamageCalculator.apply_armor(16, 10), 10), "armor mitigates")
	game.spawner._spawn_one()
	var enemy = get_first_node_in_group("enemies")
	enemy.position = Vector2(300, 0)
	wm._update_target()
	wm._tick_weapons(0)
	_check(wm.weapons[0].cooldown_remaining == 0, "no cooldown out of range")
	enemy.position = Vector2(250, 0)
	wm._tick_weapons(0)
	var shot = get_first_node_in_group("player_attacks")
	var end: Vector2 = shot.global_position + shot.direction * shot.max_range
	_check(is_equal_approx(end.distance_to(wm.global_position), 270), "projectile matches targeting")
	attrs.add_modifier("test", GameEnums.Attribute.LIFE_STEAL, 100)
	p.take_damage(5)
	p.take_damage(5)
	p.on_hit_enemy()
	p.on_hit_enemy()
	_check(p.current_hp == p.max_hp - 4, "damage immunity and leech throttle")
	attrs.remove_all_from_source("test")

func _check_rewards(game) -> void:
	var attrs = game.player.attribute_system
	var levels = game.level_up_manager
	for attr in AttributeSystem.ATTRIBUTE_CAPS:
		attrs.add_modifier("caps", attr, 200)
	for i in 128:
		for option in levels._generate_options():
			var key := String(option.id).get_slice("_t", 0)
			_check(key not in ["melee_damage", "range", "crit_chance", "dodge"], "unusable upgrade " + key)
	attrs.remove_all_from_source("caps")
	game.player.add_xp(8)
	_check(not paused and not game.level_up_ui.visible, "no mid-wave upgrade popup")
	for type in 2:
		var drop = load("res://scenes/items/drop_item.tscn").instantiate()
		drop.auto_setup_on_ready = true
		drop.initial_type = type
		drop.initial_value = 80 if type == 0 else 11
		game.drops_root.add_child(drop)
		drop.position = Vector2(400, 200)
	game.wave_manager._complete_wave()
	var shop = game.shop_ui
	_check(gm.current_materials == 80 and gm.current_level == 3, "all drops credited immediately")
	await game._sweep.finished
	for level in [2, 3]:
		_check(paused and game.level_up_ui.visible and not shop.visible and game._offered_level == level, "upgrade order")
		var button = game.level_up_ui._option_buttons[0]
		_check(button.get_child(1).texture != null, "upgrade icon")
		button.pressed.emit()
		button.pressed.emit()
		await _frames(16)
	_check(shop.visible and not game.level_up_ui.visible and paused, "one choice per earned level")
	_check(shop._materials_label.text == "80", "shop shows full wallet")
	game._apply_item_tags(game.item_database.get_item_by_id("dangerous_bunny"))
	game._refresh_shop_ui()
	_check(shop._reroll_button.text == "免费刷新", "free reroll displayed")
	shop._reroll_button.pressed.emit()
	_check(gm.current_materials == 80 and game._free_rerolls == 0, "free reroll consumed")
	var cost: int = game.shop_manager.get_reroll_cost(1)
	shop._reroll_button.pressed.emit()
	_check(gm.current_materials == 80 - cost, "paid reroll matches quote")
	var price: int = game.shop_manager.get_slot(0).price
	shop._slot_buy_buttons[0].pressed.emit()
	_check(gm.current_materials == 80 - cost - price and shop._slot_buy_buttons[0].disabled, "charged once")
	shop._next_wave_button.pressed.emit()
	_check(not paused and gm.current_wave == 2 and not shop.visible, "next wave starts")
	_check(game.player.current_hp == game.player.max_hp and not has_group("player_attacks"), "wave reset")
