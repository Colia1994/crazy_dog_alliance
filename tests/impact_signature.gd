# godot --headless --fixed-fps 60 --script res://tests/impact_signature.gd [-- cost]
extends SceneTree

const Feedback := preload("res://scripts/ui/hit_feedback.gd")
const Mixer := preload("res://scripts/audio/contact_mixer.gd")
const Cue := Mixer.Cue
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)


func _run() -> void:
	var fx := Feedback.new()
	var mix := Mixer.new()
	root.add_child(fx)
	root.add_child(mix)
	mix.set_volume(0.5)
	if "cost" in OS.get_cmdline_user_args():
		await _cost(fx)
	else:
		var speed := Engine.time_scale
		for fps in [30, 60, 120]:
			await _weight(fx, fps)
		await _saturation(fx)
		await _voices(mix)
		await _toys(fx, mix)
		_check(not paused and speed == Engine.time_scale, "feedback must not stall movement")
		print("Mixed impact checks failed: ", failed)
	mix.silence()
	OS.delay_msec(140) # Allow the dummy audio driver's final buffer to drain.
	await process_frame
	quit(int(failed > 0))


func _weight(fx, fps: int) -> void:
	fx.hit(Vector2.ZERO, 1, false, false, false, Vector2.RIGHT, "smg")
	fx.hit(Vector2(20, 0), 12, false, false, false, Vector2.UP, "hammer")
	fx.hit(Vector2(180, 0), 13, false, false, true, Vector2.LEFT, "pistol")
	fx.hit(Vector2(360, 0), 14, false, true)
	var lead = fx._impacts[0]
	var heavy = fx._impacts[1]
	var crit = fx._impacts[2]
	var hurt = fx._impacts[3]
	fx.set_process(false)
	await process_frame
	_check(lead.text == "13" and lead.size == 19 and lead.axis == Vector2.RIGHT,
			"group carries heavy emphasis without redirecting light spark")
	_check(heavy.axis == Vector2.UP and heavy.caption == lead, "heavy has its own direction")
	_check(heavy.spark_weight > crit.spark_weight and crit.spark_weight > lead.spark_weight,
			"separate heavy, critical and light shader profiles")
	for i in roundi(fps / 15.0):
		fx._process(1.0 / fps)
	for i in 72:
		fx.hit(Vector2((i % 12) * 72 - 396, 90 + floori(i / 12.0) * 32), 4, false, false,
				false, Vector2.DOWN, "smg")
	fx.set_process(false)
	await process_frame
	_check(heavy in fx._impacts and crit in fx._impacts and hurt in fx._impacts,
			"later light hits cannot evict fresh accents at %d Hz" % fps)
	_check(fx._impacts.size() == 32 and fx._flashes.visible_instance_count == 31, "bounded single batch")
	fx._process(0.08)
	for i in 32:
		fx.hit(Vector2((i % 8) * 95 - 320, -80 - floori(i / 8.0) * 40), 7, false, false)
	_check(heavy not in fx._impacts and crit not in fx._impacts and hurt in fx._impacts,
			"expired priority releases space but retains player hurt")
	fx._process(1.0)
	await process_frame
	_check(not fx.is_processing(), "no lingering feedback")


func _saturation(fx) -> void:
	for i in 32:
		fx.hit(Vector2((i % 8) * 80 - 360, floori(i / 8.0) * 50), 12, false, false,
				false, Vector2.LEFT, "hammer")
	for i in 40:
		fx.hit(Vector2(-340, 0), 2, false, false, false, Vector2.DOWN, "smg")
	fx.set_process(false)
	await process_frame
	var lead = fx._impacts.front()
	_check(lead.text == "92" and lead.axis == Vector2.LEFT, "clustered hits keep total and heavy direction")
	fx.hit(Vector2(460, 0), 8, false, true)
	_check(fx._impacts.size() == 32 and fx._impacts.back().text == "-8", "hurt can preempt even a heavy")
	fx._process(1.0)
	await process_frame


func _voices(mix) -> void:
	var voices := {}
	for burst in 4:
		mix._next_ms = 0
		for id in ItemData.STRIKERS:
			mix.request(id, false, false, false)
		await process_frame
		voices[hash(mix.stream.data)] = true
		_check(mix._last == Cue.FOLLOWUP, "one follow-up per burst")
	_check(voices.size() == 4, "four families audible across four simultaneous bursts")
	mix._next_ms = 0
	mix.request("pistol", true, false, false)
	await process_frame
	var light_crit := hash(mix.stream.data)
	var weighted := {}
	for order in 3:
		mix._next_ms = 0
		if order == 0:
			mix.request("hammer", true, false, false)
		else:
			mix.request("pistol" if order == 1 else "hammer", order == 1, false, false)
			mix.request("hammer" if order == 1 else "pistol", order != 1, false, false)
		await process_frame
		weighted[hash(mix.stream.data)] = true
		_check(mix._last == Cue.CRITICAL, "critical still wins")
	_check(weighted.size() == 1 and not weighted.has(light_crit), "heavy critical body in either order")
	var pcm: PackedByteArray = mix.stream.data
	var peak := 0
	for i in range(0, pcm.size(), 2):
		peak = maxi(peak, absi(pcm.decode_s16(i)))
	_check(peak * Mixer.GAINS[Cue.CRITICAL] / 32768.0 < 0.1 and pcm.decode_s16(0) == 0
			and pcm.decode_s16(pcm.size() - 2) == 0, "clean attack and controlled peak")
	mix.request("", false, false, true)
	mix.request("hammer", true, false, false)
	await process_frame
	_check(mix._last == Cue.HURT and mix.stream == mix._clips[Cue.HURT], "hurt remains exclusive")


func _toys(fx, mix) -> void:
	var ids := preload("res://scripts/economy/toy_box.gd").IDS
	var accents := [mix._clips[Cue.LIGHT], mix._accents[0], mix._clips[Cue.HEAVY]]
	var tints := {}
	for i in ids.size():
		mix._next_ms = 0
		mix.request(ids[i], false, false, false)
		fx.hit(Vector2(120 * i, 0), 3, false, false, false, Vector2.DOWN, ids[i])
		await process_frame
		var hit = fx._impacts.back()
		_check(mix.stream == accents[i] and hit.heavy == (i == 2), "toy contact " + ids[i])
		_check(not Feedback.ImpactStyle.is_heavy(ids[i]) and not ids[i] in ItemData.STRIKERS, "cosmetic only")
		tints[hit.spark] = true
	_check(tints.size() == 3, "distinct disc, ball and rope sparks")


# Replay against the unmodified version as well. Measure only CPU, no GPU or audio timing.
func _cost(fx) -> void:
	var times := PackedInt64Array()
	var bursts := PackedInt64Array()
	var retained := 0
	for frame in 648:
		var start := Time.get_ticks_usec()
		if frame % 12 == 0:
			fx.hit(Vector2(-500, 0), 25, false, false, false, Vector2.UP, "hammer")
			fx.hit(Vector2(500, 0), 21, false, false, true, Vector2.RIGHT, "pistol")
			for i in 96:
				fx.hit(Vector2((i % 8) * 16, floori((i % 32) / 8.0) * 16), 4, false, false,
						false, Vector2.LEFT, ItemData.STRIKERS[i % 4])
		await process_frame
		if frame >= 72:
			var us := Time.get_ticks_usec() - start
			times.append(us)
			if frame % 12 == 0:
				bursts.append(us)
				for hit in fx._impacts:
					if hit.age < fx.MERGE_TIME and (hit.heavy or hit.critical):
						retained += 1
	times.sort()
	bursts.sort()
	print("Mixed impacts 576 frames median_us=%d p95_us=%d burst_median_us=%d fresh_accents=%d/96" % [
			times[288], times[547], bursts[24], retained])
