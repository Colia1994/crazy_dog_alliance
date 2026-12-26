# godot --headless --fixed-fps 60 --script res://tests/paw_ground.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/characters/player.tscn")
	var roster := CharacterSystem.new()
	root.add_child(roster)
	for id in ["xiaoxue", "one_armed", "dachshund"]:
		root.get_node("GameManager").current_character = roster.get_character_by_id(id)
		var player = scene.instantiate()
		root.add_child(player)
		var rng: int = player.attribute_system.combat_rng.state
		for fps in [30, 60, 120]:
			_traverse(player, fps, Vector2.ZERO, 200.0)
			_traverse(player, fps, ArenaBorder.POOLS[0], 200.0)
			_traverse(player, fps, ArenaBorder.POOLS[0], 56.0)
		_traverse(player, 60, Vector2.ZERO, 520.0)
		_traverse(player, 60, ArenaBorder.POOLS[0], 520.0)
		_shore(player)
		_check(rng == player.attribute_system.combat_rng.state, id + " no combat rolls")
		await _wall(player)
		player.free()
	print("Paw ground checks failed: ", failures)
	quit(int(failures > 0))


func _traverse(player, fps: int, center: Vector2, speed: float) -> void:
	var wet := center != Vector2.ZERO
	var dt := 1.0 / fps
	var count := 0
	var peak := 0
	var previous := Vector2.ZERO
	var source: Array = player._ripples if wet else player._prints
	# 以直线冲刺压测印记上限，水面上的行程限定在水洼宽度以内。
	var runs := 1 if speed > 500 else 6
	var frames := 24 if wet and speed > 500 else fps
	player.position = center - Vector2(speed * frames * dt / (2 * runs), 20)
	for i in frames:
		# 短距离折返，脚印应停留在天台上的原落点。
		var motion := Vector2.RIGHT * speed * (1 if (runs * i / frames) % 2 == 0 else -1)
		player.position += motion * dt
		player._animate(dt, motion)
		peak = maxi(peak, source.size())
		_check(player._prints.size() <= 5 and player._ripples.size() <= 3, "bounded trail")
		_check(player._prints.is_empty() if wet else player._ripples.is_empty(), "surface")
		if source.is_empty():
			continue
		var last = source.back()
		var point := Vector2(last.x, last.y)
		if is_equal_approx(last.z if wet else last.w, player.PRINT_LIFETIME):
			count += 1
			var foot: int = player._runner.landed_paw
			_check(foot in [0, 2], "hind paw touchdown")
			var sole: Vector2 = player.position + player._runner.paws[foot] + Vector2(0, 4)
			_check(sole.is_equal_approx(point), "print and ripple at sole")
			previous = point
		else:
			_check(previous.is_equal_approx(point), "mark stays fixed during motion")
	_check(count > 0, "footfalls at %d px/s, %d fps" % [speed, fps])
	if speed > 500:
		_check(peak == (3 if wet else 5), "high speed exercises the bound")
	for i in fps / 2:
		player._animate(dt, Vector2.ZERO)
		_check(player._runner.landed_paw == -1, "no contact on braking")
	_check(player._prints.is_empty() and player._ripples.is_empty(), "marks fade at rest")


func _shore(player) -> void:
	# 沿水洼上缘跑过，掌心在干地、掌垫已经碰到水时也应有涟漪。
	player.position = ArenaBorder.POOLS[0] - Vector2(145, 76)
	var crossed := false
	for i in 90:
		player.position.x += 3.0
		player._animate(1.0 / 60, Vector2.RIGHT * 180)
		var foot: int = player._runner.landed_paw
		if foot < 0:
			continue
		var paw: Vector2 = player.position + player._runner.paws[foot]
		var wet := ArenaBorder.on_water(paw + Vector2(0, 4), player.field)
		var fresh: bool = not player._ripples.is_empty() and is_equal_approx(
				player._ripples.back().z, player.PRINT_LIFETIME)
		_check(wet == fresh, "surface at water's edge")
		crossed = crossed or (wet and not ArenaBorder.on_water(paw, player.field))
	_check(crossed, "sole enters the water")
	for i in 30:
		player._animate(1.0 / 60, Vector2.ZERO)


func _wall(player) -> void:
	player.position = Vector2(player.field.end.x - 75, 0)
	player._stick.direction = Vector2.RIGHT
	var printed := false
	for i in Engine.physics_ticks_per_second:
		await physics_frame
		printed = printed or not player._prints.is_empty()
	_check(printed and player.position.x == player.field.end.x, "prints on approach")
	_check(player._prints.is_empty() and player._runner.landed_paw == -1, "pushing the edge adds no marks")
	player._stick.direction = Vector2.ZERO
