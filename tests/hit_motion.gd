# godot --headless --fixed-fps 60 --script res://tests/hit_motion.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _spawn(kind := EnemyData.EnemyType.BASIC):
	var data := EnemyData.new()
	data.enemy_type = kind
	data.base_hp = 1000
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	if kind == EnemyData.EnemyType.ELITE:
		data.id = "elite_ram"
		enemy.set_script(load("res://scripts/core/elite_enemy.gd"))
	root.add_child(enemy)
	enemy.setup(data, GameEnums.DangerLevel.D0)
	enemy._process(0.0)
	return enemy


func _run() -> void:
	var scale := Engine.time_scale
	for axis in [Vector2.RIGHT, Vector2.UP, Vector2(-1, 1).normalized()]:
		_direction(axis)
	_repeated_hits()
	_encounters()
	_check(Engine.time_scale == scale and not paused, "no global hit stop")
	print("Hit motion failures: ", failures)
	quit(int(failures > 0))


func _direction(axis: Vector2) -> void:
	var enemy = _spawn()
	var sprite: Sprite2D = enemy._art
	var base := sprite.scale
	var body: Transform2D = enemy.transform
	var shape: Node2D = enemy.get_node("HurtboxArea/CollisionShape2D")
	var hitbox := shape.global_transform
	enemy.take_weapon_hit(1, axis * 3, 85, false, "fist")
	enemy._process(0.01)
	var held := sprite.transform
	_check(held.basis_xform(axis / base).length() < 0.91, "compress along force")
	_check(held.basis_xform(axis.orthogonal() / base).length() > 1.04, "expand across force")
	_check(held.origin.dot(axis) > 2.0 and sprite.modulate.b > 1.0, "flash and recoil")
	enemy._process(0.01)
	_check(sprite.transform == held and enemy._action_time == 0.0, "brief hold")
	_check(enemy.transform == body and shape.global_transform == hitbox
			and enemy.knockback_velocity.is_equal_approx(axis * 85.0), "real knockback unchanged")
	enemy._process(0.072)
	var idle = _spawn()
	idle._process(0.068) # The same motion clock after the 24 ms hold.
	var rebound: Vector2 = sprite.position - idle._art.position
	_check(sprite.modulate == Color.WHITE and rebound.dot(axis) < 0.0, "flash ends before rebound")
	idle.free()
	enemy._process(0.24)
	_check(is_equal_approx(enemy._action_time, 0.308) and enemy._hurt_left == 0.0
			and sprite.scale.is_equal_approx(base), "large frame consumes only 24 ms of action time")
	enemy.free()


func _repeated_hits() -> void:
	var enemy = _spawn()
	var sprite: Sprite2D = enemy._art
	enemy.take_weapon_hit(1, Vector2.LEFT, 0, false, "smg")
	enemy._process(0.01)
	var light := absf(sprite.position.x)
	enemy.take_weapon_hit(1, Vector2.RIGHT, 0, true, "hammer")
	enemy._process(0.01)
	var heavy := sprite.transform
	enemy.take_weapon_hit(1, Vector2.LEFT, 0, false, "smg")
	enemy._process(0.02)
	_check(heavy.origin.x > light and heavy == sprite.transform, "stronger pose wins this volley")
	enemy._process(0.01)
	_check(is_equal_approx(enemy._action_time, 0.006), "upgrading never extends hold beyond 44 ms")
	_check(enemy.impact_source == "smg" and not enemy.impact_critical
			and enemy.impact_direction == Vector2.LEFT, "combat metadata still reflects latest shot")
	var clear_frames := 0
	for frame in 60:
		enemy.take_weapon_hit(1, Vector2.RIGHT, 0, false, "smg")
		enemy._process(1.0 / 60.0)
		if sprite.modulate == Color.WHITE:
			clear_frames += 1
	_check(clear_frames >= 36 and enemy._action_time > 0.75, "continuous hits never hold flash or pose")
	_check(enemy.current_hp == 937, "visual suppression never discards damage")
	enemy._process(0.30)
	_check(sprite.modulate == Color.WHITE and sprite.position.x == 0.0, "fully settled")
	enemy.free()


func _encounters() -> void:
	var player := Node2D.new()
	root.add_child(player)
	player.position = Vector2(230, 10)
	var previous := 5.0
	for kind in [EnemyData.EnemyType.BASIC, EnemyData.EnemyType.ELITE, EnemyData.EnemyType.BOSS]:
		var enemy = _spawn(kind)
		enemy.target = player
		enemy.take_weapon_hit(2, Vector2.RIGHT, 220, false, "hammer")
		enemy._process(0.03)
		var offset: float = enemy._art.position.x
		_check(offset > 0.0 and offset < previous, "larger enemies react less")
		previous = offset
		if kind == EnemyData.EnemyType.BOSS:
			enemy._phase = enemy.BossPhase.WINDUP
			enemy._phase_time = 0.5
			enemy._physics_process(0.02)
			_check(is_equal_approx(enemy._phase_time, 0.48) and enemy.knockback_velocity == Vector2.ZERO,
					"windup and knockback immunity stay intact")
		enemy.free()
	player.free()
