# godot --headless --fixed-fps 60 --script res://tests/frame_pacing.gd
extends SceneTree

const Pacing := preload("res://scripts/core/frame_pacing.gd")
const Fx := preload("res://scripts/ui/hit_feedback.gd")
var failures := 0
var clock := 0
var pace := Pacing.new()


class Probe extends "res://scripts/ui/hit_feedback.gd":
	var times := PackedInt64Array()
	func _draw() -> void:
		var start := Time.get_ticks_usec()
		super()
		times.append(Time.get_ticks_usec() - start)


func _draw_cost(mode: int) -> void:
	var fx := Probe.new()
	root.add_child(fx)
	fx.pacing = pace
	Pacing.set_mode(mode)
	for i in 32:
		var at := Vector2(i % 8 * 90 - 310, floori(i / 8.0) * 75 - 105)
		fx.hit(at, 14, i == 27, i == 31, i == 28, Vector2.RIGHT, "hammer" if i == 29 else "smg", i == 30)
	fx.set_process(false)
	for frame in 680:
		fx.queue_redraw()
		await process_frame
	var samples := fx.times.slice(80)
	_check(samples.size() == 600, "sample count")
	var count := 0
	for note in fx._impacts:
		count += int(note.size > 0)
	_check(count == (11 if mode == Pacing.Mode.LIGHT else 32), "actual number count")
	_check(fx._flashes.visible_instance_count == 31, "all enemy sparks retained")
	samples.sort()
	print("Caption draw %d labels=%d sparks=%d median_us=%d p95_us=%d" % [mode, count,
			fx._flashes.visible_instance_count, samples[300], samples[569]])
	fx.free()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _advance(count: int, step: int) -> void:
	for _i in count:
		clock += step
		pace.sample(clock)


func _timing() -> void:
	pace.sample(clock)
	_advance(60, 16667)
	_check(pace.summary(19) == "第 19 波平均 60 帧/秒    超过 50 毫秒 0 帧", "wall clock sampling")
	_advance(1, 50000)
	_advance(1, 50001)
	_check(pace.stalls == 1, "count only gaps longer than 50 ms")
	_advance(1, 1200000)
	_check(not pace.compact(), "one long frame cannot force light mode")
	var before := pace.summary(19)
	pace.interrupt()
	_advance(1, 60000000)
	_check(before == pace.summary(19), "resuming after a minute cannot skew the mean")
	_advance(30, 33334)
	_check(not pace.compact(), "do not react to a short dip")
	_advance(30, 33334)
	_check(pace.compact(), "persistent slow motion triggers fewer light numbers")
	Pacing.set_mode(Pacing.Mode.FULL)
	_check(not pace.compact(), "manual full mode takes precedence")
	Pacing.set_mode(Pacing.Mode.AUTO)
	_advance(120, 16667)
	_check(pace.compact(), "do not oscillate on brief recovery")
	_advance(60, 16667)
	_check(not pace.compact(), "stable recovery restores detail")
	pace.reset()
	_check(pace.stalls == 0 and pace.frames == 0 and pace.elapsed_us == 0 and not pace.limited, "new wave starts clean")
	Pacing.set_mode(Pacing.Mode.LIGHT)
	_check(pace.compact(), "forced light mode works immediately")
	Pacing.set_mode(75)
	_check(pace.compact(), "bad option rejected")


func _numbers() -> void:
	var fx := Fx.new()
	root.add_child(fx)
	fx.pacing = pace
	for i in 20:
		fx.hit(Vector2(i % 10 * 72 - 320, floori(i / 10.0) * 72), 8.0, false, false)
	fx.hit(Vector2(-320,160), 8, true, false)
	fx.hit(Vector2(-220,160), 8, false, false, true)
	fx.hit(Vector2(-120,160), 8, false, false, false, Vector2.RIGHT, "hammer")
	fx.hit(Vector2(-20,160), 8, false, false, false, Vector2.RIGHT, "pistol", true)
	fx.hit(Vector2(80,160), 8, false, true)
	fx.set_process(false)
	await process_frame
	var shown := 0
	for i in fx._impacts.size():
		var item := fx._impacts[i]
		shown += int(item.size > 0)
		if i >= 20:
			_check(item.size > 0 and item.important, "preserve kill/crit/heavy/boss/player %d" % i)
	_check(shown == Fx.LIGHT_NUMBERS + 5 and fx._flashes.visible_instance_count == 24,
			"light mode reduces numbers only, every impact keeps its spark")
	var prior := fx._impacts[10]
	_check(prior.skipped and prior.size == 0, "a late light caption was skipped")
	fx.hit(prior.origin, 11, false, false, false, Vector2.UP, "hammer")
	fx.set_process(false)
	await process_frame
	_check(prior.text == "19" and not prior.skipped and prior.size > 0, "merging heavy hit restores the whole amount")
	fx._process(0.7)
	Pacing.set_mode(Pacing.Mode.FULL)
	for i in 20:
		fx.hit(Vector2(i % 10 * 72 - 320, floori(i / 10.0) * 72), 8.0, false, false)
	fx.set_process(false)
	await process_frame
	for item in fx._impacts:
		_check(item.size > 0 and not item.skipped, "full mode preserves every separate caption")
	fx.free()


func _run() -> void:
	var original := Pacing.get_mode()
	var args := OS.get_cmdline_user_args()
	if "cost" in args:
		var order := [Pacing.Mode.FULL, Pacing.Mode.LIGHT]
		if "reverse" in args:
			order.reverse()
		for mode in order:
			await _draw_cost(mode)
		Pacing.set_mode(original)
		quit(int(failures > 0))
		return
	Pacing.set_mode(Pacing.Mode.AUTO)
	_timing()
	await _numbers()
	Pacing.set_mode(original)
	var gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new("")
	gm.start_new_game(null, 0, 1, "fist")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	var sampler = game.wave_manager.frame_pacing
	_check(game._feedback.pacing == sampler, "frame monitor is shared with feedback")
	sampler.sample(0)
	sampler.sample(1000000)
	_check(game._build_pause_data().frame_summary == sampler.summary(1), "pause carries the current wave only")
	game.wave_manager._complete_wave()
	game._sweep.finish()
	_check(game._build_pause_data().frame_summary == sampler.summary(1), "shop still shows the wave just completed")
	paused = true
	paused = false
	_check(sampler._last == -1, "first frame after actual unpause excluded")
	game._start_wave(2)
	_check(sampler.frames == 0 and sampler._last == -1, "wave clears old timings")
	print("Frame pacing failures: ", failures)
	quit(int(failures > 0))
