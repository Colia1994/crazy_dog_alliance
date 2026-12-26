# godot --headless --fixed-fps 60 --script res://tests/late_cost.gd
# 第 19 波 63 个目标，固定每轮六次溅射，测量独立的选取、伤害和效果发起耗时。
extends SceneTree

const ROUNDS := 180
const WARMUP := 30
var failures := 0
var attrs := AttributeSystem.new()
var db := ItemDatabase.new()
var targets := []
var history := PackedInt32Array()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		if failures <= 4:
			push_error(what)


func _record(_amount: float, index: int) -> void:
	history.append(index)


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(attrs)
	arena.add_child(db)
	var enemy_scene := load("res://scenes/enemies/enemy_base.tscn")
	var data := EnemyData.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 192
	attrs.crew_id = &"samoyed"
	for i in 63:
		var enemy = enemy_scene.instantiate()
		arena.add_child(enemy)
		enemy.setup(data, 0, 19, rng)
		enemy.set_physics_process(false)
		enemy.current_hp = 100000.0
		enemy.position = Vector2(i % 9 - 4, floori(i / 9.0) - 3) * 21
		enemy.damaged.connect(_record.bind(i))
		targets.append(enemy)
	var shot = load("res://scenes/weapons/projectile.tscn").instantiate()
	arena.add_child(shot)
	shot.set_physics_process(false)
	shot.setup(Vector2.RIGHT, db.get_weapon_by_id("flamethrower"), 2, attrs)
	var center = targets[31]
	var state := attrs.combat_rng.state
	var expected := PackedInt32Array()
	for trigger in 6:
		for i in 63:
			if i != 31 and targets[i].position.length_squared() <= 42 * 42:
				expected.append(i)
	var times := PackedInt64Array()
	for frame in ROUNDS + WARMUP:
		await physics_frame
		history.clear()
		var start := Time.get_ticks_usec()
		for trigger in 6:
			shot._splash(center, 18.0, true)
		var elapsed := Time.get_ticks_usec() - start
		if frame >= WARMUP:
			times.append(elapsed)
		_check(history == expected, "contact order and 42px boundary")
	for i in 63:
		var hit := expected.has(i)
		var loss := 9.0 * (ROUNDS + WARMUP) * 6 if hit else 0.0
		_check(targets[i].is_chilled() == hit and targets[i].current_hp == 100000.0 - loss, "frost and splash damage")
	_check(state == attrs.combat_rng.state, "no extra critical rolls")
	var effect = arena.get_child(-1)
	_check(effect.radius == 42.0 and effect.global_position == center.global_position and effect.progress == 0.0,
			"last shot has its own effect on target")
	shot.free()
	# 扩散弧独立于弹体，在 0.18 秒内按场景时钟线性播放。
	await process_frame
	var elapsed := 0.0
	while is_instance_valid(effect) and elapsed < 0.3:
		_check(is_equal_approx(effect.progress, elapsed / 0.18), "burst phase")
		elapsed += arena.get_process_delta_time()
		await process_frame
	_check(elapsed >= 0.18 and not is_instance_valid(effect), "burst lifetime")
	times.sort()
	print("SPLASH 63 enemies x6 frames=%d hits=%d median_us=%d p95_us=%d p99_us=%d failures=%d" % [
			ROUNDS, expected.size(), times[ROUNDS >> 1], times[ceili(ROUNDS * 0.95) - 1],
			times[ceili(ROUNDS * 0.99) - 1], failures])
	quit(int(failures > 0))
