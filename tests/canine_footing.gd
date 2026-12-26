# godot --headless --fixed-fps 60 --script res://tests/canine_footing.gd
extends SceneTree

const Runner := preload("res://scripts/ui/dog_runner.gd")
var failures := 0
var contacts := 0
var worst := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	for id: String in Runner.SHAPE:
		var rig := Runner.new()
		var face := Sprite2D.new()
		rig.setup(id, face)
		root.add_child(rig)
		root.add_child(face)
		for fps: int in [30, 60, 120]:
			for route in ["arc", "throttle", "reverse", "attack"]:
				_travel(rig, fps, route)
			_stand(rig, fps)
		_angles(rig)
		rig.free()
		face.free()
	print("Canine footing: %d pairs, worst slip %.6f, %d failures" % [contacts, worst, failures])
	quit(int(failures > 0))


# 比较同一条腿连续承重时的世界坐标。计数下限防止缩短支撑时间掩盖打滑。
func _travel(rig: Runner, fps: int, route: String) -> void:
	var dt := 1.0 / fps
	var pace := 1.0
	var pairs := 0
	var slip := 0.0
	var jump := 0.0
	var head_step := 0.0
	var label := "%s %s @%d" % [rig._id, route, fps]
	for i in range(-fps / 2, 3 * fps):
		var t := maxf(0.0, i * dt)
		var velocity := Vector2.RIGHT * 203
		match route:
			"arc":
				velocity = velocity.rotated(t * PI)
			"throttle":
				velocity = Vector2.RIGHT * (125.0 + 85.0 * sin(t * 5.0))
			"reverse":
				if int(t * 4) % 2:
					velocity = -velocity
			"attack":
				var interval := fps / 5
				if i >= 0:
					velocity = Vector2.from_angle(int(3 * t) * 2.58) * (210 if i % (2 * interval) < interval else 0)
					if (i + 1) % interval == 0:
						rig.strike(Vector2.from_angle(1.7 * i / interval))
		pace = move_toward(pace, minf(1.0, velocity.length() / 165.0), 10.0 * dt)
		var old := rig.paws.duplicate()
		var support := rig._support
		var head := rig._head.position
		rig.advance(dt, velocity, pace, 0.0)
		if i < 0:
			continue
		head_step = maxf(head_step, head.distance_to(rig._head.position))
		if rig.landed_paw >= 0:
			_check(velocity != Vector2.ZERO and rig.landed_paw in [0, 2] and
					(rig._support & (1 << rig.landed_paw)) != 0, label + " touchdown")
		for leg in 4:
			jump = maxf(jump, old[leg].distance_to(rig.paws[leg]))
			if support & rig._support & (1 << leg):
				pairs += 1
				slip = maxf(slip, old[leg].distance_to(rig.paws[leg] + dt * velocity))
	contacts += pairs
	worst = maxf(worst, slip)
	_check(pairs > fps / 2 and slip < 0.01, "%s %d contacts, %.4f slip" % [label, pairs, slip])
	_check(head_step < 360 * dt and jump < 565 * dt, "%s head %.2f paw %.2f" % [label, head_step, jump])


func _stand(rig: Runner, fps: int) -> void:
	var dt := 1.0 / fps
	for i in fps / 3:
		rig.advance(dt, Vector2.UP * 200, 1, 0)
	for i in fps / 4:
		rig.advance(dt, Vector2.ZERO, 0, 0)
	var stopped := rig.cycle
	var label := "%s rest @%d" % [rig._id, fps]
	for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.LEFT]:
		rig.strike(direction)
		var leg := rig.striking_paw
		if direction.x != 0:
			_check(leg == (1 if direction.x < 0 else 3), label + " visible wrist")
		for i in fps / 4:
			rig.advance(dt, Vector2.ZERO, 0, 0)
			_check((rig._support & 0b0101) != 0, label + " keeps a hind paw planted")
			_check(rig.cycle == stopped and rig.landed_paw < 0, label + " no running or prints")
			if rig._strike_left > 0.0:
				_check((rig._support & (1 << leg)) == 0, label + " striking paw released")
		_check(rig.heading.is_equal_approx(direction), label + " face target")
	rig.strike(Vector2.LEFT)
	for i in ceili(0.12 * fps):
		rig.advance(dt, Vector2.RIGHT * 200, 1, 0)
	_check(rig.heading.is_equal_approx(Vector2.RIGHT) and rig.striking_paw == 1,
			label + " follow stick while keeping the original wrist")


func _angles(rig: Runner) -> void:
	for angle: float in [0.0, 0.72, 0.43, 0.14]:
		for i in 8:
			rig.advance(1.0 / 60, Vector2.from_angle(angle) * 180, 1, 0)
		var part := "quarter" if angle > 0.4 else "side"
		if DogMotion.blink(rig._id, rig._clock):
			part += "_blink"
		elif DogMotion.sniffing(rig._clock, true, rig._id):
			part += "_sniff"
		_check(rig._head.texture == rig._parts[part],
				rig._id + " continuous change of face at %.2f" % angle)
	_check(rig._parts.side != rig._parts.quarter, rig._id + " distinct face angles")
