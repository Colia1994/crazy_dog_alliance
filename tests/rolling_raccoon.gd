# godot --headless --fixed-fps 60 --script res://tests/rolling_raccoon.gd
extends SceneTree

class Dog extends CharacterBody2D:
	var hits: Array[float] = []

	func take_damage(amount: float) -> void:
		hits.append(amount)


class View extends Camera2D:
	func play_area() -> Rect2:
		return Rect2(-210, -150, 420, 300)


var dog := Dog.new()
var tank: EnemyData
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var spawner = load("res://scripts/core/enemy_spawner.gd").new()
	root.add_child(spawner)
	tank = spawner._enemy_data_lookup.tank
	var body := CollisionShape2D.new()
	body.shape = CircleShape2D.new()
	dog.add_child(body)
	dog.collision_mask = 0
	root.add_child(dog)
	_safety()
	await _sidestep()
	await _contact()
	_corners()
	await _interrupt()
	print("Rolling raccoon failures: ", failures)
	quit(int(failures > 0))


func _spawn(at: Vector2, rolling := true, wave := 13):
	var mob = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	if rolling:
		mob.set_script(load("res://scripts/core/rolling_raccoon.gd"))
	root.add_child(mob)
	mob.target = dog
	mob.field = ArenaBorder.FULL_FIELD
	var rng := RandomNumberGenerator.new()
	rng.seed = 54321
	mob.setup(tank, GameEnums.DangerLevel.D0, wave, rng)
	mob.position = at
	mob.set_physics_process(false)
	return mob


func _safety() -> void:
	var mob = _spawn(Vector2(-60, 0))
	var plain = _spawn(Vector2.ZERO, false)
	_check(mob.max_hp == plain.max_hp and mob.speed == plain.speed and mob.damage == plain.damage,
			"same tank stats")
	_check(mob.xp_value == plain.xp_value and mob._material_yield == plain._material_yield,
			"same tank rewards")
	plain.retire()
	_check(not mob._tick_cast(0), "too close")
	mob.position.x = -450
	_check(not mob._tick_cast(0), "too far")
	mob.position.x = -250
	mob.camera = View.new()
	root.add_child(mob.camera)
	_check(not mob._tick_cast(0), "outside camera")
	mob.camera = null
	dog.position = Vector2(900, 0)
	mob.position = Vector2(1090, 0)
	_check(not mob._tick_cast(0), "outside arena")
	mob.position = Vector2(700, 0)
	mob.hide()
	_check(not mob._tick_cast(0), "hidden")
	mob.show()
	dog.add_to_group("ranged_warning")
	_check(not mob._tick_cast(0), "respect an existing telegraph")
	dog.remove_from_group("ranged_warning")
	_check(mob._tick_cast(0), "start on the outer roof")
	var other = _spawn(mob.position)
	_check(not other._tick_cast(0) and get_node_count_in_group("ranged_warning") == 1,
			"only one warning")
	mob.retire()
	other.retire()


func _sidestep() -> void:
	dog.position = Vector2.ZERO
	dog.velocity = Vector2.RIGHT * 1000
	var mob = _spawn(Vector2(-245, 0), true, 9)
	mob.velocity = Vector2.RIGHT * 100
	mob._physics_process(0.01)
	var goal: Vector2 = mob._dash_end
	_check(goal.x > 0 and goal.x <= 84.0 and goal.y == 0, "limited lead")
	dog.velocity = Vector2.ZERO
	dog.position.y = 85
	mob.take_damage(1, Vector2.DOWN, 100)
	mob._physics_process(1.0)
	await process_frame
	_check(mob._phase == mob.BossPhase.WINDUP and mob.velocity == Vector2.ZERO
			and mob.position == Vector2(-245, 0) and mob._dash_end == goal, "full second of fixed warning")
	mob._physics_process(0.15)
	mob._physics_process(0.25)
	await process_frame
	_check(mob.position.y == 0 and mob.position.x > -245 and mob.is_in_group("ranged_warning"),
			"roll along the warning without steering")
	mob._physics_process(1.0)
	_check(mob.position == goal and dog.hits.is_empty(), "sidestep clears the sweep")
	_check(not has_group("ranged_warning"), "release lane at landing")
	mob.retire()


func _contact() -> void:
	dog.position = Vector2.ZERO
	var mob = _spawn(Vector2(-240, 0))
	mob._physics_process(0.01)
	dog.position = mob.position
	for frame in 4:
		await physics_frame
	_check(mob._hitbox.overlaps_body(dog), "contact detector active")
	mob._physics_process(0.5)
	mob._process(0.01)
	_check(mob._art.rotation < 0 and mob._art.scale.y < mob._rest_scale.y,
			"squat against the locked direction")
	_check(dog.hits.is_empty(), "safe to attack during windup")
	dog.position = Vector2(-125, 0)
	mob._physics_process(0.65)
	mob._process(0.01)
	_check(mob._art.rotation > 0 and mob.scale == Vector2.ONE and mob.rotation == 0
			and mob.get_node("HurtboxArea/CollisionShape2D").shape.radius == 13,
			"lean forward without moving or stretching hurtbox")
	mob._physics_process(0.35)
	_check(dog.hits == [mob.damage], "swept hit between frames, no skill bonus")
	dog.position = Vector2.ZERO
	mob._physics_process(0.25)
	for frame in 4:
		await physics_frame
	mob._physics_process(0.7)
	_check(mob._phase == mob.BossPhase.RECOVER and mob.position == Vector2.ZERO
			and dog.hits.size() == 1, "no repeat damage during roll or rest")
	mob._physics_process(0.4)
	_check(not mob._can_cast and mob._phase == mob.BossPhase.PURSUE and mob.z_index == 0,
			"return to ordinary tank")
	mob._physics_process(0.01)
	_check(dog.hits == [mob.damage, mob.damage], "ordinary contact resumes")
	dog.position.x = 235
	mob._physics_process(0.01)
	_check(mob.velocity.x > 0 and not has_group("ranged_warning"), "pursue without another roll")
	mob.retire()


func _corners() -> void:
	for sign_xy in [Vector2.ONE, -Vector2.ONE, Vector2(1, -1), Vector2(-1, 1)]:
		dog.position = ArenaBorder.FULL_FIELD.end * sign_xy
		var mob = _spawn(dog.position - Vector2(180, 80) * sign_xy, true, 17)
		var before := dog.hits.size()
		mob._physics_process(0.01)
		mob._physics_process(1.2)
		for step in 9:
			mob._physics_process(0.05)
			_check(mob.field.grow(-13).has_point(mob.position), "barrel stays inside fence")
		_check(mob.position == mob._dash_end and dog.hits.size() == before + 1, "corner within sweep")
		mob.retire()


func _interrupt() -> void:
	dog.position = Vector2.ZERO
	var mob = _spawn(Vector2(-200, 0))
	mob._physics_process(0.01)
	mob.take_damage(mob.max_hp)
	_check(not has_group("ranged_warning"), "defeat cancels warning")
	var next = _spawn(Vector2(-200, 0))
	next._physics_process(0.01)
	next._physics_process(1.2)
	_check(next._phase == next.BossPhase.DASH, "another tank can begin")
	next.retire()
	_check(not has_group("ranged_warning"), "wave cleanup releases warning")
	await process_frame
	await process_frame
	_check(not is_instance_valid(mob) and not is_instance_valid(next), "both nodes recycled")
