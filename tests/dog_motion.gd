# godot --headless --fixed-fps 60 --script res://tests/dog_motion.gd
extends SceneTree

const Motion := preload("res://scripts/utils/dog_motion.gd")
const SAMPLES := 240

var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		if failures < 6:
			push_error(message)
		failures += 1


func _check_cycle(id: String, moving: bool, period: float, other_cycles: Dictionary) -> void:
	var frames: Array[Transform2D] = []
	var first := Motion.pose(id, 0.0, moving)
	var animated := false
	for i in SAMPLES:
		var t := period * i / SAMPLES
		var pose := Motion.pose(id, t, moving)
		var span := pose.get_scale()
		_check(pose.is_finite() and absf(pose.origin.x) <= 0.07 and absf(pose.origin.y) <= 0.07
				and absf(pose.get_rotation()) <= 0.16 and span.x >= 0.91 and span.x <= 1.09
				and span.y >= 0.91 and span.y <= 1.09, id + " motion bounds")
		_check(pose.is_equal_approx(Motion.pose(id, t + period, moving)), id + " loop")
		if first.origin.distance_to(pose.origin) > 0.015:
			animated = true
		frames.append(pose)
	_check(animated, id + " lacks movement")
	# Compare equal phases. A different playback speed alone should not distinguish two dogs.
	for other in other_cycles:
		var difference := 0.0
		for i in SAMPLES:
			var a := frames[i]
			var b: Transform2D = other_cycles[other][i]
			difference += a.origin.distance_to(b.origin) + 0.5 * a.x.distance_to(b.x)
		_check(difference / SAMPLES > 0.015, id + " too similar to " + other)
	other_cycles[id] = frames
	# Compare both displacement and velocity on either side of the loop seam.
	var before := frames.back() as Transform2D
	var after := frames[1]
	for point in [Vector2.ZERO, Vector2(0.3, -0.4), Vector2(-0.3, 0.4)]:
		var enter: Vector2 = first * point - before * point
		var exit: Vector2 = after * point - first * point
		_check(enter.length() < 0.005 and enter.distance_to(exit) < 0.001, id + " seam")


func _check_clock(id: String, moving: bool) -> void:
	for fps in [30, 60, 144]:
		var time := 0.0
		for frame in 3 * fps:
			time += 1.0 / fps
			var pose := Motion.pose(id, time, moving)
			if (frame + 1) % (fps / 6) == 0:
				var exact: float = (frame + 1.0) / fps
				_check(pose.is_equal_approx(Motion.pose(id, exact, moving)), id + " depends on frame rate")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var roster := CharacterSystem.new()
	root.add_child(roster)
	var dogs := roster.get_all_characters()
	_check(dogs.size() == 11 and Motion.TIMING.size() == dogs.size(), "all 11 dogs")
	seed(837)
	var expected := randi()
	seed(837)
	var idle := {}
	var running := {}
	for dog in dogs:
		var id := dog.id
		_check(Motion.TIMING.has(id), "missing " + id)
		if not Motion.TIMING.has(id):
			continue
		var timing: Vector3 = Motion.TIMING[id]
		_check_cycle(id, false, timing.x, idle)
		_check_cycle(id, true, timing.y, running)
		_check_clock(id, false)
		_check_clock(id, true)
		_check(not Motion.blink(id, 0.0) and Motion.blink(id, timing.z + 0.05)
				and not Motion.blink(id, timing.z + 0.2) and Motion.blink(id, timing.z + 2 * timing.x + 0.05),
				id + " blink timing")
		_check(not Motion.pose(id, 0.37).is_equal_approx(Motion.pose(id, 0.37, true)), id + " stride")
	_check(randi() == expected, "motion consumed a gameplay random number")
	_check(Motion.pose("", 2.0) == Transform2D.IDENTITY and not Motion.blink("", 2.0), "unknown dog")
	print("Dog motion: %d cycles, %d failure(s)" % [idle.size() + running.size(), failures])
	quit(int(failures > 0))
