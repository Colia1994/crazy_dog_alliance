extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/follow_map.gd
const WINDOWS := [Vector2i(844, 390), Vector2i(1280, 720), Vector2i(1024, 768)]
var failures := 0
var draws := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(str(root.size) + " " + message)


func _run() -> void:
	root.size = WINDOWS[0]
	await _test_map("well_rounded", Rect2(-1080, -600, 2160, 1200))
	await _test_map("brawler", Rect2(-600, -320, 1200, 640))
	print("Follow map checks failed: ", failures)
	quit(int(failures > 0))


func _test_map(id: String, field: Rect2) -> void:
	root.get_node("GameManager").go_to_character_select()
	await scene_changed
	current_scene.set_run_seed(218)
	current_scene._buttons_by_id[id].pressed.emit()
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	var game = current_scene
	root.focus_exited.disconnect(game._on_focus_lost)
	game.spawner.set_physics_process(false)
	game.player.weapon_manager.set_physics_process(false)
	var camera = game.camera
	var compact := id == "brawler"
	var arena := game.get_node("Arena")
	var board := arena.get_node("ArenaBorder") as ArenaBorder
	_check(board.field == field and game.player.field == field and camera.field == field
			and game.spawner.field == field, "one field across the scene")
	arena.remove_child(board)
	board.draw.connect(func(): draws += 1)
	var floor_sprite := board.cached_floor()
	arena.add_child(floor_sprite)
	Input.action_press("move_right")
	for i in 32: await physics_frame
	Input.action_release("move_right")
	if not compact:
		_check(camera.position.x > 0 and camera.position.x < game.player.position.x, "gentle follow")
	else:
		_check(camera.position == Vector2.ZERO and not camera.is_physics_processing(), "fixed compact camera")
	for dim in WINDOWS:
		root.size = dim
		for i in 4: await process_frame
		var draw_count := draws
		var screen := root.get_visible_rect().grow_side(SIDE_TOP, -78)
		var pause_button: Rect2 = game.hud._pause.get_global_rect()
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			game.player.position = corner * field.end
			for i in 4: await process_frame
			var view: Rect2 = camera.play_area()
			var actor: Sprite2D = game.player.get_node("Sprite2D")
			_check(screen.encloses(actor.get_global_transform_with_canvas() * actor.get_rect()), "dog clear of HUD at edge")
			_check(view.encloses(field.grow(31)) == compact, "only compact field fully visible")
			_check(game.hud._pause.get_global_rect() == pause_button, "controls never scroll")
			_check((floor_sprite.get_global_transform_with_canvas() * floor_sprite.get_rect()).encloses(screen.grow(3)),
					"cache also covers the far edges with room for screen shake")
			if not compact:
				_check(camera.position.sign() == corner, "follow both axes")
				_check(field.grow(ArenaBorder.VIEW_MARGIN + 0.1).encloses(view), "follow stops at the fence")
			_check_trees(game, view)
		_check(draws == draw_count, "no floor redraw while following")
	var before: Rect2 = camera.play_area()
	camera.punch(Vector2.RIGHT, 3.0, true)
	_check(camera.play_area() == before, "shake cannot affect spawn bounds")
	game._feedback.hit(game.player.position, 2, false, true)
	for i in 2: await process_frame
	var number = game._feedback._impacts.back()
	_check(absf(number.pos.x + number.width * 0.5 - game.player.position.x) < 8, "damage follows the player")
	game._on_wave_timer_updated(game._tree_roll.remaining)
	var tree = game._snack_tree
	_check(tree.field == field, "tree inherits field")
	var origin: Vector2 = tree.position
	tree.take_damage(tree.current_hp)
	await process_frame
	var drop = get_first_node_in_group("drops")
	_check(drop.field == field and drop.position.distance_to(origin) < 8, "tree loot stays at the tree")


func _check_trees(game, view: Rect2) -> void:
	var tree_script := load("res://scripts/core/snack_tree.gd")
	var tree = tree_script.new()
	tree.field = game.player.field
	game.drops_root.add_child(tree)
	for key in range(1, 33):
		tree.setup(tree_script.plan(key, 1, 24), game.player.position)
		_check(tree.position.distance_to(game.player.position) >= 170, "no free tree at the corner")
		_check(view.grow(-38).has_point(tree.position), "whole tree in camera")
		_check(tree.field.grow(-67).has_point(tree.position), "edge reflection keeps tree inside")
	tree.free()
