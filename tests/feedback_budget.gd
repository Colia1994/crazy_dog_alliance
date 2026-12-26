# godot --headless --fixed-fps 60 --script res://tests/feedback_budget.gd [-- cost]
extends SceneTree

const Feedback := preload("res://scripts/ui/hit_feedback.gd")
const Pacing := preload("res://scripts/core/frame_pacing.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _grid(i: int) -> Vector2:
	return Vector2(i % 8 * 100 - 350, floori(i / 8.0) * 90 - 135)


func _edges(fx: Feedback) -> void:
	# Both labels touch the 60 px boundary. Reverse traversal keeps the oldest caption.
	fx.hit(Vector2(-60, 0), 3, false, false)
	fx.hit(Vector2(60, 0), 5, false, false)
	fx.hit(Vector2.ZERO, 7, false, false)
	fx.hit(Vector2(12, 0), 11, false, false)
	var lead := fx._impacts[0]
	_check(fx._impacts.size() == 3 and fx._impacts[2].caption == lead and lead.text == "21",
			"caption selection and inclusive merge radius")
	fx._process(0.10)
	fx.hit(Vector2(-160, 0), 13, false, false)
	fx._process(0.05)
	fx.hit(Vector2(-160, 0), 2, false, false)
	_check(fx._impacts.size() == 3 and lead.members == 0 and fx._impacts[2].text == "15",
			"expired secondary spark in the middle leaves later positions intact")
	fx._process(1.0)
	for i in Feedback.LIMIT:
		fx.hit(_grid(i), i + 1, false, true)
	fx.hit(Vector2(0, 250), 40, false, true)
	fx.hit(_grid(1), 6, false, true)
	_check(fx._impacts.size() == Feedback.LIMIT and fx._impacts[0].text == "-8"
			and fx._impacts.back().text == "-40", "oldest player hit replaced, next hit still merges")
	fx._process(1.0)


func _saturated(fx: Feedback, mode: int) -> void:
	Pacing.set_mode(mode)
	for i in Feedback.LIMIT:
		fx.hit(_grid(i), i + 1, false, i == 0, i == 2, Vector2.RIGHT, "hammer" if i == 1 else "pistol")
	fx.hit(Vector2(0, 250), 10, false, false)
	fx.hit(_grid(4) + Vector2(24, 0), 7, false, false)
	fx.hit(_grid(31), 9, true, false, false, Vector2.DOWN, "tug_rope")
	fx.trial_icon = Sprite2D.new()
	root.add_child(fx.trial_icon)
	fx.trial_icon.position = _grid(31) + Vector2(0, -22)
	fx.set_process(false)
	await process_frame
	var shown := 0
	for hit in fx._impacts:
		shown += int(hit.size > 0)
	var last := fx._impacts[30]
	_check(fx._impacts[0].text == "-1" and fx._impacts[1].heavy and fx._impacts[2].text == "3!",
			"hurt, heavy and critical survive replacement")
	_check(fx._impacts[3].origin == _grid(4) and fx._impacts[3].text == "12", "24 px light merge after eviction")
	_check(last.text == "41" and last.size == 22 and last.axis == Vector2.DOWN
			and last.spark == Color("ff8c72") and last.color == Feedback.PALETTE[Feedback.Kind.KILL],
			"finisher direction, tint and type after eviction")
	_check(last.slide != 0 and (last.pos.x >= fx._reserved.end.x or last.pos.x + last.width <= fx._reserved.position.x),
			"finisher clears the trial marker")
	_check(fx._flashes.visible_instance_count == 31 and shown == (32 if mode == Pacing.Mode.FULL else 10),
			"draw budget in mode %d" % mode)
	fx.trial_icon.free()
	fx._process(1.0)


func _digits(fx: Feedback) -> void:
	fx.hit(_grid(0), 1, false, false, true)
	fx.hit(_grid(1), 5, true, false, true)
	fx.set_process(false)
	await process_frame
	var crit := fx._impacts[0]
	var kill := fx._impacts[1]
	var narrow := crit.width
	_check(crit.size == 27 and kill.size == 30, "different initial critical sizes without player damage")
	fx._process(0.06)
	fx.hit(_grid(0), 1000, false, false, true)
	fx.hit(_grid(2), 6, false, true)
	fx.set_process(false)
	await process_frame
	var hurt := fx._impacts[2]
	_check(crit.text == "1001!" and crit.width > narrow and crit.size == 24 and kill.size == 27,
			"merged amount and size change together")
	_check(hurt.size == 28 and hurt.color == Feedback.PALETTE[Feedback.Kind.PLAYER], "player drawn on arrival")
	fx._process(0.40)
	await process_frame
	_check(hurt.size == 22 and hurt.color.a > 0 and hurt.color.a < 1 and kill.size == 24,
			"player and kill fade independently")
	for group in fx._numbers.values():
		_check(group.is_empty(), "no stale glyph groups after resizing")
	fx._process(1.0)


# Replay the same burst on the baseline. Report times separately from correctness checks.
func _cost(fx: Feedback) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 265
	var points := PackedVector2Array()
	for i in 96:
		points.append(Vector2(rng.randf_range(-477, 477), rng.randf_range(-277, 277)))
	var times := PackedInt64Array()
	for frame in 400:
		for i in Feedback.LIMIT:
			fx.hit(_grid(i), i + 1, false, false)
		var start := Time.get_ticks_usec()
		for i in points.size():
			fx.hit(points[i], i + 1, i % 7 == 0, i == 31, i % 9 == 3, Vector2.RIGHT,
					"rocket_launcher" if i % 5 == 0 else "pistol")
		if frame >= 40:
			times.append(Time.get_ticks_usec() - start)
		fx._process(1.0)
	times.sort()
	print("32 active + 96 hits, samples=360 median_us=%d p95_us=%d" % [times[180], times[341]])


func _run() -> void:
	var fx := Feedback.new()
	root.add_child(fx)
	fx.pacing = Pacing.new()
	if "cost" in OS.get_cmdline_user_args():
		_cost(fx)
	else:
		var original := Pacing.get_mode()
		_edges(fx)
		for mode in [Pacing.Mode.FULL, Pacing.Mode.LIGHT]:
			await _saturated(fx, mode)
			await _digits(fx)
		Pacing.set_mode(original)
		print("Feedback budget failures: ", failures)
	quit(int(failures > 0))
