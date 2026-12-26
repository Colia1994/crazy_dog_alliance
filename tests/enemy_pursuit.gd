# godot --headless --fixed-fps 60 --script res://tests/enemy_pursuit.gd
extends SceneTree

var dog := CharacterBody2D.new()
var errors := 0
var frost_draws := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)


func _run() -> void:
	root.add_child(dog)
	var mob = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	root.add_child(mob)
	mob.set_physics_process(false)
	mob.target = dog
	_check(mob.speed == 60.0, "default movement speed")
	mob.setup(EnemyData.new(), GameEnums.DangerLevel.D0, 19)
	mob.speed = 180.0
	dog.velocity = Vector2(0, 170)
	mob.cut_off = true
	# 预判和追击须使用同一时刻的速度，传入的基础速度不能被冰霜永久覆盖。
	for i in 4:
		if i == 1:
			mob.apply_frost()
		elif i == 2:
			mob.speed = 100.0
		if i == 3:
			mob._frost_left = 0.01
		var pace: float = [180.0, 126.0, 70.0, 100.0][i]
		dog.position = mob.position + Vector2(96, 0)
		var lead := minf(0.95, 96.0 / pace * 0.65)
		var predicted := Vector2(96, 170 * lead).normalized()
		mob.knockback_velocity = Vector2(-60, 0)
		mob._physics_process(0.02)
		_check(is_equal_approx(mob.speed, pace), "frost expiry or external speed")
		_check(mob.velocity.is_equal_approx(predicted * pace + Vector2(-48, 0)), "lead and knockback")
	mob.cut_off = false
	mob.speed = 0.0
	mob.knockback_velocity = Vector2.ZERO
	mob.position = Vector2.ZERO
	# 两个边界沿用严格不等式，贴线停留不反复开关。
	for pair in [[109, true], [72, true], [71, false], [108, false], [109, true]]:
		dog.position.x = pair[0]
		dog.position.y = 0
		mob._physics_process(0.01)
		_check(mob._contact_shape.disabled == pair[1], "contact hysteresis")
	# 雪花只在首次减速和解冻时变化。连发仍须刷新持续时间。
	await process_frame
	mob.draw.connect(func(): frost_draws += 1)
	mob.speed = 100.0
	for hit in 5:
		mob.apply_frost()
		mob._physics_process(0.3)
		_check(mob.is_chilled() and is_equal_approx(mob.speed, 70.0), "refresh frost speed")
		_check(is_equal_approx(mob._frost_left, mob.FROST_DURATION - 0.3), "refresh frost time")
		await process_frame
	_check(frost_draws == 1, "redraw frost once on first hit, got %d" % frost_draws)
	mob._physics_process(mob.FROST_DURATION)
	await process_frame
	_check(not mob.is_chilled() and mob.speed == 100.0 and frost_draws == 2, "remove snowflake on thaw")
	dog.add_to_group("ranged_warning")
	mob._can_cast = true
	mob.position = Vector2(-660, 0)
	mob.speed = 90.0
	mob._physics_process(0.1)
	_check(mob.position.x > -660 and mob._cast_time == 0.0, "enter the arena before checking lane ownership")
	mob.position = Vector2.ZERO
	_check(not mob._tick_cast(0.01), "another caster owns the lane")
	dog.remove_from_group("ranged_warning")
	_check(mob._tick_cast(0.01) and mob._strike_position == dog.position, "lock after lane release")
	mob.retire()
	print("Enemy pursuit failures: ", errors)
	quit(int(errors > 0))
