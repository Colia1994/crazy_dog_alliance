# godot --fixed-fps 60 --audio-driver Dummy --script res://tests/hit_sparks.gd
extends SceneTree

const Feedback := preload("res://scripts/ui/hit_feedback.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(240, 128)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var fx := Feedback.new()
	view.add_child(fx)
	fx.hit(Vector2.ZERO, 5, false, false, false, Vector2.LEFT, "smg")
	fx._process(0.044)
	fx.hit(Vector2.ZERO, 9, false, false, false, Vector2(0, -3), "hammer")
	var hit := fx._impacts[0]
	_check(hit.heavy and hit.axis == Vector2.UP and hit.spark_start == hit.age, "heavy replaces light")
	fx._process(0.01)
	fx.hit(Vector2.ZERO, 3, false, false, false, Vector2.LEFT, "knife")
	_check(hit.axis == Vector2.UP and hit.spark_start < hit.age, "ordinary hit cannot retrigger heavy")
	fx.hit(Vector2.ONE, 6, true, false, false, Vector2.RIGHT, "snowball")
	_check(hit.kind == fx.Kind.KILL and hit.spark_start == hit.age and hit.axis == Vector2.RIGHT,
			"finisher refreshes sparks in its own direction")
	_check(hit.spark == fx._spark_color("snow_claw") and hit.text == "23", "source palette and sum")
	fx._process(0.03)
	fx.hit(Vector2.ZERO, 1, false, false, false, Vector2.LEFT, "smg")
	_check(fx._impacts.size() == 2 and hit.text == "23", "spark refresh does not extend merging")
	fx._process(1.0)

	fx.hit(Vector2(60, 80), 12, false, false, false, Vector2.RIGHT, "hammer")
	fx.hit(Vector2(180, 80), 12, false, false, false, Vector2.LEFT, "knife")
	fx._process(0.055)
	fx.set_process(false)
	await process_frame
	_check(fx._impacts[0].size > fx._impacts[1].size, "heavier number at contact")
	_check(fx._flashes.visible_instance_count == 2 and fx.get_child_count() == 1, "one shared mesh")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var pixels := view.get_texture().get_image()
		# Sample at the height of contact, below the numbers, in both directions.
		for x in [60, 180]:
			var front := 0.0
			var back := 0.0
			for i in range(10, 39):
				var dx := i if x == 60 else -i
				for y in range(74, 86):
					front += pixels.get_pixel(x + dx, y).a
					back += pixels.get_pixel(x - dx, y).a
			_check(front > back + 1.0, "sparks follow strike at x=%d" % x)
	fx._process(0.101)
	await process_frame
	_check(fx._flashes.visible_instance_count == 1, "rapid-fire sparks finish first")
	_check(fx._impacts[0].pos.x + fx._impacts[0].width * 0.5 > 75, "heavy number follows strike")
	fx._process(1.0)
	fx.hit(Vector2.ZERO, 4, false, true)
	for i in 80:
		fx.hit(Vector2(i * 18, 0), 3, true, false, false, Vector2.RIGHT, "rocket_launcher")
	_check(fx._impacts.size() == 32 and fx._impacts[0].kind == fx.Kind.PLAYER, "player priority")
	fx._process(1.0)
	await process_frame
	_check(fx._flashes.visible_instance_count == 0 and not fx.is_processing(), "settled")
	print("Directional spark failures: ", failures)
	quit(int(failures > 0))
