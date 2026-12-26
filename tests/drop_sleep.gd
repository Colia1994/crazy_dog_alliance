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
	await physics_frame
	await create_timer(0.0, true, true).timeout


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
	_check(not first.is_physics_processing() and not second.is_physics_processing() and not far.is_physics_processing(), "distant drops sleep")

	paused = true
	player.position = Vector2(264, 128)
	await _step()
	_check(not first._attracted and not first.is_physics_processing(), "pause leaves drops asleep")
	paused = false
	await _step()
	var step: float = first.ATTRACT_SPEED * root.get_physics_process_delta_time()
	_check(first._attracted and is_equal_approx(first.position.x, 324 - step), "wake on exact radius this frame")
	_check(not second._attracted and not far.is_physics_processing(), "only nearby cells wake")
	player.set_pickup_radius(120)
	await _step()
	var travel: float = second.ATTRACT_SPEED * root.get_physics_process_delta_time()
	_check(second._attracted and is_equal_approx(second.position.x, 384 - travel), "radius increase without movement")
	player.set_pickup_radius(0)
	await _step()
	travel += second.ATTRACT_SPEED * root.get_physics_process_delta_time()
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
	_check(not contact.is_physics_processing(), "new wave can park drops")
	player.position = Vector2(-224, -64)
	for frame in 4:
		await physics_frame
	_check(collected == [1, 2, 3, 4], "body contact still collects outside 8px with zero magnet radius")
	await _dense_grid(player, waves)
	await _turn_at_cell_edge(player)
	print("Drop sleep failures: ", failures)
	quit(int(failures > 0))


func _dense_grid(player, waves) -> void:
	player.position = Vector2(520, 320)
	player.set_pickup_radius(60)
	var drops := []
	for y in range(-4, 4):
		for x in range(-7, 7):
			drops.append(_drop(Vector2(x, y) * 64 + Vector2(32, 32), drops.size() + 5))
	# 同一格两件，拾取与回收顺序应仍由场景树决定。
	drops.append(_drop(Vector2(-32, -32), drops.size() + 5))
	await _step()
	var grid = player.get_node("RestingDrops")
	_check(grid.cells.size() == 112, "all dense cells parked")
	# 同一帧内只做格子唤醒对照，避免被磁吸或接触提前收走。
	for probe in [Vector3(64, 64, 60), Vector3(65, 64, 64), Vector3(-63, -64, 60),
			Vector3(-384, 192, 120), Vector3(320, -192, 0), Vector3(0, 0, 800), Vector3(-32, -32, 60)]:
		player.position = Vector2(probe.x, probe.y)
		player.set_pickup_radius(probe.z)
		grid._refresh()
		var first: Vector2 = ((player.position - Vector2.ONE * maxf(8, probe.z)) / 64).floor()
		var last: Vector2 = ((player.position + Vector2.ONE * maxf(8, probe.z)) / 64).floor()
		for item in drops:
			var cell: Vector2 = (item.position / 64).floor()
			var inside := cell.x >= first.x and cell.x <= last.x and cell.y >= first.y and cell.y <= last.y
			_check(item.is_physics_processing() == inside, "only covered cells wake for %s" % probe)
	await _step()
	_check(collected.slice(4) == [53, 117], "both items in the same cell collected in tree order")
	waves._collect_remaining_drops()
	waves._collect_remaining_drops()
	await _step()
	collected.sort()
	_check(collected == range(1, 118) and grid.cells.is_empty(), "all sleeping and active rewards credited once")


# 拾取圈只越过 128 这条格线一个物理步。急转不能只唤醒 127 而跳过 128。
func _turn_at_cell_edge(player) -> void:
	player.position = Vector2.ZERO
	player.set_pickup_radius(60)
	var left = _drop(Vector2(127, 0), 118)
	var right = _drop(Vector2(128, 0), 119)
	var outside = _drop(Vector2(129, 0), 120)
	await _step()
	_check(not left.is_physics_processing() and not right.is_physics_processing(), "both cells asleep")
	player.position.x = 65
	player.set_physics_process(true)
	player._stick.direction = Vector2.RIGHT
	await _step()
	_check(player.position.x > 68 and player.position.x < 69, "cross grid boundary")
	_check(left._attracted and right._attracted, "pick up in the crossing step, before the wave can end")
	_check(not outside._attracted, "waking the next cell must not increase magnet range")
	player._stick.direction = Vector2.LEFT
	await _step()
	_check(player.position.x < 67 and left._attracted and right._attracted, "both cells latch on one step")
	player._stick.direction = Vector2.ZERO
	for step in 12:
		await _step()
	# 两件也能在同一物理步触发 body_entered，碰撞回调顺序由引擎决定。
	var crossed := collected.slice(117)
	crossed.sort()
	_check(crossed == [118, 119], "pick up both without duplicates")
	outside.force_collect()
	_check(collected.back() == 120 and collected.size() == 120, "only wave sweep picks up item 120")
