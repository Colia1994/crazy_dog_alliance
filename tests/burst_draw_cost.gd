# godot --headless --fixed-fps 60 --script res://tests/burst_draw_cost.gd
# 在真实绘制回调内重复提交 6 或 16 个扩散效果，计时只涵盖画布命令构造。
extends SceneTree

const KINDS := ["flamethrower", "rocket_launcher", "snowball", "gear_hound"]
const WARMUP := 12
const FRAMES := 120

var failures := 0
var burst
var phases := PackedFloat64Array()
var frame := 0
var samples := {6: [], 16: []}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		if failures < 5:
			push_error(reason)
		failures += 1


func _run() -> void:
	# 从实际出膛场景取得脚本，避免直接预载弹体引入循环依赖。
	var shot = load("res://scripts/core/weapon_manager.gd").DEFAULT_SHOT.instantiate()
	var effect = shot.get_script().Burst
	shot.free()
	for hz in [30, 60, 120]:
		var sample = effect.new()
		root.add_child(sample)
		var t := 0.0
		while t < 0.18:
			_check(not sample.is_queued_for_deletion() and is_equal_approx(sample.progress, t / 0.18), "phase")
			phases.append(sample.progress)
			_geometry(effect, sample.progress)
			sample._process(1.0 / hz)
			t += 1.0 / hz
		_check(sample.is_queued_for_deletion(), "retire at 180ms")
	burst = effect.new()
	root.add_child(burst)
	burst.set_process(false)
	burst.draw.connect(_measure)
	for attempt in WARMUP + FRAMES + 2:
		if frame >= WARMUP + FRAMES:
			break
		burst.queue_redraw()
		await process_frame
	if frame < WARMUP + FRAMES:
		push_error("Missing Burst draw callbacks")
		quit(1)
		return
	for n in samples:
		var times: Array = samples[n]
		times.sort()
		print("Burst x%d frames=%d median_us=%d p95_us=%d" % [
				n, times.size(), times[FRAMES / 2], times[ceili(FRAMES * 0.95) - 1]])
	print("Burst checks failed: ", failures)
	quit(int(failures > 0))


func _measure() -> void:
	for n in samples:
		var start := Time.get_ticks_usec()
		for i in n:
			burst.kind = KINDS[i % KINDS.size()]
			burst.radius = 76.0 if burst.kind == "rocket_launcher" else 42.0
			burst.progress = phases[(frame + i * 5) % phases.size()]
			burst._draw()
		var elapsed := Time.get_ticks_usec() - start
		if frame >= WARMUP:
			samples[n].append(elapsed)
	frame += 1


func _line(points: PackedVector2Array, i: int, a: Vector2, b: Vector2) -> void:
	_check(points[2 * i].distance_to(a) < 0.0001 and points[2 * i + 1].distance_to(b) < 0.0001,
			"line endpoints")


func _geometry(effect, t: float) -> void:
	# 用原来的逐线公式验证批绘后各端点，覆盖起始与接近消失的细部。
	var size := 1.0 - 0.67 * (1.0 - t) * (1.0 - t)
	var r := 42.0 * size
	var snow := Transform2D(0.27 * t, Vector2.ZERO).scaled(Vector2.ONE * r)
	var arms: PackedVector2Array = snow * effect._snow
	var branches: PackedVector2Array = snow * effect._forks
	_check(arms.size() == 12 and branches.size() == 24, "snow geometry")
	for i in 6:
		var axis := Vector2.from_angle(TAU * i / 6 + 0.27 * t)
		_line(arms, i, axis * r * 0.4, axis * r)
		for side in 2:
			var tilt := 0.65 if side else -0.65
			_line(branches, 2 * i + side, axis * r * 0.68, (axis * 0.68 + axis.rotated(tilt) * 0.25) * r)
	var gear := Transform2D(0.45 * t, Vector2.ZERO).scaled(Vector2.ONE * r)
	var teeth: PackedVector2Array = gear * effect._teeth
	var rays: PackedVector2Array = gear * effect._gear
	_check(teeth.size() == 16 and rays.size() == 16, "gear geometry")
	for i in 8:
		var axis := Vector2.from_angle(TAU * i / 8 + 0.45 * t)
		var tangent := axis.orthogonal() * 0.14 * r
		_line(teeth, i, axis * r * 0.7 - tangent, axis * r * 0.7 + tangent)
		_line(rays, i, axis * r * 0.7, axis * r)
	for n in [5, 8]:
		var radius := r if n == 5 else 76.0 * size
		var spoke := Transform2D(0.25 * t, Vector2.ZERO).scaled(Vector2.ONE * radius)
		var ticks: PackedVector2Array = spoke * (effect._fire if n == 5 else effect._rocket)
		_check(ticks.size() == 2 * n, "spoke geometry")
		for i in n:
			var axis := Vector2.from_angle(TAU * i / n + 0.25 * t)
			_line(ticks, i, axis * (radius * 0.66), axis * (radius * 0.86))
