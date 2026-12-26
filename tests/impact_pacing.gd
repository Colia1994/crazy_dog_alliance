# godot --headless --fixed-fps 60 --script res://tests/impact_pacing.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var camera = load("res://scripts/ui/impact_camera.gd").new()
	root.add_child(camera)
	var home: Vector2 = camera.offset
	var data := EnemyData.new()
	data.base_hp = 100
	for frame in [1.0 / 120, 1.0 / 60, 1.0 / 30, 0.06, 0.126]:
		var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
		root.add_child(enemy)
		enemy.setup(data, GameEnums.DangerLevel.D0)
		enemy._process(0.0)
		var body: Transform2D = enemy.transform
		enemy.take_weapon_hit(1, Vector2.RIGHT, 20, false, "fist")
		var flash: Color = enemy._art.modulate
		enemy._process(frame)
		_check(flash != Color.WHITE and enemy._art.modulate == flash, "missing first flash %f" % frame)
		_check(enemy._art.transform == enemy._hurt_pose and enemy.transform == body, "first pose %f" % frame)
		enemy._process(0.20)
		_check(enemy._hurt_left == 0 and enemy._art.modulate == Color.WHITE, "hurt release")
		enemy.free()

		camera.punch(Vector2.RIGHT, 3.0)
		var peak: Vector2 = camera.offset
		camera._process(frame)
		_check(peak != home and camera.offset == peak, "missing first camera frame %f" % frame)
		camera.punch(Vector2.UP, 3.0)
		_check(camera.offset == peak, "stacked shakes")
		camera._process(0.11)
		_check(camera.offset == home, "late recenter")
		camera._process(0.42)
		_check(not camera.is_processing(), "active after rest")

	var stick = load("res://scripts/ui/movement_stick.gd").new()
	root.add_child(stick)
	stick._begin(0, Vector2(150, 250))
	for i in 120:
		stick._drag(Vector2(250 + i, 250))
	_check(stick.direction == Vector2.RIGHT and stick.position.x == 329, "long swipe")
	stick._drag(stick.position)
	_check(stick.direction == Vector2.ZERO, "dead zone at new origin")
	stick._drag(stick.position + Vector2(-60, -60))
	_check(stick.direction.is_equal_approx(Vector2(-1, -1).normalized()), "instant reverse")
	stick._reset()
	stick._begin(1, Vector2(350, 250))
	_check(stick.direction == Vector2.ZERO, "stale input after retouch")
	print("Impact pacing failures: ", failures)
	quit(int(failures > 0))
