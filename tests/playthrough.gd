extends SceneTree
## Headless policy test. --fixed-fps 60 --script tests/playthrough.gd -- ranger 12345 idle
## Never changes player stats, money, time or enemies. Choices are based on visible offers.
var hits := 0
var boss_guard := false
var upgrades := 0
var spawned := {}
var purchases := 0
var active_frames := 0
var moving := false
var hunt := false
var duel := false
var hold_final := false
var policy := "idle"
const ReactionInput = preload("res://tests/reaction_input.gd")
var reaction: ReactionInput
var character := "ranger"
var run_id := 12345
var waves := 20
var starter := ""
var hits_by_wave := {}
var encounters := {}
var tracked_enemy
var boss_spacing := 0.0
var previous_hint := ""
var boss_start := Vector2.ZERO
var max_displacement := 0.0
var _idle_origin := Vector2.ZERO
var _idle_by_wave := {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: character = args[0]
	if args.size() > 1: run_id = int(args[1])
	if args.size() > 2:
		policy = args[2]
		moving = policy != "idle"
		hunt = policy == "hunt"
		hold_final = policy == "hold"
		duel = policy == "duel" or hold_final or policy in ReactionInput.MODES
		if policy in ReactionInput.MODES:
			reaction = ReactionInput.new(run_id, policy)
			reaction.cue_observed.connect(func(record): print("CUE ", JSON.stringify(record)))
	if args.size() > 3: waves = int(args[3])
	if args.size() > 4: starter = args[4]
	var gm = root.get_node("GameManager")
	# 无窗口模拟与图形重放都使用临时进度，避免测试胜利写入玩家存档。
	if "progress" in gm:
		gm.progress = gm.Progress.new()
		gm.progress.wins = {"schnauzer":true, "ranger":true, "mage":true, "engineer":true}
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
	if gm.current_character.id != character:
		push_error("Unexpected character " + gm.current_character.id)
		quit(2)
		return
	var actual: String = game.player.weapon_manager.weapons[0].data.id
	if not starter.is_empty() and actual != starter:
		push_error("Unexpected weapon " + actual)
		quit(2)
		return
	if "run_seed" in gm and gm.run_seed != run_id:
		push_error("Seed mismatch")
		quit(2)
		return
	if policy == "idle":
		# 第一波已在场景 ready 时开始。其后在每次开波完成定位时重新取原点。
		_begin_idle_wave(gm.current_wave, game.player)
		game.wave_manager.wave_started.connect(_begin_idle_wave.bind(game.player))
	# Set the independently randomized legacy managers for before/after comparisons.
	for manager in [game.shop_manager, game.level_up_manager, game.item_database]:
		if not manager.has_method("set_run_seed"):
			manager._rng.seed = run_id
	var records_guard: bool = game.player.has_signal("boss_guard_triggered")
	var chests := []
	var snacks := {"appeared":0, "broken":0, "biscuits":0, "picked":0}
	if "drops_root" in game:
		game.drops_root.child_entered_tree.connect(func(node):
			if node.has_signal("struck"):
				snacks.appeared += 1
				node.dropped.connect(func(_drop): snacks.broken += 1)
			elif "bonus_xp" in node and node.bonus_xp > 0:
				snacks.biscuits += 1
				node.collected.connect(func(_type, _value): snacks.picked += 1))
	if records_guard:
		game.player.boss_guard_triggered.connect(func(): boss_guard = true)
	game.player.player_damaged.connect(func(amount):
		hits += 1
		var wave: int = gm.current_wave
		hits_by_wave[wave] = hits_by_wave.get(wave, 0) + 1
		if wave == 20:
			print("HIT ", JSON.stringify({"seconds":encounters[20].time, "damage":amount,
				"hp":maxf(0, game.player.current_hp), "hint":previous_hint})))
	game.spawner.enemy_spawned.connect(func(e):
		var key = e.enemy_data.id
		spawned[key] = spawned.get(key, 0) + 1
		if key == "boss":
			boss_start = game.player.global_position
			if reaction and gm.current_wave > 20:
				reaction.reset_movement()
			# The shop can close while a direction is held. Start both policies at rest.
			for action in ["move_left", "move_right", "move_up", "move_down"]:
				Input.action_release(action)
			var snapshot := {"x":boss_start.x, "y":boss_start.y,
				"hp":game.player.current_hp, "boss_x":e.global_position.x, "boss_y":e.global_position.y,
				"boss_hp":e.max_hp, "money":gm.current_materials, "level":gm.current_level,
				"rng":str(game.player.attribute_system.combat_rng.state)}
			if "leech_rng" in game.player.attribute_system:
				snapshot.leech_rng = str(game.player.attribute_system.leech_rng.state)
			print("ENTRY ", JSON.stringify(snapshot))
		if key == "boss" or key.begins_with("elite_"):
			tracked_enemy = e
			previous_hint = ""
			encounters[gm.current_wave] = {"id":key, "hp":e.max_hp, "time":0.0, "defeated":false}
			e.died.connect(func(_enemy, _pos):
				var entry: Dictionary = encounters[gm.current_wave]
				entry.defeated = true
				entry.hp = 0))
	for step in 83000 + maxi(0, waves - 20) * 6000:
		await process_frame
		if policy == "idle" and (not paused or game.game_over_ui.visible):
			# 固定 60 Hz，在物理步之后读真实位置，包含致命一击那帧，不调整输入或坐标。
			var sample: Dictionary = _idle_by_wave[gm.current_wave]
			sample.samples += 1
			sample.max_px = maxf(sample.max_px, _idle_origin.distance_to(game.player.global_position))
		if gm.current_wave == 20:
			max_displacement = maxf(max_displacement, boss_start.distance_to(game.player.global_position))
		if game.game_over_ui.visible:
			if gm.current_wave < waves and game.game_over_ui._chest_btn.visible:
				if game.game_over_ui._chest_btn.disabled:
					continue
				game.game_over_ui._chest_btn.pressed.emit()
				# 优先直升已有武器或领取传说武器，满级满槽则取首件传说道具。
				var reward: Dictionary = game._chest_options[0]
				game.chest_ui._choices[0].pressed.emit()
				game.chest_ui._claim_btn.pressed.emit()
				assert(game._chest_options.is_empty() and not game.chest_ui.visible)
				chests.append({"wave":gm.current_wave, "id":reward.data.id, "tier":reward.tier+1})
				continue
			if gm.current_wave == 20 and is_instance_valid(tracked_enemy) and not gm.last_run_victory:
				encounters[20].hp = ceili(tracked_enemy.current_hp)
			break
		if game.chest_ui and game.chest_ui.visible and not game._small_chests.is_empty():
			var choice := _pick_small_chest(game)
			var offer: Dictionary = game._chest_options[choice]
			chests.append({"wave":gm.current_wave, "source":game._small_chests[0], "id":offer.data.id, "tier":offer.tier+1})
			game.chest_ui._choices[choice].pressed.emit()
			game.chest_ui._claim_btn.pressed.emit()
		elif game.level_up_ui.visible:
			var pick := _pick_upgrade(game)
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
			if is_instance_valid(tracked_enemy) and tracked_enemy.is_in_group("enemies"):
				var entry: Dictionary = encounters[gm.current_wave]
				entry.hp = ceili(tracked_enemy.current_hp)
				entry.time += 1.0 / 60.0
				if tracked_enemy.has_method("encounter_hint"):
					var hint: String = tracked_enemy.encounter_hint()
					if hint != previous_hint:
						print("SKILL %d %s %.1fs %dHP %s" % [gm.current_wave, entry.id, entry.time, entry.hp, hint])
						previous_hint = hint
			if moving:
				_steer(game.player.global_position)
			active_frames += 1
	for wave in encounters:
		encounters[wave].time = snappedf(encounters[wave].time, 0.1)
	var boss_hp: int = encounters.get(20, {}).get("hp", 0)
	_report_loadout(game)
	var summary := {"seed":run_id, "starter":actual, "character":gm.current_character.id, "moving":moving, "hunt":hunt,
		"policy":policy,"reaction":reaction.stats if reaction else {},
		"duel":duel,"hold_final":hold_final,"settled":game.game_over_ui.visible,"displacement":max_displacement,
		"wave":gm.current_wave,"victory":gm.last_run_victory,"kills":gm.enemies_killed,
		"hp":game.player.current_hp,"boss_hp":boss_hp,"hits":hits,"level":gm.current_level,"upgrades":upgrades,
		"purchases":purchases,"spawned":spawned,"snacks":snacks,"hits_by_wave":hits_by_wave,"encounters":encounters}
	if policy == "idle":
		summary.idle_by_wave = _idle_by_wave
	if records_guard:
		summary.boss_guard = boss_guard
	if "last_blow" in game.player:
		summary.last_blow = game.player.last_blow
	if waves > 20:
		summary.chests = chests
		summary.cleared = gm.waves_survived
	print("RUN ", JSON.stringify(summary))
	for wave in _idle_by_wave:
		var sample: Dictionary = _idle_by_wave[wave]
		if sample.samples <= 0 or not is_finite(sample.max_px) or sample.max_px > 0.01:
			push_error("Idle displacement invalid on wave %d" % wave)
			quit(1)
			return
	if hold_final and max_displacement > 0.01:
		push_error("Hold policy moved during boss fight")
		quit(1)
		return
	if game.game_over_ui.visible:
		# 淡入期间会拦截误触。等按钮解锁，再核对确实回到主菜单。
		for frame in 30:
			if not game.game_over_ui._menu_btn.disabled:
				break
			await process_frame
		if game.game_over_ui._menu_btn.disabled:
			push_error("Result menu did not unlock")
			quit(1)
			return
		game.game_over_ui._menu_btn.pressed.emit()
		for frame in 12:
			await process_frame
			if current_scene and current_scene.scene_file_path == gm.MAIN_MENU_SCENE:
				quit(0)
				return
		push_error("Result menu did not return to the title scene")
		quit(1)
	else:
		quit(0 if gm.waves_survived >= waves else 1)

func _begin_idle_wave(wave: int, player: Node2D) -> void:
	_idle_origin = player.global_position
	_idle_by_wave[wave] = {"start_x":_idle_origin.x, "start_y":_idle_origin.y, "samples":0, "max_px":0.0}


func _pick_small_chest(_game) -> int:
	return 0


func _pick_upgrade(game) -> int:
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
	return pick


func _report_loadout(_game) -> void:
	pass


func _steer(pos: Vector2) -> void:
	if hold_final and current_scene._current_wave == 20:
		for action in ["move_left", "move_right", "move_up", "move_down"]:
			Input.action_release(action)
		return
	# Keep moving in an ellipse without reading enemy locations.
	var angle := active_frames / 112.0
	var delta := Vector2(345 * cos(angle), 205 * sin(angle)) - pos
	# During the final fight, a melee build should close the gap during recovery.
	if duel and is_instance_valid(tracked_enemy) and tracked_enemy.is_in_group("enemies"):
		delta = _duel_move(tracked_enemy, pos)
	elif hunt:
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
	var keys := Vector2(signf(delta.x) if absf(delta.x) > 2 else 0.0,
			signf(delta.y) if absf(delta.y) > 2 else 0.0)
	if reaction and current_scene.wave_manager.get_current_wave_data().is_boss_wave:
		keys = reaction.tick(keys)
	if keys.x != 0: Input.action_press("move_right" if keys.x > 0 else "move_left")
	if keys.y != 0: Input.action_press("move_down" if keys.y > 0 else "move_up")

# Only pre-impact cues can be missed. The two fracture warnings are distinct.
func _boss_cue(enemy) -> String:
	if enemy.seal.is_warning():
		return "seal"
	match enemy._phase:
		enemy.BossPhase.WINDUP: return "dash"
		enemy.BossPhase.RING: return "ring"
		enemy.BossPhase.CROSS: return "cross"
		enemy.BossPhase.AFTERSHOCK: return "echo"
	return ""


# React to the same locked lanes and floor markers shown on screen.
func _duel_move(enemy, pos: Vector2) -> Vector2:
	var offset: Vector2 = enemy.global_position - pos
	var desired := 225.0 if character in ["ranger", "collie"] else 72.0
	var line := Vector2.ZERO
	if enemy.enemy_data.id == "boss":
		if boss_spacing > 0.0:
			desired = boss_spacing
		var missed := reaction != null and reaction.misses(_boss_cue(enemy))
		# A missed lane never hides an already burning floor.
		if enemy.seal.is_active() and not (missed and enemy.seal.is_warning()) \
				and pos.distance_to(enemy.seal.global_position) < enemy.seal.RADIUS + 14:
			return _leave_marker(pos, enemy.seal.global_position)
		if missed:
			return offset - offset.normalized() * desired
		match enemy._phase:
			enemy.BossPhase.AFTERSHOCK:
				var center: Vector2 = enemy._cross_center
				# Move from the diagonal safe pocket onto the old horizontal arm.
				return center + Vector2(110 if center.x < 0 else -110, 0) - pos
			enemy.BossPhase.WINDUP, enemy.BossPhase.DASH:
				line = enemy._dash_end - enemy.global_position
			enemy.BossPhase.CROSS:
				var center: Vector2 = enemy._cross_center
				return center + Vector2(84 if center.x < 0 else -84, 84 if center.y < 0 else -84) - pos
			enemy.BossPhase.RING:
				desired = 72.0 if offset.length() < 175 else 278.0
	elif enemy.state == enemy.State.ECHO:
		return _leave_marker(pos, enemy.echo_center) if pos.distance_to(enemy.echo_center) < 83 else Vector2.ZERO
	elif enemy.state in [enemy.State.WINDUP, enemy.State.RUSH]:
		if enemy.enemy_data.id == "elite_ram":
			line = enemy._dash_end - enemy.global_position
		else:
			line = enemy.marks[2] - enemy.marks[0]
	if line != Vector2.ZERO:
		var side := line.normalized().orthogonal()
		var origin: Vector2 = enemy.marks[1] if enemy.enemy_data.id == "elite_oracle" else enemy.global_position
		return side * (120.0 if side.dot(origin) < 0 else -120.0)
	return offset - offset.normalized() * desired


func _leave_marker(pos: Vector2, center: Vector2) -> Vector2:
	# Aim inward so a corner spawn cannot pin the player against a wall.
	var escape := Vector2(92 if center.x < 0 else -92, 92 if center.y < 0 else -92)
	return center + escape - pos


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
