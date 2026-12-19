extends SceneTree
## Headless policy test. --fixed-fps 60 --script tests/playthrough.gd -- ranger 12345 idle
## Never changes player stats, money, time or enemies. Choices are based on visible offers.
var hits := 0
var upgrades := 0
var spawned := {}
var purchases := 0
var active_frames := 0
var moving := false
var hunt := false
var character := "ranger"
var run_id := 12345
var waves := 20
var starter := ""

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: character = args[0]
	if args.size() > 1: run_id = int(args[1])
	if args.size() > 2:
		moving = args[2] != "idle"
		hunt = args[2] == "hunt"
	if args.size() > 3: waves = int(args[3])
	if args.size() > 4: starter = args[4]
	var gm = root.get_node("GameManager")
	seed(run_id)
	change_scene_to_file(gm.MAIN_MENU_SCENE)
	await scene_changed
	current_scene._start_btn.pressed.emit()
	await scene_changed
	current_scene._buttons_by_id[character].pressed.emit()
	if current_scene.has_method("set_run_seed"):
		current_scene.set_run_seed(run_id)
	if starter.is_empty():
		current_scene._confirm_button.pressed.emit()
	else:
		current_scene._choose_weapon.pressed.emit()
		var armory = current_scene._armory
		if not armory._tiles.has(starter):
			push_error("Unavailable weapon " + starter)
			quit(2)
			return
		armory._tiles[starter].pressed.emit()
		armory._launch.pressed.emit()
	await scene_changed
	var game = current_scene
	var actual: String = game.player.weapon_manager.weapons[0].data.id
	if not starter.is_empty() and actual != starter:
		push_error("Unexpected weapon " + actual)
		quit(2)
		return
	if "run_seed" in gm and gm.run_seed != run_id:
		push_error("Seed mismatch")
		quit(2)
		return
	# Set the independently randomized legacy managers for before/after comparisons.
	for manager in [game.shop_manager, game.level_up_manager, game.item_database]:
		if not manager.has_method("set_run_seed"):
			manager._rng.seed = run_id
	game.player.player_damaged.connect(func(_amount): hits += 1)
	game.spawner.enemy_spawned.connect(func(e):
		var key = e.enemy_data.id
		spawned[key] = spawned.get(key, 0) + 1)
	for step in 83000:
		await process_frame
		if game.game_over_ui.visible:
			break
		if game.level_up_ui.visible:
			var options = game.level_up_manager.get_current_options()
			var best := -1
			var pick := 0
			for i in options.size():
				var key: String = options[i].id.rsplit("_t", true, 1)[0]
				var score: int = {"attack_speed":9, "ranged_damage":10 if character == "ranger" else 1,
					"melee_damage":0 if character == "ranger" else 10, "damage":7,
					"crit_chance":3, "dodge":2, "harvesting":5, "luck":2,
					"elemental_damage":3}.get(key,0) * (1 + int(options[i].tier))
				if score > best:
					best = score
					pick = i
			game.level_up_ui._option_buttons[pick].pressed.emit()
			upgrades += 1
			for frame in 24: await process_frame
		elif game.shop_ui.visible:
			print("WAVE ", gm.current_wave, " kills=", gm.enemies_killed, " hp=",game.player.current_hp,
				" lv=",gm.current_level," money=",gm.current_materials," hits=",hits,
				" weapons=",game.player.weapon_manager.weapons.size())
			if gm.current_wave >= waves:
				break
			await _shop(game, gm)
		elif not paused:
			if moving:
				_steer(game.player.global_position)
			active_frames += 1
	var boss_hp := 0
	for enemy in get_nodes_in_group("enemies"):
		if enemy.enemy_data.id == "boss":
			boss_hp = ceili(enemy.current_hp)
	print("RUN ", JSON.stringify({"seed":run_id, "starter":actual, "character":character, "moving":moving, "hunt":hunt,
		"wave":gm.current_wave,"victory":gm.last_run_victory,"kills":gm.enemies_killed,
		"hp":game.player.current_hp,"boss_hp":boss_hp,"hits":hits,"level":gm.current_level,"upgrades":upgrades,
		"purchases":purchases,"spawned":spawned}))
	if game.game_over_ui.visible:
		game.game_over_ui._menu_btn.pressed.emit()
		await scene_changed
		quit(0 if current_scene.scene_file_path == gm.MAIN_MENU_SCENE else 1)
	else:
		quit(0 if waves < 20 and gm.current_wave >= waves else 1)

func _steer(pos: Vector2) -> void:
	# Keep moving in an ellipse without reading enemy locations.
	var angle := active_frames / 112.0
	var delta := Vector2(345 * cos(angle), 205 * sin(angle)) - pos
	# During the final fight, a melee build should close the gap during recovery.
	if hunt:
		for enemy in get_nodes_in_group("enemies"):
			if enemy.enemy_data.id != "boss": continue
			var to_boss: Vector2 = enemy.global_position - pos
			var normal := to_boss.normalized()
			var sidestep := normal.orthogonal()
			if pos.dot(sidestep) > 0: sidestep = -sidestep
			delta = to_boss - normal * 72.0
			if enemy._phase in [enemy.BossPhase.WINDUP, enemy.BossPhase.DASH]:
				delta = sidestep * 120.0 - normal * 20.0
			break
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)
	if absf(delta.x) > 2: Input.action_press("move_right" if delta.x > 0 else "move_left")
	if absf(delta.y) > 2: Input.action_press("move_down" if delta.y > 0 else "move_up")

func _shop(game, gm) -> void:
	var ui = game.shop_ui
	for n in 8:
		var slots = game.shop_manager.get_slots()
		for i in slots.size():
			var s = slots[i]
			if s.item_data == null or ui._slot_buy_buttons[i].disabled: continue
			var wanted: bool = (s.is_weapon and ((s.item_data.weapon_type == 1) == (character == "ranger"))) or s.item_data.id in [
				"coffee","missile","focus","crown","dog_bone","clover","piggy_bank","metal_detector","adrenaline"]
			if wanted:
				ui._slot_buy_buttons[i].pressed.emit()
				purchases += 1
				await process_frame
		if gm.current_materials < 19 + gm.current_wave * 3 or ui._reroll_button.disabled: break
		ui._reroll_button.pressed.emit()
		await process_frame
	ui._next_wave_button.pressed.emit()
