# godot --headless --fixed-fps 60 --script res://tests/parcel_descent.gd
extends SceneTree

const Flight := preload("res://scripts/ui/parcel_descent.gd")
var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var flight := Flight.new()
	root.add_child(flight)
	for kind in 3:
		for wind in [-1.0, 0.0, 1.0]:
			flight.setup(kind, wind)
			_check(flight._parcel == Flight.Art.texture(kind), "same package before and after landing")
			_check(not flight.is_processing() and not flight.is_physics_processing(), "wave clock only")
			_check(flight._progress == 0.0 and flight._land == 0.0, "setup resets previous landing")
			flight.sample(0.35)
			var first := flight._case
			if wind != 0.0:
				_check(first.origin.x * wind > 0, "drift depends on wind")
			var y := first.origin.y
			for i in range(36, 87):
				flight.sample(i * 0.01)
				_check(flight._case.origin.y > y, "smooth descent")
				_check(flight._canopy.origin.y <= flight._case.origin.y - 65, "taut ropes")
				y = flight._case.origin.y
			_check(flight._case.is_equal_approx(Transform2D.IDENTITY), "wind settles at the landing marker")
			flight.sample(0.89)
			var foot := flight._case * Vector2(0, Flight.FOOT)
			_check(flight._case.y.y < 0.90 and is_equal_approx(foot.y, Flight.FOOT), "squash against roof")
			flight.sample(0.95)
			_check((flight._case * Vector2(0, Flight.FOOT)).y < Flight.FOOT - 3, "brief rebound")
			_check(flight._canopy.y.length() < 0.4, "canopy folds")
			flight.sample(1.0)
			_check(flight._case.is_equal_approx(Transform2D.IDENTITY), "handoff to stationary parcel")
			flight.sample(0.35)
			_check(flight._case == first, "scrubbing is independent of sampling order")
			flight.sample(1.5)
			_check(flight._progress == 1.0 and flight._case.is_equal_approx(Transform2D.IDENTITY),
					"a skipped frame still lands once at the marker")
	# Render callbacks may run on separate frames. Neither animation nor pause can advance wave time.
	for t in [0.0, 0.24, 0.38, 0.80, 0.86, 0.92, 1.0]:
		flight.sample(t)
		await process_frame
		_check(flight._progress == t, "time held by owner")
	flight.free()
	print("Parcel descent checks failed: ", failures)
	quit(int(failures > 0))
