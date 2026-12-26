# godot --headless --fixed-fps 60 --script res://tests/canine_stride.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var gm := root.get_node("GameManager")
	var roster := CharacterSystem.new()
	root.add_child(roster)
	var scene: PackedScene = load("res://scenes/characters/player.tscn")
	for dog in roster.get_all_characters():
		gm.current_character = dog
		var player = scene.instantiate()
		root.add_child(player)
		_gait(player, dog.id)
		_turn_and_stop(player, dog.id)
		_traction(player, dog.id)
		player.free()
	print("Canine stride checks failed: ", failures)
	quit(1 if failures else 0)


func _gait(player, id: String) -> void:
	var rig = player._runner
	for i in 18:
		player._animate(1.0 / 60.0, Vector2.RIGHT * 65)
	_check(is_zero_approx(rig._gallop) and rig._stride < 0.65 * rig._shape.z, id + " short trot")
	_check(is_equal_approx(rig._lift[0], rig._lift[3]) and is_equal_approx(rig._lift[1], rig._lift[2]),
			id + " paired diagonal trot")
	for i in 18:
		player._animate(1.0 / 60.0, Vector2.RIGHT * 200)
	var dt: float = rig._shape.z / 200.0 / 100.0
	var planted := [false, false, false, false]
	var firsts := []
	var span := Vector2(INF, -INF)
	var flight := 0
	# 从腾空相位跟踪一个完整步幅，验证前爪接地、后爪蹬地的先后次序。
	rig.cycle = 0.55
	for i in 100:
		player._animate(dt, Vector2.RIGHT * 200)
		var feet := 0
		for leg in 4:
			var contact := is_zero_approx(rig._lift[leg])
			feet += int(contact)
			if contact and not planted[leg]:
				firsts.append(leg)
			planted[leg] = contact
		if feet == 0:
			flight += 1
		var length: float = rig._chest.x - rig._hip.x
		span.x = minf(span.x, length)
		span.y = maxf(span.y, length)
		if rig.landed_paw >= 0:
			_check(planted[rig.landed_paw], id + " print follows planted paw")
	_check(firsts == [1, 3, 0, 2] and flight >= 15, id + " four-beat gallop and flight")
	_check(span.y - span.x > 7.0, id + " visible extension")
	_check(is_equal_approx(rig.cycle, 0.55), id + " one stride per travel distance")


func _turn_and_stop(player, id: String) -> void:
	var rig = player._runner
	var step := 1.0 / 60
	player._animate(step, Vector2.UP * 200)
	_check(rig._nose.y < rig.heading.y and rig._bank < 0, id + " head leads on turns")
	player._animate(step, Vector2.ZERO)
	_check(rig._brake > 0.5, id + " brake")
	var stop: float = rig.cycle
	for i in 40:
		player._animate(step, Vector2.ZERO)
	_check(rig.heading.is_equal_approx(rig._nose) and is_zero_approx(rig._bank), id + " settles mid-turn")
	_check(rig.cycle == stop and player._prints.is_empty() and is_zero_approx(rig._brake), id + " end of wave")
	for i in 10:
		player._animate(step, Vector2.LEFT * 200)
	for i in 24:
		player._animate(step, Vector2.ZERO)
	_check(rig.heading.is_equal_approx(Vector2.LEFT) and rig._head.flip_h, id + " rests facing left")
	for i in 25:
		player._animate(step, Vector2.DOWN * 200)
		if i > 5:
			_check(rig._tail_tip().y > rig._hip.y, id + " front view keeps the tail below the ears")
	_check(player.transform == Transform2D.IDENTITY and player.weapon_manager.transform == Transform2D.IDENTITY,
			id + " no root motion")


func _traction(player, id: String) -> void:
	var rig = player._runner
	# 模拟固定速度的慢跑、斜跑、竖直跑。接地期身体前移的距离应被脚掌抵消。
	for fps in [30, 60, 120]:
		var dt: float = 1.0 / fps
		for motion: Vector2 in [Vector2.RIGHT * 65, Vector2(120, -160), Vector2.DOWN * 200]:
			for frame in fps:
				player._animate(dt, motion)
			if motion.x == 65:
				_check(player._pace < 0.5, id + " low stick pressure has a light stride")
			var contacts := 0
			var slip := 0.0
			for frame in fps:
				var feet: PackedVector2Array = rig.paws.duplicate()
				var lift: PackedFloat32Array = rig._lift.duplicate()
				player._animate(dt, motion)
				for leg in 4:
					if is_zero_approx(lift[leg]) and is_zero_approx(rig._lift[leg]):
						contacts += 1
						slip = maxf(slip, (rig.paws[leg] + motion * dt).distance_to(feet[leg]))
			_check(contacts > 0 and slip < 0.01, "%s foot slip %s @%d %.3f" % [id, motion, fps, slip])
		for frame in fps / 2:
			player._animate(dt, Vector2.RIGHT * 200)
		player._animate(dt, Vector2.LEFT * 200)
		_check(rig._head.flip_h and rig._view == "side" and rig._pivot > 0.0, id + " reverse without spinning")
		for frame in fps / 2:
			player._animate(dt, Vector2.ZERO)
		_check(is_zero_approx(rig._pivot) and is_zero_approx(rig._brake), id + " pivot settles")
		for frame in fps / 2:
			player._animate(dt, Vector2.UP * 200)
		for frame in fps:
			# 轻微摇杆抖动不应来回切换背面和侧脸。
			player._animate(dt, Vector2(0.63, -0.77 + 0.015 * (1 if frame % 2 else -1)).normalized() * 200)
			_check(rig._view == "back", id + " vertical view deadband")
