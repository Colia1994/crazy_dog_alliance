# godot --fixed-fps 60 --disable-vsync --audio-driver Dummy --script res://tests/frame_cost.gd
# Fixed simulation step, wall clock timings. This is a synthetic load, not a balance run.
# -- phone high-damage followup 后选 mixed / element / gunner / snow / gadget / pellet。
# 追加 trace 只对比轨迹，不计时。
# 用 python3 tests/compare_cadence.py 固定物理输入，对照 30、60、120 帧的战斗轨迹。
extends SceneTree

const WARMUP := 120
const SAMPLES := 600
const MOB_COUNT := 63
const DROP_COUNT := 256

var shots := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var cadence := "cadence" in args
	var trace := "trace" in args or cadence
	if "phone" in args:
		# 微信 844 × 390 横屏、DPR 3 经适配器限幅后的实际画布，避免无窗口默认方形视野。
		root.size = Vector2i(2077, 960)
	seed(12345)
	var gm := root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.start_new_game(null, 0, 12345, "shotgun")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	root.focus_exited.disconnect(game._on_focus_lost)
	# Exercise the cached WeChat floor on desktop too, in both builds.
	var arena := game.get_node("Arena") as Node2D
	var floor_node := arena.get_node("ArenaBorder")
	if floor_node is ArenaBorder:
		arena.remove_child(floor_node)
		var cached := (floor_node as ArenaBorder).cached_floor()
		cached.name = "ArenaBorder"
		arena.add_child(cached)
		arena.move_child(cached, 0)
	game._start_wave(19)
	var spawner = game.spawner
	spawner.stop_spawning()
	var player = game.player
	var wm = player.weapon_manager
	wm.remove_weapon(0)
	var gear := ["shotgun", "shotgun", "shotgun", "shotgun", "shotgun", "shotgun"]
	var links := ["tracer_round", "wind_sock"]
	if "mixed" in args:
		gear = ["fist", "hammer", "coil_hook", "knife", "tesla_coil", "sword"]
		links = ["hand_wrap", "paw_spikes", "brass_gear", "roof_solar"]
	elif "element" in args:
		gear = ["laser_gun", "frost_bell", "flamethrower", "torch", "ember_kite", "laser_gun"]
		links = ["ember_flask", "static_pin"]
	elif "gunner" in args:
		# 远程＋元素，覆盖同池弹跳、穿透、溅射和普通弹交错出膛。
		gear = ["rubber_ball", "whistle_dart", "crossbow", "flamethrower", "ember_kite", "laser_gun"]
		links = ["tracer_round", "ember_flask"]
	elif "snow" in args:
		# 单独启用奶糖的溅射减速，保留其他压测属性。
		player.attribute_system.crew_id = &"samoyed"
		gear = ["snowball", "snowball", "snowball", "flamethrower", "ember_kite", "laser_gun"]
		links = ["ember_flask", "static_pin"]
	elif "gadget" in args:
		gear = ["laser_gun", "flamethrower", "ember_kite", "tesla_coil", "rivet_gun", "gear_hound"]
		links = ["ember_flask", "brass_gear"]
	for id in gear:
		var weapon: WeaponData = game.item_database.get_weapon_by_id(id)
		if not weapon or not wm.add_weapon(weapon, 3 if weapon.legendary else 2):
			push_error("Missing test weapon " + id)
			quit(1)
			return
	if "followup" in args:
		for id in links:
			game.shop_manager.owned_items.append(game.item_database.get_item_by_id(id))
		game._item_strikes.begin(12345, 19, wm.weapons, game.shop_manager.owned_items)
	wm.weapon_fired.connect(func(_slot): shots += 1)
	player.attribute_system.add_modifier("test", GameEnums.Attribute.ATTACK_SPEED, 100)
	player.attribute_system.add_modifier("test", GameEnums.Attribute.MAX_HP, 5000)
	# 可选高输出负载覆盖密集击杀和掉落生成。默认依旧使用原基准，便于跨版本对照。
	if "high-damage" in args:
		player.attribute_system.add_modifier("test", GameEnums.Attribute.DAMAGE, 150.0)
	player.begin_wave()
	for index in MOB_COUNT:
		spawner._spawn_one()
		var enemy = spawner._living.keys().back()
		enemy.global_position = Vector2.from_angle(index * TAU / MOB_COUNT) * Vector2(490, 267)
	var drop_scene: PackedScene = load("res://scenes/items/drop_item.tscn")
	for index in DROP_COUNT:
		var drop = drop_scene.instantiate()
		drop.initial_type = index % 2
		drop.auto_setup_on_ready = true
		drop.position = Vector2((index % 32 - 15.5) * 34, (1 if index % 64 < 32 else -1) * (194 + floori(index / 64.0) * 32))
		game.drops_root.add_child(drop)
	var history := PackedInt64Array()
	var times := PackedInt64Array()
	var calls := PackedInt64Array()
	var primitives := PackedInt64Array()
	var start_physics := Engine.get_physics_frames()
	var start_render := Engine.get_process_frames()
	var last := Time.get_ticks_usec()
	for frame in WARMUP + SAMPLES:
		player._stick.direction = Vector2.from_angle(frame * 0.03)
		while spawner.get_alive_count() < MOB_COUNT:
			spawner._spawn_one()
		if cadence:
			await physics_frame
		else:
			await process_frame
		var now := Time.get_ticks_usec()
		if trace:
			history.append(_snapshot(gm, player))
		elif frame >= WARMUP:
			times.append(now - last)
			calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		last = now
		if paused:
			push_error("Unexpected pause at %d" % frame)
			quit(1)
			return
	var drops := get_node_count_in_group("drops")
	var failed: bool = shots < 150 or gm.enemies_killed < 30 or drops < 100
	if trace:
		if cadence:
			print("STEPS ", JSON.stringify({"physics":Engine.get_physics_frames() - start_physics,
				"render":Engine.get_process_frames() - start_render, "history":history}))
		print("TRACE frames=%d hash=%d shots=%d kills=%d drops=%d hp=%d" % [
			history.size(), hash(history), shots, gm.enemies_killed, drops, player.current_hp])
		quit(int(failed))
		return
	times.sort()
	calls.sort()
	primitives.sort()
	var median := SAMPLES / 2
	var p95 := ceili(SAMPLES * 0.95) - 1
	var p99 := ceili(SAMPLES * 0.99) - 1
	print("ARENA %s frames=%d median_us=%d p95_us=%d p99_us=%d calls=%d primitives=%d shots=%d kills=%d drops=%d hp=%d" % [
		DisplayServer.get_name(), SAMPLES, times[median], times[p95], times[p99], calls[median],
		primitives[median], shots, gm.enemies_killed, drops, player.current_hp])
	quit(int(failed))


# 将每个物理步中会影响战斗和拾取的状态按场景顺序纳入对照，不把节点实例编号写进摘要。
func _snapshot(gm, player) -> int:
	var values := [player.global_position, player.current_hp, shots, gm.enemies_killed,
			player.attribute_system.combat_rng.state, gm.loot_motion.state, gm.current_materials, gm.current_xp]
	for foe in get_nodes_in_group("enemies"):
		values.append_array([foe.enemy_data.id, foe.global_position, foe.current_hp])
	for pickup in get_nodes_in_group("drops"):
		values.append_array([pickup.global_position, pickup.drop_type, pickup.value])
	for attack in get_nodes_in_group("player_attacks"):
		values.append_array([attack.weapon.id, attack.global_position, attack.direction])
		if "distance_traveled" in attack:
			values.append_array([attack.distance_traveled, attack.pierce_remaining,
					attack.bounce_remaining, attack._hit_targets.size()])
	return hash(values)
