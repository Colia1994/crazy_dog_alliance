extends SceneTree

const Driver := preload("res://tests/reaction_input.gd")
var failures := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		if failures < 5:
			push_error(why)
		failures += 1


func _initialize() -> void:
	var slow := Driver.new(218, "react")
	var slip := Driver.new(218, "slip")
	var replay := Driver.new(218, "slip")
	var other := Driver.new(9741, "react")
	var stress := Driver.new(218, "stress")
	var stress_decisions := 0
	var changed := 0
	var different := 0
	var decisions := 0
	var duration := 0
	var prev := Vector2.ZERO
	var prev_slip := Vector2.ZERO
	var timeline: Array[Vector2] = []
	seed(412)
	var expected := randi()
	seed(412)
	for frame in 1800:
		var direction := Vector2.from_angle(frame * PI / 18).round()
		timeline.append(direction)
		var clean := slow.tick(direction)
		var noisy := slip.tick(direction)
		var alternative := other.tick(direction)
		stress.tick(direction)
		if stress.stats.decisions > stress_decisions:
			_check(frame - stress_decisions * Driver.SAMPLE in range(27, 36), "stress timing")
			stress_decisions += 1
		_check(noisy == replay.tick(direction) and slip.stats == replay.stats, "replay diverged")
		_check(slow.stats.decisions == slip.stats.decisions and slow.stats.delay_frames == slip.stats.delay_frames,
				"error RNG changed reaction timing")
		if clean != noisy: changed += 1
		if clean != alternative: different += 1
		if decisions != slow.stats.decisions:
			var observed := decisions * Driver.SAMPLE
			_check(frame - observed in range(14, 23), "response outside delay range")
			_check(clean == timeline[observed], "used current or stale direction")
			duration += frame - observed
			decisions += 1
		else:
			_check(clean == prev and noisy == prev_slip, "changed keys between decisions")
		if frame < Driver.MIN_DELAY:
			_check(clean == Vector2.ZERO and noisy == Vector2.ZERO, "moved before first response")
		prev = clean
		prev_slip = noisy
	_check(randi() == expected, "global random stream consumed")
	_check(different > 0 and decisions > 190 and duration == slow.stats.delay_frames, "timing counters")
	_check(slow.stats.errors == 0 and slip.stats.errors > 0 and changed > 0, "mistakes change input")
	_check(stress.stats.errors > 0 and stress_decisions > 190, "missing stress commands")
	print("Reaction checks failed: ", failures)
	quit(1 if failures else 0)
