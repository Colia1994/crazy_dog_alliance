# godot --headless --fixed-fps 60 --script res://tests/drop_idle_cost.gd
# Measure actual SceneTree dispatch. Calling drop._physics_process() directly bypasses sleep.
extends SceneTree

const COUNT := 256
const FRAMES := 600


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player = load("res://scenes/characters/player.tscn").instantiate()
	var scene = load("res://scenes/items/drop_item.tscn")
	root.add_child(player)
	player.set_physics_process(false)
	root.get_node("GameManager").loot_motion.seed = 218
	for i in COUNT:
		var drop = scene.instantiate()
		drop.auto_setup_on_ready = true
		drop.initial_type = i % 2
		drop.position = Vector2((i % 32 - 15.5) * 34, (1 if i % 64 < 32 else -1) * (190 + floori(i / 64.0) * 30))
		root.add_child(drop)
	var times := PackedInt64Array()
	var last := Time.get_ticks_usec()
	for frame in 90 + FRAMES:
		player.position.x = 360 * sin(frame * 0.015)
		await physics_frame
		var now := Time.get_ticks_usec()
		if frame >= 90:
			times.append(now - last)
		last = now
	times.sort()
	var drops := get_nodes_in_group("drops")
	var active := drops.filter(func(d): return d.is_physics_processing()).size()
	print("Idle drops=%d active=%d frames=%d headless frame us p50=%d p95=%d p99=%d" % [
		drops.size(), active, times.size(), times[300], times[569], times[593]])
	quit(int(drops.size() != COUNT))
