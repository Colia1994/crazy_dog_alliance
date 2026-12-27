# python3 tests/compare_wave_clock.py [--pack build/wechat/engine/godot.zip]
# 全波自然刷怪。用物理步输入同一路线，逐步对照事件、玩家、敌群与掉落。
extends SceneTree

const ROUTE := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.LEFT,
		Vector2.UP, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]

var events := []
var spawned := 0
var kills := 0
var shots := 0
var ticks := 0
var cleared := 0
var completed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(844, 390)
	var args := OS.get_cmdline_user_args()
	var number := int(args[0])
	var run_seed := int(args[2]) if args.size() > 2 else 12345
	seed(run_seed)
	var gm := root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.start_new_game(null, 0, run_seed, "shotgun")
	gm.go_to_game()
	await scene_changed
	paused = true
	var game = current_scene
	var player = game.player
	var weapons = player.weapon_manager
	# 只提高生命上限，保证第 19 波能跑到自然结算。
	player.attribute_system.add_modifier("wave_clock", GameEnums.Attribute.MAX_HP, 1000)
	for id in ["pistol", "fist", "flamethrower", "shotgun", "sword"]:
		if not weapons.add_weapon(game.item_database.get_weapon_by_id(id), 1):
			push_error("Cannot equip " + id)
			quit(1)
			return

	# 入场时游戏自动开启第一波。暂停等布局稳定，三档都在物理步首重开目标波次。
	for frame in 4:
		await process_frame
	await physics_frame
	var wave = game.wave_manager
	game.spawner.enemy_spawned.connect(_spawn)
	wave.wave_timer_updated.connect(func(_time): ticks += 1)
	wave.wave_cleared.connect(func(_drops): cleared += 1)
	wave.wave_completed.connect(func(_number): completed += 1)
	weapons.weapon_fired.connect(func(slot):
		shots += 1
		events.append(["fire", slot]))
	player.player_damaged.connect(func(amount): events.append(["hurt", amount]))
	player.materials_collected.connect(func(amount): events.append(["materials", amount]))
	player.xp_collected.connect(func(amount): events.append(["xp", amount]))

	var first_step := Engine.get_physics_frames()
	var first_render := Engine.get_process_frames()
	game._start_wave(number)
	var duration := roundi(wave.get_current_wave_data().duration * 60)
	var history := PackedInt64Array()
	while wave.is_wave_active() and history.size() < duration + 2:
		player._stick.direction = ROUTE[floori(history.size() / 90.0) % ROUTE.size()]
		# 直到下一步开始才采样，确保本步的掉落、刷怪和超时回调均已完成。
		await physics_frame
		history.append(_snapshot(gm, game))
		events.clear()
	var steps := Engine.get_physics_frames() - first_step
	var renders := Engine.get_process_frames() - first_render
	for frame in 4:
		await process_frame

	var result := {"wave": number, "steps": steps, "spawned": spawned, "kills": kills,
			"shots": shots, "hp": player.current_hp, "materials": gm.current_materials,
			"xp": gm.current_xp, "level": gm.current_level}
	var valid: bool = Engine.get_physics_ticks_per_second() == 60 and steps == history.size() \
			and steps == duration and ticks == steps + 1 \
			and cleared == 1 and completed == 1 and paused and game._sweep.visible \
			and gm.waves_survived == number and spawned == game.spawner.get_spawned_count() \
			and kills == gm.enemies_killed and kills > 0 and shots > 0 and gm.current_materials > 0 \
			and game.spawner.get_alive_count() == 0 and get_node_count_in_group("drops") == 0
	if not valid:
		push_error("Incomplete wave %s, timer=%d, cleared=%d, completed=%d" % [result, ticks, cleared, completed])
		quit(1)
		return
	# 每步只有一个摘要，存进运行器的临时目录，不把数千步写入控制台。
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	file.store_string(JSON.stringify({"history": history, "renders": renders, "result": result}, "", true, true))
	file.close()
	quit()


func _spawn(enemy) -> void:
	spawned += 1
	var index := spawned
	events.append(["spawn", index, enemy.enemy_data.id, enemy.global_position, enemy._material_yield])
	enemy.died.connect(func(_enemy, position):
		kills += 1
		events.append(["kill", index, position]))


func _snapshot(gm, game) -> int:
	var player = game.player
	var values := [events, ticks, game.wave_manager.get_time_remaining(), player.global_position,
			player.velocity, player.current_hp, player.invulnerability_timer, player.attribute_system.combat_rng.state,
			gm.loot_motion.state, gm.current_materials, gm.current_xp, gm.current_level, gm.enemies_killed]
	for enemy in get_nodes_in_group("enemies"):
		values.append_array([enemy.enemy_data.id, enemy.global_position, enemy.velocity, enemy.current_hp])
	for drop in get_nodes_in_group("drops"):
		values.append_array([drop.global_position, drop.drop_type, drop.value, drop.bonus_xp])
	return hash(values)
