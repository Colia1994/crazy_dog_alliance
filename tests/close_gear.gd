extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/close_gear.gd
# The real weapon scene overlaps both the enemy body and two child areas.
var failures := 0
var attrs := AttributeSystem.new()
var arena := Fixture.new()


# Spawn during the same physics phase as WeaponManager. Creating a hitbox
# between ticks can read an overlap list from before the scene was mounted.
class Fixture extends Node2D:
	var pending: Callable

	func _physics_process(_delta: float) -> void:
		if pending.is_valid():
			pending.call()
			pending = Callable()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	root.add_child(attrs)
	root.add_child(arena)
	for scenario in [_fangs, _shield, _frost, _coil]:
		await scenario.call()
		for child in arena.get_children():
			child.queue_free()
		await process_frame
	print("Close gear checks failed: ", failures)
	quit(1 if failures else 0)


func _enemy(at: Vector2, kind := EnemyData.EnemyType.BASIC):
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	var data := EnemyData.new()
	data.base_hp = 100
	data.enemy_type = kind
	enemy.position = at
	arena.add_child(enemy)
	enemy.setup(data, GameEnums.DangerLevel.D0)
	return enemy


func _swing(id: String):
	var w := WeaponData.new()
	w.id = id
	w.range_value.fill(80)  # Effective reach is 132 px at zero bonus range.
	w.base_damage.fill(8)
	match id:
		"riot_shield":
			w.attack_pattern = WeaponData.AttackPattern.SWEEP
			w.knockback.fill(300)
		"frost_bell", "tesla_coil", "torch":
			w.attack_pattern = WeaponData.AttackPattern.AREA
			w.weapon_type = WeaponData.WeaponType.SPECIAL
			w.damage_scaling = WeaponData.DamageScaling.ENGINEERING if id == "tesla_coil" else WeaponData.DamageScaling.ELEMENTAL_DMG
	var swing = load("res://scenes/weapons/melee_attack.tscn").instantiate()
	arena.pending = func():
		arena.add_child(swing)
		swing.setup(Vector2.UP, w, 0, attrs)
	return swing


func _fangs() -> void:
	var front = _enemy(Vector2(0, -120))
	var back = _enemy(Vector2(0, 120))
	var middle = _enemy(Vector2.ZERO)
	var side = _enemy(Vector2(60, 0))
	var swing = _swing("twin_fang")
	await _frames(5)
	_check(front.current_hp == 92 and back.current_hp == 92, "both ends follow aim direction")
	_check(middle.current_hp == 92 and side.current_hp == 100, "unique centered hit and narrow width")
	await _frames(12)
	_check(not is_instance_valid(swing) and middle.current_hp == 92, "no repeated hit during fade")
	_swing("fist")
	await _frames(5)
	_check(front.current_hp == 84 and back.current_hp == 92, "normal thrust remains one-way")


func _shield() -> void:
	var left = _enemy(Vector2(-90, 0))
	var right = _enemy(Vector2(90, 0))
	var boss = _enemy(Vector2(0, 110), EnemyData.EnemyType.BOSS)
	var far = _enemy(Vector2(0, -160))
	_swing("riot_shield")
	await _frames(5)
	_check(left.knockback_velocity == Vector2(-300, 0) and right.knockback_velocity == Vector2(300, 0),
			"shield pushes radially once using weapon knockback")
	_check(boss.current_hp == 92 and boss.knockback_velocity == Vector2.ZERO, "boss takes damage only")
	_check(far.current_hp == 100, "shield radius bounded")


func _frost() -> void:
	var enemy = _enemy(Vector2(80, 0))
	var caster = _enemy(Vector2(-100, 0), EnemyData.EnemyType.RANGED)
	var boss = _enemy(Vector2(0, 100), EnemyData.EnemyType.BOSS)
	caster.target = arena
	var speed: float = enemy.speed
	var boss_speed: float = boss.speed
	_swing("frost_bell")
	await _frames(5)
	_check(enemy.current_hp == 92 and is_equal_approx(enemy.speed, speed * 0.7), "frost slows by 30%")
	_check(boss.current_hp == 92 and boss.speed == boss_speed, "boss ignores chill")
	_check(caster._cast_time > 0 and is_equal_approx(caster.speed, speed * 0.7), "chilled during cast")
	paused = true
	var left: float = enemy._frost_left
	await _frames(20)
	_check(enemy._frost_left == left, "pause preserves remaining frost time")
	paused = false
	await _frames(59)
	_check(not caster._can_cast and caster._cast_time == 0.0, "frost does not delay a cast")
	_swing("frost_bell")
	await _frames(19)
	_check(enemy.current_hp == 84 and is_equal_approx(enemy.speed, speed * 0.7), "refresh without stacking")
	await _frames(49)
	_check(enemy.speed < speed, "frost still active shortly before 1.2 seconds")
	await _frames(8)
	_check(enemy.speed == speed, "full speed restored after 1.2 seconds")


func _coil() -> void:
	var far = _enemy(Vector2(-120, 0))
	var near = _enemy(Vector2(0, 30))
	var second = _enemy(Vector2(50, 0))
	var third = _enemy(Vector2(-70, 0))
	var fourth = _enemy(Vector2(0, -100))
	var tied = _enemy(Vector2(0, 100))
	var expected := RandomNumberGenerator.new()
	expected.seed = 4381
	attrs.combat_rng.seed = 4381
	for i in 4:
		expected.randf()
	var swing = _swing("tesla_coil")
	await _frames(5)
	_check(far.current_hp == 100 and tied.current_hp == 100, "distance first, scene order breaks ties")
	for target in [near, second, third, fourth]:
		_check(target.current_hp == 92, "four distinct targets")
		_check(swing._bolt_ends.has(swing.to_local(target.global_position)), "bolt to actual hit")
	_check(swing._bolt_ends.size() == 4 and attrs.combat_rng.state == expected.state, "exactly four crit rolls")
	_swing("torch")
	await _frames(5)
	_check(far.current_hp == 92 and tied.current_hp == 92, "other area weapons remain uncapped")
