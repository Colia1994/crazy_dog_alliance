# godot --headless --fixed-fps 60 --script res://tests/canine_rig.gd
extends SceneTree

const Runner := preload("res://scripts/ui/dog_runner.gd")
const Body := preload("res://scripts/utils/canine_body.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	for id: String in Runner.SHAPE:
		var runner := Runner.new()
		var head := Sprite2D.new()
		runner.setup(id, head)
		root.add_child(runner)
		root.add_child(head)
		_check_art(runner, id)
		_check_motion(runner, id)
		_check_turn(runner, id)
		_check_curve(runner, id)
		runner.free()
		head.free()
	_check(Runner._recent_parts.size() == 2, "bounded runner cache")
	print("Canine rig checks: %d dogs, %d failures" % [Runner.SHAPE.size(), failures])
	quit(int(failures > 0))


func _check_art(runner: Runner, id: String) -> void:
	var body := runner._body
	var atlas: Texture2D = body.body.atlas
	var pixels := atlas.get_image()
	_check(pixels.has_mipmaps() and pixels.get_data_size() <= 512*1024, id + " compact mipmapped atlas")
	_check(body.has_all(Body.REGIONS.keys()), id + " complete body")
	for key in Body.REGIONS:
		var part: AtlasTexture = body[key]
		var region := Rect2i(part.region)
		var ink := pixels.get_region(region).get_used_rect()
		var frame := Rect2i(Vector2i.ONE, region.size - Vector2i(2, 2))
		_check(part.atlas == atlas and ink.has_area() and frame.encloses(ink),
				"%s %s isolated atlas region %s" % [id, key, ink])
	var preview := Runner.new()
	var head := Sprite2D.new()
	preview.setup(id, head, true)
	_check(preview._body.body.atlas == atlas and preview._parts.tail == runner._parts.tail,
			id + " reuse body and tail in weapon preview")
	preview.free()
	head.free()


func _check_motion(runner: Runner, id: String) -> void:
	var step := 1.0/60
	for direction in [Vector2.RIGHT, Vector2.LEFT]:
		for i in 16:
			runner.advance(step, direction * 200, 1, 0)
		var foot := Vector2(0, 10)
		var knee := runner._joint(Vector2.ZERO, foot, true, 1.0)
		var elbow := runner._joint(Vector2.ZERO, foot, false, 1.0)
		_check(direction.dot(knee) > 2 and direction.dot(elbow) < -2, id + " knee and elbow bend opposite ways")
		var reach := runner._joint(Vector2.ZERO, Vector2(0, 20), false, 1.0)
		_check(is_zero_approx(reach.x), id + " foreleg unfolds at reach")
	for direction in [Vector2.UP, Vector2.DOWN]:
		for i in 16:
			runner.advance(step, direction * 200, 1, 0)
		var lowest := 0.0
		var highest := INF
		for i in 60:
			runner.advance(step, direction * 200, 1, 0)
			for n in 4:
				var paw := runner.paws[n]
				lowest = maxf(lowest, paw.y)
				highest = minf(highest, paw.y)
		_check(lowest < 24 and highest > -5 and lowest - highest > 9,
				"%s vertical paw arc [%.1f, %.1f]" % [id, highest, lowest])


func _check_turn(runner: Runner, id: String) -> void:
	var step := 1.0/60
	for side in [-1.0, 1.0]:
		for i in 12:
			runner.advance(step, Vector2.UP * 200, 1, 0)
		_check(runner._view == "back", id + " back before diagonal turn")
		for i in 16:
			runner.advance(step, Vector2(side, -1).normalized() * 200, 1, 0)
		_check(runner._head.flip_h == (side < 0) and runner._head.texture in [runner._parts.away, runner._parts.away_blink],
				id + " faces diagonally away")
		for i in 10:
			runner.advance(step, Vector2(side, -0.38).normalized() * 200, 1, 0)
			_check(runner._away, id + " stays turned through small direction changes")
		for i in 10:
			runner.advance(step, Vector2(side, 0.35).normalized() * 200, 1, 0)
		_check(not runner._away and runner._view == "side", id + " looks forward again")


func _check_curve(runner: Runner, id: String) -> void:
	# 连续转弯每帧角度很小，也该有稳定的重心变化。用同一秒的转向量对比帧率。
	for fps: int in [30, 60, 120]:
		var dt := 1.0 / fps
		for turn: float in [-1.0, 1.0]:
			for i in fps / 2:
				runner.advance(dt, Vector2.RIGHT * 200, 1, 0)
			for i in fps / 2:
				var dir := Vector2.from_angle(turn * PI * (i + 1) * dt)
				runner.advance(dt, dir * 200, 1, 0)
			var lean: float = runner._bank * turn
			_check(lean > 0.18 and lean < 0.36, "%s bank %.2f @%d" % [id, lean, fps])
			for i in fps / 2:
				runner.advance(dt, Vector2(0, turn) * 200, 1, 0)
			_check(is_zero_approx(runner._bank), id + " straightens after curve")
			runner.advance(dt, Vector2(0, -turn) * 200, 1, 0)
			_check(is_zero_approx(runner._bank), id + " pivots without sideways kick")
