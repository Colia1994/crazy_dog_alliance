# godot --headless --fixed-fps 60 --script res://tests/impact_stability.gd
extends SceneTree

const Feedback := preload("res://scripts/ui/hit_feedback.gd")
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failed += 1
		push_error(reason)


func _run() -> void:
	var fx := Feedback.new()
	root.add_child(fx)
	# Dense replay can also run on the baseline for CPU comparisons.
	if "cost" in OS.get_cmdline_user_args():
		await _cost(fx)
	else:
		for fps in [30, 60, 120]:
			await _cadence(fx, fps)
		await _edge(fx)
		await _crowd(fx)
		print("Impact stability failures: ", failed)
	quit(int(failed > 0))


func _cadence(fx, fps: int) -> void:
	fx.hit(Vector2.ZERO, 11, false, false, false, Vector2.UP, "knife")
	for i in roundi(fps / 15.0):
		fx._process(1.0 / fps)
	fx.hit(Vector2(14, 0), 12, false, false, false, Vector2.RIGHT, "hammer")
	fx.hit(Vector2(15, 0), 3, true, false, false, Vector2.RIGHT, "hammer")
	fx.hit(Vector2(15, 0), 17, false, false, true, Vector2.RIGHT, "hammer")
	fx.hit(Vector2(16, 0), 5, false, true)
	fx.set_process(false)
	await process_frame
	var lead = fx._impacts[0]
	var heavy = fx._impacts[1]
	var crit = fx._impacts[2]
	var hurt = fx._impacts[3]
	_check(fx._flashes.visible_instance_count == 3 and heavy.origin == Vector2(14, 0), "independent sparks")
	_check(lead.text == "26" and heavy.caption == lead and heavy.kind == fx.Kind.KILL, "sum and finisher")
	_check(crit.text == "17!" and hurt.text == "-5", "preserve crit and incoming labels")
	_check(absf(lead.pos.y - crit.pos.y) >= 25 and absf(crit.pos.y - hurt.pos.y) >= 25, "separate rows")
	var before: Vector2 = crit.pos
	for i in roundi(fps / 30.0):
		fx._process(1.0 / fps)
	fx.hit(Vector2.ZERO, 9, false, false, false, Vector2.UP, "knife")
	fx.set_process(false)
	await process_frame
	_check(lead.text == "26" and fx._impacts.back().text == "9", "fixed merge window")
	_check(crit.pos.distance_to(before) < 15, "no jump when the next volley arrives")
	fx._process(0.8)
	await process_frame
	_check(fx._impacts.is_empty() and not fx.is_processing(), "effects settle")


func _edge(fx) -> void:
	var p := Vector2(0, ArenaBorder.FIELD.position.y + 8)
	fx.hit(p, 10, false, false)
	fx.hit(p, 25, false, false, true)
	fx.hit(p, 4, false, true)
	fx.set_process(false)
	await process_frame
	var prev := p.y
	for data in fx._impacts:
		_check(data.pos.y - prev >= 25, "top edge rows stay inside play area")
		prev = data.pos.y
	fx._process(0.9)
	await process_frame


func _crowd(fx) -> void:
	fx.hit(Vector2.ZERO, 8, false, true)
	for i in 31:
		fx.hit(Vector2((i % 8) * 14, floori(i / 8.0) * 14), i + 1, false, false)
	fx.set_process(false)
	await process_frame
	var sum := 0
	var captions := 0
	for data in fx._impacts:
		if data.kind != fx.Kind.PLAYER and not data.caption:
			sum += int(data.text)
			captions += 1
	_check(fx._flashes.visible_instance_count == 31 and captions <= 6, "thin captions without dropping sparks")
	_check(sum == 496, "all normal damage represented")
	for i in 96:
		fx.hit(Vector2((i % 8) * 14, floori(i / 8.0) * 14), 8, false, false, true)
	fx.set_process(false)
	await process_frame
	_check(fx._impacts.size() == fx.LIMIT and fx._impacts[0].text == "-8", "priority under saturation")
	fx._process(1.0)
	fx.hit(Vector2.ZERO, 4, false, false)
	fx.hit(Vector2(140, 0), 5, false, false)
	fx.set_process(false)
	await process_frame
	_check(fx._impacts[0].text == "4" and fx._impacts[1].text == "5" and fx._impacts[1].size > 0, "sparse hits stay independent")


func _cost(fx) -> void:
	var samples := PackedInt64Array()
	var burst := PackedInt64Array()
	for frame in 648:
		var start := Time.get_ticks_usec()
		if frame % 36 == 0:
			for i in 32:
				fx.hit(Vector2((i % 8) * 14, floori(i / 8.0) * 14), i + 3, i % 5 == 0, false, i % 3 == 0)
		await process_frame
		if frame >= 72:
			var us := Time.get_ticks_usec() - start
			samples.append(us)
			if frame % 36 == 0:
				burst.append(us)
	samples.sort()
	burst.sort()
	print("Dense damage 32 hits 576 frames median_us=%d p95_us=%d burst_median_us=%d" % [
			samples[288], samples[547], burst[8]])
