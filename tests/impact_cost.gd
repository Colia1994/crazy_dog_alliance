# godot --fixed-fps 60 --disable-vsync --audio-driver Dummy --script res://tests/impact_cost.gd
# Standalone effect cost. Headless runs measure CPU work only, without drawing the frame.
extends SceneTree

const SOURCES := ["rocket_launcher", "tesla_coil", "sword", "frost_bell"]
const WARMUP := 72
const SAMPLES := 288


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var feedback = load("res://scripts/ui/hit_feedback.gd").new()
	feedback.position = Vector2(640, 360)
	root.add_child(feedback)
	var times := PackedInt64Array()
	var calls := PackedInt64Array()
	var last := Time.get_ticks_usec()
	# 命中、击杀、暴击各类交叉，32 个目标同时受击，动画和数字完整播完再发下一轮。
	for frame in WARMUP + SAMPLES:
		if frame % 36 == 0:
			for i in 32:
				var at := Vector2(130 + 144 * (i % 8), 120 + 160 * floori(i / 8.0))
				feedback.hit(at, 17 + i, i % 2 == 0, false, i % 4 < 2,
						Vector2.from_angle(i), SOURCES[i % 4])
			if feedback._impacts.size() != 32:
				push_error("Missing impacts")
				quit(1)
				return
		await process_frame
		var now := Time.get_ticks_usec()
		if frame >= WARMUP:
			times.append(now - last)
			calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		last = now
	times.sort()
	calls.sort()
	var p95 := ceili(SAMPLES * 0.95) - 1
	print("32 impacts %s frames=%d median_us=%d p95_us=%d calls_median=%d calls_p95=%d calls_max=%d" % [
		DisplayServer.get_name(), SAMPLES, times[SAMPLES / 2], times[p95], calls[SAMPLES / 2], calls[p95], calls[-1]])
	quit()
