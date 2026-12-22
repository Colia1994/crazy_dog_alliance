extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP floor_cost requires a graphics window")
		quit()
		return
	var pixels := []
	var costs := []
	for cached in [false, true]:
		var floor_node: Node2D = ArenaBorder.new()
		if cached:
			floor_node = floor_node.cached_floor()
		floor_node.position = Vector2(640,360)
		root.add_child(floor_node)
		for frame in 12:
			await RenderingServer.frame_post_draw
		var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var primitives := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("cached=", cached, " draw calls=", calls," primitives=", primitives)
		costs.append(calls)
		var screenshot := root.get_texture().get_image()
		pixels.append(screenshot.get_data())
		floor_node.queue_free()
		await process_frame
	await process_frame
	print("identical floor pixels: ", pixels[0] == pixels[1])
	quit(int(pixels[0] != pixels[1] or costs[1] <= 0 or costs[0] <= costs[1]))
