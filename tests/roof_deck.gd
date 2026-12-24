# godot --headless --fixed-fps 60 --script res://tests/roof_deck.gd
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
	var camera := Camera2D.new()
	root.add_child(camera)
	for compact in [false, true]:
		var board := ArenaBorder.new()
		board.field = ArenaBorder.field_for(compact)
		board.draw.connect(func(): draws += 1)
		var floor_sprite := board.cached_floor()
		root.add_child(floor_sprite)
		for screen in [Vector2i(844, 390), Vector2i(1280, 720), Vector2i(1024, 768)]:
			root.size = screen
			var view := root.get_visible_rect().size
			camera.zoom = Vector2.ONE * minf((view.y - 78.0) / 712.0, view.x / 1312.0)
			floor_sprite._resize()
			seed(132)
			var expected := randi()
			seed(132)
			await process_frame
			await process_frame
			var settled := draws
			camera.position = Vector2.ZERO if compact else Vector2(270, 120)
			for frame in 4:
				await process_frame
			_check(settled > 0 and draws == settled, "floor must not repaint while following")
			_check(randi() == expected, "city must not disturb wave rolls")
			_check(board.get_child_count() == 0 and not board.is_processing(), "scenery is inert")
			var size: Vector2 = floor_sprite.surface.size
			var extent := size * floor_sprite.scale
			var needed := board.field if compact else board.field.grow(60)
			_check(Rect2(-extent / 2, extent).encloses(needed), "deck covers the pullback")
			_check(size.x * size.y <= (view.x + 12) * (view.y - 66), "same one-screen texture budget")
		floor_sprite.queue_free()
		await process_frame
	print("Roof deck checks failed: ", failures)
	quit(int(failures > 0))
