extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player = load("res://scenes/characters/player.tscn").instantiate()
	root.add_child(player)
	var scene = load("res://scenes/items/drop_item.tscn")
	var drops := []
	for i in 256:
		var drop = scene.instantiate()
		drop.position = Vector2(250 + i, 150)
		root.add_child(drop)
		drop._bounce_time = 1.0
		drops.append(drop)
	var samples := []
	for j in 7:
		var start := Time.get_ticks_usec()
		for frame in 120:
			for drop in drops:
				drop._physics_process(1.0 / 60)
		samples.append((Time.get_ticks_usec() - start) / 120.0)
	samples.sort()
	print("256 drops median usec/frame: ", samples[3])
	player.set_pickup_radius(800)
	drops[0]._physics_process(0.016)
	if not drops[0]._attracted:
		quit(1)
		return
	player.free()
	drops[1]._physics_process(0.016)
	quit(0)
