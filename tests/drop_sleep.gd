# Run with --fixed-fps 30, 60 or 120. Exercise SceneTree's real wake and pickup order.
extends SceneTree

var failures := 0
var collected: Array[int] = []
var scene: PackedScene


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _step() -> void:
	await process_frame
	await create_timer(0.0).timeout


func _drop(pos: Vector2, value: int):
	var drop = scene.instantiate()
	drop.position = pos
	drop.auto_setup_on_ready = true
	drop.initial_type = value % 2
	drop.initial_value = value
	root.add_child(drop)
	drop._bounce_time = drop.BOUNCE_DURATION
	drop.collected.connect(func(_type, amount): collected.append(amount))
	return drop


func _run() -> void:
	scene = load("res://scenes/items/drop_item.tscn")
	var player = load("res://scenes/characters/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var first = _drop(Vector2(324, 128), 1)
	var second = _drop(Vector2(384, 128), 2)
	var far = _drop(Vector2(-512, 128), 3)
	var rng_state: int = root.get_node("GameManager").loot_motion.state
	await _step()
	_check(not first.is_processing() and not second.is_processing() and not far.is_processing(), "distant drops sleep")

	paused = true
	player.position = Vector2(264, 128)
	await _step()
	_check(not first._attracted and not first.is_processing(), "pause leaves drops asleep")
	paused = false
	await _step()
	var step: float = first.ATTRACT_SPEED * root.get_process_delta_time()
	_check(first._attracted and is_equal_approx(first.position.x, 324 - step), "wake on exact radius this frame")
	_check(not second._attracted and not far.is_processing(), "only nearby cells wake")
	player.set_pickup_radius(120)
	await _step()
	var travel: float = second.ATTRACT_SPEED * root.get_process_delta_time()
	_check(second._attracted and is_equal_approx(second.position.x, 384 - travel), "radius increase without movement")
	player.set_pickup_radius(0)
	await _step()
	travel += second.ATTRACT_SPEED * root.get_process_delta_time()
	_check(is_equal_approx(second.position.x, 384 - travel), "attraction stays latched")
	_check(root.get_node("GameManager").loot_motion.state == rng_state, "no extra random draws")

	var waves = load("res://scripts/core/wave_manager.gd").new()
	root.add_child(waves)
	waves._collect_remaining_drops()
	waves._collect_remaining_drops()
	_check(collected == [1, 2, 3], "wave-end credit in tree order, once per drop")
	await _step()
	_check(get_node_count_in_group("drops") == 0, "wave-end cleanup")

	var contact = _drop(Vector2(-240, -64), 4)
	await _step()
	_check(not contact.is_processing(), "new wave can park drops")
	player.position = Vector2(-224, -64)
	for frame in 4:
		await physics_frame
	_check(collected == [1, 2, 3, 4], "body contact still collects outside 8px with zero magnet radius")
	print("Drop sleep failures: ", failures)
	quit(int(failures > 0))
