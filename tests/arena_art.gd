# godot --headless --fixed-fps 60 --script res://tests/arena_art.gd
extends SceneTree

var failures := 0
var draws := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var board := ArenaBorder.new()
	var player = load("res://scripts/core/player_controller.gd")
	var spawner = load("res://scripts/core/enemy_spawner.gd")
	var half := Vector2(player.ARENA_HALF_WIDTH, player.ARENA_HALF_HEIGHT)
	_check(board.FIELD == Rect2(-half, half * 2) and board.FIELD.size == Vector2(1200,640), "fixed player bounds")
	_check(half == Vector2(spawner.ARENA_HALF_WIDTH, spawner.ARENA_HALF_HEIGHT), "matches spawn area")
	board.draw.connect(func(): draws += 1)
	seed(3217)
	var expected := randi()
	seed(3217)
	root.add_child(board)
	for i in 3: await process_frame
	_check(board.z_index < -1, "floor behind ember seals")
	_check(board.transform == Transform2D.IDENTITY and board.get_child_count() == 0, "visual layer only")
	_check(not board.is_processing() and not board.is_physics_processing(), "no frame callbacks")
	_check(draws == 1, "initial draw")
	var light := board._light
	board.queue_redraw()
	for i in 6: await process_frame
	_check(draws == 2 and board._light == light, "one explicit redraw, reused light")
	_check(randi() == expected, "art leaves gameplay RNG untouched")
	print("Arena art checks failed: ", failures)
	quit(1 if failures else 0)
