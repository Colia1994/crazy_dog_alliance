# godot --headless --fixed-fps 60 --script res://tests/enemy_pose_cost.gd
# 第 19 波 63 只混合敌人，只计姿势更新。每个样本连续推进 8 帧，摊薄计时噪声。
extends SceneTree

const STEPS := [1.0 / 60, 1.0 / 120, 1.0 / 90, 1.0 / 30, 1.0 / 60, 1.0 / 60, 0.07, 1.0 / 60]
var dog := Node2D.new()
var fails := 0
var spawner


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, name: String) -> void:
	if not ok:
		fails += 1
		if fails < 3:
			push_error(name)


func _crowd() -> Array:
	var crowd := []
	var prefab: PackedScene = load("res://scenes/enemies/enemy_base.tscn")
	var ids := ["basic", "fast", "ranged", "tank", "elite_oracle"]
	var count := [32, 14, 8, 8, 1]
	for i in ids.size():
		for j in count[i]:
			var mob = prefab.instantiate()
			root.add_child(mob)
			mob.setup(spawner._enemy_data_lookup[ids[i]], GameEnums.DangerLevel.D0, 19)
			mob.target = dog
			mob.position = Vector2.from_angle(crowd.size() * 0.51) * Vector2(310, 180)
			mob.set_physics_process(false)
			mob.set_process(false)
			crowd.append(mob)
	return crowd


func _stimulus(mobs: Array, frame: int) -> void:
	for i in mobs.size():
		var mob = mobs[i]
		var beat := (frame + i * 11) % 46
		if beat == 0:
			mob.take_weapon_hit(1, Vector2(-0.8, 0.6), 80, i % 2 == 0, "hammer")
		mob._frost_left = 0.5 if beat < 11 else 0.0
		if mob.enemy_data.enemy_type == EnemyData.EnemyType.FAST:
			mob._dash_end = Vector2(130, 0)
			mob._phase = mob.BossPhase.WINDUP if beat < 5 else mob.BossPhase.PURSUE
		if mob.enemy_data.enemy_type == EnemyData.EnemyType.RANGED:
			mob._strike_position = Vector2(-120, 0)
			mob._cast_time = 0.05 * beat if beat < 16 else 0.0


func _run() -> void:
	root.add_child(dog)
	spawner = load("res://scripts/core/enemy_spawner.gd").new()
	root.add_child(spawner)
	var mobs := _crowd()
	var samples := PackedInt64Array()
	for frame in 420:
		dog.position.x = sin(frame * 0.113) * 365
		_stimulus(mobs, frame)
		var start := Time.get_ticks_usec()
		for dt in STEPS:
			for mob in mobs:
				mob._process(dt)
		var elapsed := Time.get_ticks_usec() - start
		if frame >= 20:
			samples.append(elapsed)
	samples.sort()
	print("Pose enemies=%d median_us=%.2f p95_us=%.2f" % [
		mobs.size(), samples[samples.size() / 2] / float(STEPS.size()),
		samples[ceili(samples.size() * 0.95) - 1] / float(STEPS.size())])
	_reactions(mobs[0])
	print("Pose failures: ", fails)
	quit(int(fails > 0))


func _reactions(mob) -> void:
	mob.position = Vector2.ZERO
	mob._frost_left = 0.0
	mob._process(0.5)
	for right in [false, true]:
		mob._art.flip_h = right
		for x in [-6.0, 0.0, 6.0, 450.0, -450.0]:
			dog.position.x = x
			mob._process(1.0 / 60)
			_check(mob._art.flip_h == (right if absf(x) <= 6.0 else x > 0), "turn outside dead zone")

	dog.position.x = 240
	var before: float = mob._action_time
	mob.take_weapon_hit(1, Vector2.RIGHT, 80, true, "hammer")
	mob._process(0.1)
	_check(mob._action_time == before and not mob._art.flip_h and mob._art.transform == mob._hurt_pose,
			"hold the hurt pose and facing through a long frame")
	mob._process(0.25)
	_check(mob._art.flip_h and mob._hurt_left == 0.0 and mob._art.modulate == Color.WHITE,
			"turn and clear the flash on release")
	before = mob._action_time
	mob.apply_frost()
	mob._process(0.1)
	_check(is_equal_approx(mob._action_time - before, 0.052), "frost still slows animation")
	mob.target = null
	mob.velocity.x = -50
	mob._process(0.01)
	_check(not mob._art.flip_h, "without a target, face along velocity")
