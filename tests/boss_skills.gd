extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/boss_skills.gd
var failures := 0
var target := Dummy.new()
var boss


# 移除无敌帧和闪避，避免玩家受击保护掩盖重复伤害。
class Dummy extends CharacterBody2D:
	var hits: Array[int] = []

	func take_damage(amount: int) -> void:
		hits.append(amount)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _spawn(kind: EnemyData.EnemyType):
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	var data := EnemyData.new()
	data.enemy_type = kind
	data.contact_damage = 2
	data.xp_value = 0
	data.material_drop_min = 0
	data.material_drop_max = 0
	root.add_child(enemy)
	enemy.setup(data, GameEnums.DangerLevel.D0, 20)
	enemy.target = target
	enemy.set_physics_process(false)
	return enemy


func _run() -> void:
	var body := CollisionShape2D.new()
	body.shape = CircleShape2D.new()
	target.add_child(body)
	root.add_child(target)
	boss = _spawn(EnemyData.EnemyType.BOSS)
	await _opening()
	_rotation()
	_dash()
	_ring()
	_cross()
	_delayed_escape()
	await _pause_and_interrupt()
	await _contact_grace()
	print("boss skills completed with %d failures" % failures)
	quit(1 if failures > 0 else 0)


func _advance() -> void:
	var before: int = boss._phase
	for i in 180:
		boss._tick_boss(1.0 / 60)
		if boss._phase != before:
			return
	_check(false, "stuck in phase %d" % before)


func _opening() -> void:
	target.position = Vector2(230, 80)
	boss.position = Vector2(640, 80)
	boss._tick_boss(0.25)
	_check(not boss.seal.is_active(), "never cast off screen")
	boss.position = boss.BOSS_LIMIT
	boss._tick_boss(0.01)
	_check(not boss.seal.is_active() and not boss.is_in_group("ranged_warning"), "approach before locking the opening seal")
	# 即使一直拉开距离，也会留满首爆预警。出圈后首爆没有伤害。
	target.position = Vector2(-400, 0)
	for i in 80:
		boss._tick_boss(1.0 / 60.0)
		if boss.seal.is_warning():
			break
	_check(boss.seal.is_warning() and boss._phase_time >= 1.05, "full seal warning at long range")
	target.position += Vector2(109, 0)
	_advance()
	_check(target.hits.is_empty() and not boss.seal.is_warning(), "dodge by leaving before impact")
	boss.retire()
	boss = _spawn(EnemyData.EnemyType.BOSS)
	target.position = Vector2(145, 0)
	boss._tick_boss(0.01)
	_check(boss.seal.is_warning() and "爆发前出圈" in boss.encounter_hint(), "close target immediately gets a warning")
	var center: Vector2 = boss.seal.global_position
	paused = true
	boss.set_physics_process(true)
	for i in 75: await physics_frame
	_check(boss.seal.is_warning() and target.hits.is_empty(), "pause freezes burning ground")
	boss.set_physics_process(false)
	paused = false
	boss._tick_boss(1.0)
	_check(boss.seal.global_position == center and target.hits.is_empty(), "ground lock during pursuit")
	boss._tick_boss(0.10)
	_check(target.hits == [18] and "灼烧" in boss.encounter_hint(), "first pulse and heat warning")
	target.position += Vector2(109, 0)
	boss._tick_boss(0.1)
	_check(boss.seal.heat == 0 and "灼烧" not in boss.encounter_hint(), "leaving clears heat immediately")
	boss._recover()
	boss._next_attack = boss.BossPhase.RING
	boss._tick_boss(1.05)
	boss._tick_boss(0.1)
	_check(boss.seal.global_position == center and not boss.seal.is_warning(), "active area cannot be moved or refreshed")
	boss.retire()
	_check(not boss.seal.is_active() and not boss.is_in_group("ranged_warning"), "retire clears burning ground")
	var caster = _spawn(EnemyData.EnemyType.RANGED)
	caster.position = target.position
	_check(caster._tick_cast(0.0), "caster started first")
	boss = _spawn(EnemyData.EnemyType.BOSS)
	boss.position = target.position
	boss._tick_boss(0.01)
	_check(not boss.seal.is_active() and boss.is_in_group("ranged_warning"), "existing warning takes priority")
	caster.retire()
	boss.retire()
	boss = _spawn(EnemyData.EnemyType.BOSS)
	target.hits.clear()


func _rotation() -> void:
	target.position = Vector2(-500, 10)
	var phase = boss.BossPhase
	for enraged in [false, true]:
		if enraged:
			boss.take_damage(boss.max_hp * 0.5)
		var order := [phase.WINDUP, phase.DASH, phase.RECOVER, phase.PURSUE, phase.RING,
			phase.RECOVER, phase.PURSUE]
		if enraged:
			order = [phase.CROSS, phase.AFTERSHOCK, phase.RECOVER, phase.PURSUE] + order
			order.append_array([phase.CROSS, phase.AFTERSHOCK, phase.RECOVER, phase.PURSUE])
		for expected in order:
			_advance()
			_check(boss._phase == expected, "rotation expected %d, got %d" % [expected, boss._phase])
			if expected == phase.WINDUP and not enraged:
				_check(boss.seal.is_active() and not boss.seal.is_warning(), "opening pulse precedes dash warning")
			_check(boss.encounter_hint().length() in range(1, 11), "short HUD hint")
			var warning: bool = expected not in [phase.PURSUE, phase.RECOVER]
			_check(boss.is_in_group("ranged_warning") == warning, "boss reserves telegraph")


func _dash() -> void:
	var attacker = _spawn(EnemyData.EnemyType.BOSS)
	attacker._phase_time = 0.0
	target.position = Vector2(200, 0)
	attacker._tick_boss(0.0)
	attacker.take_damage(attacker.max_hp * 0.5)
	attacker._tick_boss(0.79)
	_check(attacker._phase == attacker.BossPhase.WINDUP, "faster dash retains full windup")
	attacker._tick_boss(0.02)
	_check(attacker._phase == attacker.BossPhase.DASH, "half HP never changes an existing telegraph")
	target.hits.clear()
	target.position = Vector2(210, attacker.DASH_RADIUS + 1)
	attacker._tick_boss(0.4)
	_check(is_equal_approx(attacker.position.x, 304.0) and attacker.DASH_RADIUS == 46, "dash matches lane speed and radius")
	_check(target.hits.is_empty(), "dash does not hit outside the warning")
	target.position = attacker._dash_end + Vector2(attacker.DASH_RADIUS, 0)
	attacker._tick_boss(0.4)
	_check(target.hits == [16], "dash includes end cap")
	attacker._tick_boss(1.1)
	attacker._tick_boss(1.2)
	_check(attacker._phase == attacker.BossPhase.CROSS, "first attack after half HP is a cross")
	attacker.retire()


func _cast(phase: int) -> void:
	target.hits.clear()
	target.position = Vector2(160, 0)
	boss.position = Vector2.ZERO
	boss.seal.cancel()
	boss._next_attack = phase
	boss._phase = boss.BossPhase.PURSUE
	boss._phase_time = 0
	boss._tick_boss(0.0)
	var minimum := 0.8 if phase == boss.BossPhase.WINDUP else 1.0
	_check(boss._phase == phase and boss._phase_time >= minimum, "full reaction window")


func _ring() -> void:
	_cast(boss.BossPhase.RING)
	var caster = _spawn(EnemyData.EnemyType.RANGED)
	_check(not caster._tick_cast(0) and caster.encounter_hint().is_empty(), "caster waits")
	_check(not boss._in_blast(Vector2(72, 0)) and not boss._in_blast(Vector2(247, 0)), "inner and outer safety")
	_check(boss._in_blast(Vector2(100, 0)) and boss._in_blast(Vector2(0, -246)), "ring edges")
	boss._tick_boss(1.0)
	_check(target.hits.is_empty(), "no early damage")
	_advance()
	_check(caster._tick_cast(0), "caster can start during recovery")
	caster.retire()
	_advance()
	_check(target.hits == [16], "ring damages once")


func _cross() -> void:
	_cast(boss.BossPhase.CROSS)
	var center: Vector2 = target.position
	_check(boss._in_blast(center + Vector2(390, 48)), "full horizontal arm")
	_check(boss._in_blast(center + Vector2(-48, 270)), "full vertical arm")
	target.position += Vector2(49, -49)
	boss._tick_boss(0.5)
	_check(boss._cross_center == center and target.hits.is_empty(), "cross locks to original point")
	_advance()
	_check(target.hits.is_empty() and boss._phase == boss.BossPhase.AFTERSHOCK, "diagonal dodge")
	_check(boss._cross_center == center and boss._phase_time >= 1.0 and boss.is_in_group("ranged_warning"),
		"second telegraph keeps center, full warning and priority")
	_check(boss._in_blast(center + Vector2(59,0)) and not boss._in_blast(center + Vector2(60,0)),
		"rotated width uses perpendicular distance")
	for axis in [Vector2(90,90), Vector2(-90,90), Vector2(90,-90), Vector2(-90,-90)]:
		_check(boss._in_blast(center + axis), "all four diagonal arms")
	target.position = center + Vector2(0, 96)
	_advance()
	_check(target.hits.is_empty() and boss._phase == boss.BossPhase.RECOVER, "return to old lane")
	_cast(boss.BossPhase.CROSS)
	_advance()
	boss._tick_boss(1.0)
	_check(target.hits == [14], "one hit at intersection, no early aftershock")
	_advance()
	_advance()
	_check(target.hits == [14, 16], "one hit per stage and no extra afterglow")


# 模拟最迟一次采样再加常规最大延迟，共 30 帧。用基础移速步行，
# 不给额外速度、闪避或受击无敌。每次测试只检查一个已锁定的区域。
func _delayed_escape() -> void:
	var phase = boss.BossPhase
	for skill in [phase.WINDUP, phase.RING, phase.CROSS, phase.AFTERSHOCK]:
		_cast(skill)
		var destination: Vector2 = target.position
		if skill == phase.WINDUP:
			destination.y = 80
		elif skill == phase.RING:
			destination.x = 72
		elif skill == phase.CROSS:
			destination += Vector2(70, 70)
		else:
			boss._cross_center = target.position
			destination.x += 85
		var finish: int = phase.AFTERSHOCK if skill == phase.CROSS else phase.RECOVER
		for frame in 110:
			if frame >= 30:
				target.position = target.position.move_toward(destination, 200.0 / 60)
			boss._tick_boss(1.0 / 60)
			if boss._phase == finish:
				break
		_check(boss._phase == finish and target.hits.is_empty(), "delayed dodge without extra speed, skill %d" % skill)
		boss._recover()
	var start := target.position
	boss.seal.ignite(start)
	for frame in 66:
		if frame >= 30:
			target.position.x -= 200.0 / 60
		boss.seal.tick(1.0 / 60, target, boss.damage)
	_check(target.hits.is_empty() and not boss.seal.is_warning(), "delayed escape before ignition")
	boss.seal.cancel()


func _pause_and_interrupt() -> void:
	_cast(boss.BossPhase.RING)
	target.position = boss.position
	boss.set_physics_process(true)
	paused = true
	var left: float = boss._phase_time
	for i in 10:
		await process_frame
	_check(boss._phase_time == left, "pause freezes countdown")
	paused = false
	for i in 88:
		await physics_frame
	_check(boss._phase == boss.BossPhase.RECOVER and target.hits.is_empty(), "safe contact through ring and recovery")
	_cast(boss.BossPhase.CROSS)
	target.position += Vector2(81,81)
	_advance()
	boss.seal.ignite(target.position)
	boss.take_damage(boss.max_hp)
	_check(not boss.seal.is_active(), "death clears seal and interrupts rotating cross")
	_check(not boss.is_in_group("ranged_warning") and boss.encounter_hint().is_empty(), "death cancels cast")
	var retired = _spawn(EnemyData.EnemyType.BOSS)
	retired._tick_boss(0.1)
	retired.retire()
	_check(not retired.is_in_group("ranged_warning"), "retirement releases warning")
	for i in 70:
		await physics_frame
	_check(not is_instance_valid(boss) and target.hits.is_empty(), "no posthumous hit")


func _contact_grace() -> void:
	var attacker = _spawn(EnemyData.EnemyType.BOSS)
	target.position = Vector2.ZERO
	target.hits.clear()
	attacker.position = target.position
	attacker._next_attack = attacker.BossPhase.WINDUP
	attacker._recover()
	_check("反击" in attacker.encounter_hint(), "counter window starts immediately")
	attacker._tick_boss(0.61)
	_check("准备拉开" in attacker.encounter_hint(), "warn before contact resumes")
	for i in 3: await physics_frame
	attacker._tick_boss(0.4)
	_check(attacker._phase == attacker.BossPhase.PURSUE, "grace does not delay pursuit")
	for frame in 14:
		attacker._physics_process(1.0 / 60)
	_check(target.hits.is_empty(), "allow a late retreat after recovery")
	for frame in 2:
		attacker._physics_process(1.0 / 60)
	_check(target.hits.size() == 1 and target.hits[0] == attacker.damage, "remaining in contact still hurts")
	attacker.retire()
