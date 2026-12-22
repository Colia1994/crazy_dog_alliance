# godot --headless --fixed-fps 60 --script res://tests/spark_fade.gd
extends SceneTree


class PolygonLog extends Logger:
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if "triangulation failed" in rationale or "triangulation failed" in code:
			errors += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var log_capture := PolygonLog.new()
	OS.add_logger(log_capture)
	var feedback = load("res://scripts/ui/hit_feedback.gd").new()
	root.add_child(feedback)
	for kill in [true, false]:
		for critical in [true, false]:
			for i in 8:
				feedback.hit(Vector2(100, 100), 1, kill, false, critical)
				var fade := 0.25 if kill or critical else 0.17
				feedback._process(fade * (1.0 - pow(0.1, i + 1)))
				feedback.set_process(false)
				await process_frame
				feedback._process(0.8)
	OS.remove_logger(log_capture)
	print("spark fade: 32 frames, triangulation errors: ", log_capture.errors)
	quit(0 if log_capture.errors == 0 else 1)
