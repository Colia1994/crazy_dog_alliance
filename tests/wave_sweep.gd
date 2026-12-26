# godot --headless --fixed-fps 60 --script res://tests/wave_sweep.gd
extends SceneTree

var DropType
var gm
var game
var failures := 0
var completed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _start(id: String) -> void:
	var roster := CharacterSystem.new()
	root.add_child(roster)
	gm.start_new_game(roster.get_character_by_id(id), 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	roster.queue_free()
	game = current_scene
	game._sweep.finished.connect(func(): completed += 1)
	game.spawner.set_physics_process(false)
	game.player.weapon_manager.set_physics_process(false)


func _drop(at: Vector2, kind: int, value: int) -> Area2D:
	var drop = load("res://scenes/items/drop_item.tscn").instantiate()
	drop.field = game.player.field
	drop.position = at
	drop.initial_type = kind
	drop.initial_value = value
	drop.auto_setup_on_ready = true
	game.drops_root.add_child(drop)
	return drop


func _run() -> void:
	root.size = Vector2i(844, 390)
	gm = root.get_node("GameManager")
	await _start("well_rounded")
	DropType = load("res://scripts/core/drop_item.gd").DropType
	await _sweep()
	await _empty()
	await _start("brawler")
	await _crowd()
	print("Wave sweep checks failed: ", failures)
	quit(int(failures > 0))


func _sweep() -> void:
	var actor: CharacterBody2D = game.player
	actor.position = Vector2(-1080, 600)
	for i in 6: await process_frame
	var from := actor.position
	var zoom: Vector2 = game.camera.zoom
	var drop := _drop(Vector2(1030, -520), DropType.MATERIAL, 17)
	_drop(Vector2(300, -281), DropType.XP, 8)
	_drop(Vector2.ZERO, DropType.TREAT, 80)
	_drop(Vector2.ZERO, DropType.BISCUIT, 50)
	# 已休眠的远处掉落也要起飞。同帧已捡起的材料不能再出现。
	for i in 28: await process_frame
	_check(not drop.is_physics_processing(), "remote coin sleeps before recall")
	var origin := drop.global_position
	_drop(Vector2.ZERO, DropType.MATERIAL, 3).force_collect()
	game.spawner._spawn_one()
	var sweep = game._sweep
	game.wave_manager._advance(100.0)
	_check(paused and sweep.visible and gm.current_state == GameEnums.GameState.WAVE_END, "battle freezes")
	_check(not game.level_up_ui.visible and not game.shop_ui.visible, "no panel over pickup")
	_check(game.spawner.get_alive_count() == 0 and sweep._retiring.size() == 1, "retreat leaves no hitbox")
	_check(sweep._flights.size() == 2 and sweep._flights[0].origin == origin, "actual unclaimed positions")
	_check(gm.current_materials == 28 and gm.current_level == 2, "17 recovered + 3 picked + 8 harvesting")
	_check(sweep._total == Vector2i(17, 8) and sweep._paid == Vector2i.ZERO, "only eligible pickups")
	_check(sweep._bonus.visible and sweep._bonus.text == "收获 +8", "harvesting shown separately")
	game.wave_manager._complete_wave()
	game._toggle_pause()
	Input.action_press("move_right")
	for i in 6: await process_frame
	_check(game.camera.zoom == zoom and not game.pause_menu.visible, "beat before pullback")
	for i in 41: await process_frame
	_check(sweep._retiring.is_empty() and game.camera.zoom.x < zoom.x, "clear, then full roof")
	_check(actor.position == from and gm.enemies_killed == 0, "no movement or unearned kills")
	Input.action_release("move_right")
	for screen in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(844, 390)]:
		root.size = screen
		for i in 3: await process_frame
		var rect := root.get_visible_rect().grow_side(SIDE_TOP, -78)
		_check(rect.encloses(root.canvas_transform * actor.field), "all drops on screen %s" % screen)
	for i in 45: await process_frame
	_check(sweep.visible and sweep._paid == sweep._total and not game.level_up_ui.visible,
		"final totals readable before upgrade")
	for i in 16: await process_frame
	sweep.finish()
	_check(completed == 1 and not sweep.visible and not sweep.is_processing(), "one handoff, no idle ticks")
	_check(game.camera.zoom == zoom and gm.current_materials == 28, "camera restored without double credit")
	_check(game.level_up_ui.visible and not game.shop_ui.visible, "pickup XP first")
	game.level_up_ui._option_buttons[0].pressed.emit()
	for i in 18: await process_frame
	_check(game.shop_ui.visible and game.hud._materials == 28, "shop after upgrade")


func _empty() -> void:
	game.shop_ui._next_wave_button.pressed.emit()
	game.wave_manager._complete_wave()
	for i in 22: await process_frame
	_check(game._sweep.visible and not game._sweep._rewards.visible, "short hold with no fake rewards")
	for i in 38: await process_frame
	_check(completed == 2 and game.shop_ui.visible, "empty field finishes sooner")


func _crowd() -> void:
	var zoom: Vector2 = game.camera.zoom
	for i in 400:
		var p := Vector2(-575 + i % 20 * 60, -295 + i / 20 * 31)
		_drop(p, i % 2, 1)
	game.wave_manager._complete_wave()
	var sweep = game._sweep
	_check(not sweep._bonus.visible, "no harvesting for brawler")
	_check(sweep._flights.size() <= sweep.LIMIT and sweep._total == Vector2i(200,200), "bounded trails, exact sums")
	for i in 99: await process_frame
	_check(sweep._paid == sweep._total and gm.current_materials == 200, "all bundles collected")
	_check(game.camera.zoom == zoom and not sweep._skyline, "no zoom on compact field")
	for i in 21: await process_frame
	_check(completed == 3 and game.level_up_ui.visible, "no skipped choices from large batches")
