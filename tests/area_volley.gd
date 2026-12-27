# godot --headless --fixed-fps 60 --script res://tests/area_volley.gd
# 1.1.2 或 115f083 在末尾加 -- baseline。耗时只做对照，断言基于真实物理命中与节点寿命。
extends SceneTree

const STEP := 1.0 / 60.0
const STEPS := 720
const TIER := 2
const HP := 1000000.0
const ART := preload("res://scripts/utils/shot_art.gd")
const BALL_PATH := [Vector2(68, 0), Vector2(68, 52), Vector2(122, 52), Vector2(154, 0)]

var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var manager
var targets := []
var hits := []
var first_hits := []
var events := []
var first_step := 0
var fired := 0
var failed := 0
var baseline := "baseline" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		if failed <= 8:
			push_error(label)


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(db)
	arena.add_child(attrs)
	attrs.add_modifier("fire", GameEnums.Attribute.ATTACK_SPEED, 100)
	manager = load("res://scripts/core/weapon_manager.gd").new()
	arena.add_child(manager)
	manager.attribute_system = attrs
	manager.set_physics_process(false)
	manager.weapon_fired.connect(func(_slot): fired += 1)
	# 最后两列为每发对各靶的总伤害倍率，以及各靶第一次受伤的物理步。0 表示不应命中。
	var edge := [Vector2(84, 0), Vector2(84, 42), Vector2(84, -43)]
	await _measure("flamethrower", edge, [1, 0.5, 0], [6, 6, 0])
	await _measure("snowball", edge, [1, 0.5, 0], [7, 7, 0])
	await _measure("crossbow", [Vector2(84, 0), Vector2(119, 0), Vector2(154, 0)], [1, 1, 0], [4, 6, 0])
	await _measure("rubber_ball", BALL_PATH, [1, 1, 1, 0], [5, 9, 13, 0])
	await _measure("fetch_disc", [Vector2(68, 0), Vector2(120, 0), Vector2(120, 48), Vector2(185, 0)],
			[1, 1, 1, 0], [5, 10, 13, 0])
	# 机关犬炮两次爆炸。前两只各吃一次直击和一次溅射，第三只只吃第二次溅射。
	await _measure("gear_hound", [Vector2(80, 0), Vector2(80, 40), Vector2(80, 80)], [1.5, 1.5, 0.5], [4, 4, 6])
	await _swap()
	var stock: Array = manager._reserve.duplicate()
	_check(stock.all(is_instance_valid) and stock.size() <= manager.MAX_RESERVE, "invalid reserve")
	manager.free()
	_check(not stock.any(is_instance_valid), "orphan after manager teardown")
	print("Area volley failures: ", failed)
	quit(int(failed != 0))


func _spawn(points: Array) -> void:
	first_step = Engine.get_physics_frames()
	events.clear()
	hits.clear()
	first_hits.clear()
	for point in points:
		var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
		enemy.position = point
		current_scene.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.current_hp = HP
		enemy.damaged.connect(_hit.bind(targets.size()))
		targets.append(enemy)
		hits.append(0)
		first_hits.append(0)


func _hit(amount: float, index: int) -> void:
	var step := Engine.get_physics_frames() - first_step
	if hits[index] == 0:
		first_hits[index] = step
	hits[index] += 1
	events.append([step, index, amount, targets[index].impact_source])


func _fresh(shot, data: WeaponData) -> void:
	var id := data.id
	var sprite: Sprite2D = shot.get_node("Sprite2D")
	var key: String = ART.WEAPON_SHOTS[id]
	var rolling := id in ["pistol", "snowball", "rubber_ball", "fetch_disc", "gear_hound"]
	# 1.1.2 还没有记录枪口贴身时的平距目标。新版必须逐发核对。
	if not baseline or "_aim_id" in shot:
		_check(shot._aim_id == targets[0].get_instance_id(), id + " stale aim")
	_check(shot.weapon == data and shot.tier == TIER
			and shot.pierce_remaining == data.pierce and shot.bounce_remaining == data.bounce, id + " old weapon")
	_check(shot.distance_traveled == 0 and shot._segment == 0 and shot._hit_targets.is_empty()
			and shot._contacts.is_empty() and shot._incoming_angle == 0
			and shot._incoming_trail == 0 and shot._trail_length == 0
			and shot._hitbox.position == Vector2.ZERO and shot._sweep.height == 2 * shot._sweep.radius, id + " stale flight")
	_check(shot._shot == key and sprite.texture == root.get_node("SpriteGenerator").get_sprite(key)
			and sprite.rotation == 0 and shot._rolling == (sprite if rolling else null)
			and sprite.scale == Vector2.ONE * (1.5 if id == "rubber_ball" else 2.0), id + " stale art")
	_check(shot.speed == manager.LAUNCH_SPEED[id] and is_equal_approx(
			(shot.global_position + shot.direction * shot.max_range).length(),
			DamageCalculator.reach(data, TIER, attrs)), id + " stale speed or range")


func _measure(id: String, points: Array, ratios: Array, arrival: Array) -> void:
	var data := db.get_weapon_by_id(id)
	# 两版使用相同的暴击序列，固定靶没有吸血。
	attrs.combat_rng.seed = hash(["combat", 643])
	attrs.crew_id = &"samoyed" if id == "snowball" else &""
	var rng := RandomNumberGenerator.new()
	rng.state = attrs.combat_rng.state
	for i in 6:
		_check(manager.add_weapon(data, TIER), id + " equip")
	_spawn(points)
	var samples := PackedInt64Array()
	var instances := {}
	var triggers := 0
	var peak := 0
	var cooldown := DamageCalculator.cooldown(data, TIER, attrs)
	for frame in STEPS:
		await physics_frame
		fired = 0
		var start := Time.get_ticks_usec()
		manager._physics_process(STEP)
		var usec := Time.get_ticks_usec() - start
		if not fired:
			continue
		_check(frame == ceili((triggers * cooldown - 1e-9) / STEP), id + " trigger timing")
		if triggers >= 4:
			samples.append(usec)
		triggers += 1
		var fresh := 0
		var active := get_nodes_in_group("player_attacks")
		peak = maxi(peak, active.size())
		for shot in active:
			# 连射时上一轮弹丸可能仍在飞，不能把它算成这一轮的新弹。
			if shot.distance_traveled != 0:
				continue
			fresh += 1
			_fresh(shot, data)
			instances[shot.get_instance_id()] = true
		_check(fired == 6 and fresh == 6, id + " skipped or repeated trigger")
	for frame in 45:
		await physics_frame
	var count := triggers * 6
	# 每次直击消耗一次暴击判定，溅射不应额外推进随机数。
	for i in count * (1 + data.pierce + data.bounce):
		rng.randf()
	_check(attrs.combat_rng.state == rng.state, id + " extra or missing crit rolls")
	# 第一发在第 0 步，最后一次允许出手的时刻为第 STEPS - 1 步。
	_check(triggers == 1 + floori(((STEPS - 1) * STEP + 1e-9) / cooldown), id + " cooldown")
	_check(not has_group("player_attacks"), id + " projectile did not retire")
	_check(instances.size() == (count if baseline else peak), id + " unexpected allocation count")
	_check(first_hits == arrival, "%s unexpected first impacts %s" % [id, first_hits])
	var damage := DamageCalculator.calculate_damage(data, TIER, attrs)
	for i in ratios.size():
		_check(hits[i] == count * ceili(ratios[i]) and HP - targets[i].current_hp == count * damage * ratios[i],
				"%s target %d repeated or missed hit" % [id, i])
		_check(targets[i].is_chilled() == (id == "snowball" and i == 1), id + " incorrect frost")
	samples.sort()
	if not samples.is_empty():
		print("AREA %s warm=4 timed=%d shots=%d live=%d instances=%d hits=%s trace=%d median_us=%d p95_us=%d peak_us=%d" % [
				id, samples.size(), count, peak, instances.size(), hits, hash(events),
				samples[samples.size() >> 1], samples[ceili(samples.size() * 0.95) - 1], samples[-1]])
	for i in 6:
		manager.remove_weapon(0)
	for enemy in targets:
		enemy.queue_free()
	targets.clear()
	await physics_frame


func _single(id: String):
	var data := db.get_weapon_by_id(id)
	manager.add_weapon(data, TIER)
	manager._physics_process(STEP)
	var shot = get_first_node_in_group("player_attacks")
	_check(get_node_count_in_group("player_attacks") == 1, id + " single shot")
	if shot:
		_fresh(shot, data)
	# 立即换下武器，飞行中的弹丸仍要按发射时的属性结算。
	manager.remove_weapon(0)
	return shot


func _swap() -> void:
	_spawn(BALL_PATH)
	var ball = _single("rubber_ball")
	var axis := Vector2.RIGHT
	var turns := 0
	for frame in 30:
		await physics_frame
		if not is_instance_valid(ball) or not ball.is_inside_tree() or ball.direction == axis:
			continue
		turns += 1
		_check(ball._incoming_trail > 0 and ball.direction.rotated(ball._incoming_angle).is_equal_approx(axis),
				"bounce did not retain its incoming trail")
		axis = ball.direction
	_check(turns == 2 and hits == [1, 1, 1, 0] and not has_group("player_attacks"), "bounce path or stop")
	for i in targets.size():
		targets[i].position = Vector2(130 + 90 * i, 0)
	for id in ["pistol", "flamethrower", "snowball", "laser_gun"]:
		var before := events.size()
		var shot = _single(id)
		if not baseline:
			_check(shot == ball, id + " should reuse the spinning ball")
		for frame in 5:
			await physics_frame
		_check(events.size() == before and is_instance_valid(shot) and shot.is_inside_tree(), id + " ghost hit")
		if id in ["pistol", "snowball"]:
			_check(shot.get_node("Sprite2D").rotation != 0, id + " missing roll")
		for frame in 20:
			await physics_frame
		_check(events.size() == before + 1 and events[-1][1] == 0 and events[-1][3] == id
				and not has_group("player_attacks"), id + " retired shot fired again")
	# 最后一击的受伤信号里模拟波末清场，已排队销毁的节点不允许进入回收池。
	targets[0].damaged.connect(func(_loss): call_group("player_attacks", "queue_free"), CONNECT_ONE_SHOT)
	var final_shot = _single("snowball")
	for frame in 24:
		await physics_frame
	_check(not is_instance_valid(final_shot) and not has_group("player_attacks")
			and hits == [6, 1, 1, 0] and manager._reserve.all(is_instance_valid), "wave cleanup")
