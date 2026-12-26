# godot --fixed-fps 60 --disable-vsync --audio-driver Dummy --script res://tests/frame_cost.gd
# Fixed simulation step, wall clock timings. This is a synthetic load, not a balance run.
extends SceneTree

const WARMUP := 120
const SAMPLES := 600
const MOB_COUNT := 63
const DROP_COUNT := 256

var shots := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if "phone" in OS.get_cmdline_user_args():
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
	for i in 6:
		wm.add_weapon(game.item_database.get_weapon_by_id("shotgun"), 2)
	if "followup" in OS.get_cmdline_user_args():
		for id in ["tracer_round", "wind_sock"]:
			game.shop_manager.owned_items.append(game.item_database.get_item_by_id(id))
		game._item_strikes.begin(12345, 19, wm.weapons, game.shop_manager.owned_items)
	wm.weapon_fired.connect(func(_slot): shots += 1)
	player.attribute_system.add_modifier("test", GameEnums.Attribute.ATTACK_SPEED, 100)
	player.attribute_system.add_modifier("test", GameEnums.Attribute.MAX_HP, 5000)
	# 可选高输出负载覆盖密集击杀和掉落生成。默认依旧使用原基准，便于跨版本对照。
	if "high-damage" in OS.get_cmdline_user_args():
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
	var times := PackedInt64Array()
	var calls := PackedInt64Array()
	var primitives := PackedInt64Array()
	var last := Time.get_ticks_usec()
	for frame in WARMUP + SAMPLES:
		player._stick.direction = Vector2.from_angle(frame * 0.03)
		while spawner.get_alive_count() < MOB_COUNT:
			spawner._spawn_one()
		await process_frame
		var now := Time.get_ticks_usec()
		if frame >= WARMUP:
			times.append(now - last)
			calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		last = now
		if paused:
			push_error("Unexpected pause at %d" % frame)
			quit(1)
			return
	times.sort()
	calls.sort()
	primitives.sort()
	var drops := get_node_count_in_group("drops")
	var median := SAMPLES / 2
	var p95 := ceili(SAMPLES * 0.95) - 1
	var p99 := ceili(SAMPLES * 0.99) - 1
	print("ARENA %s frames=%d median_us=%d p95_us=%d p99_us=%d calls=%d primitives=%d shots=%d kills=%d drops=%d hp=%d" % [
		DisplayServer.get_name(), SAMPLES, times[median], times[p95], times[p99], calls[median],
		primitives[median], shots, gm.enemies_killed, drops, player.current_hp])
	quit(int(shots < 150 or gm.enemies_killed < 30 or drops < 100))
