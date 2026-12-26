# godot --headless --fixed-fps 60 --script res://tests/volley_cost.gd
# 固定六把 T3 的实射与碰撞，记录每次齐射调用的开销。拷到没有回收池的旧版时追加 -- baseline。
extends SceneTree

const STEP := 1.0 / 60.0
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var manager
var target
var fired := 0
var failed := 0
var baseline := "baseline" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		if failed < 8:
			push_error(message)


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(attrs)
	arena.add_child(db)
	attrs.add_modifier("fire", GameEnums.Attribute.ATTACK_SPEED, 100)
	manager = load("res://scripts/core/weapon_manager.gd").new()
	arena.add_child(manager)
	manager.attribute_system = attrs
	manager.set_physics_process(false)
	manager.weapon_fired.connect(func(_slot): fired += 1)
	target = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	arena.add_child(target)
	target.set_physics_process(false)
	target.current_hp = 1000000.0
	target.position = Vector2(25, 0)
	await _measure("shotgun", 3)
	await _measure("smg", 1)
	if not baseline:
		await _check_reserve()
	print("Volley failures: ", failed)
	quit(int(failed > 0))


func _measure(id: String, pellets: int) -> void:
	var data := db.get_weapon_by_id(id)
	for i in 6:
		manager.add_weapon(data, 2)
	var started: float = target.current_hp
	var samples := PackedInt64Array()
	var instances := {}
	var triggers := 0
	var cooldown := DamageCalculator.cooldown(data, 2, attrs)
	for frame in 1200:
		await physics_frame
		fired = 0
		var start := Time.get_ticks_usec()
		manager._physics_process(STEP)
		var usec := Time.get_ticks_usec() - start
		if not fired:
			continue
		_check(fired == 6, "unsynchronised volley")
		if triggers >= 4:
			samples.append(usec)
		triggers += 1
		var shots := get_nodes_in_group("player_attacks")
		_check(shots.size() == pellets * 6, "missing or stale projectile")
		for shot in shots:
			instances[shot.get_instance_id()] = true
			_check(shot.weapon == data and shot.distance_traveled == 0 and shot._hit_targets.is_empty(), "shot reset")
	for frame in 12:
		await physics_frame
	_check(not has_group("player_attacks"), "all short-range shots retired")
	_check(triggers == ceili(20.0 / cooldown - 0.00001), id + " cooldown drift")
	if not baseline:
		_check(instances.size() == 6 * pellets, "one reserve covers successive volleys")
	var count := triggers * 6 * pellets
	var loss: float = started - target.current_hp
	_check(is_equal_approx(loss, count * DamageCalculator.calculate_damage(data, 2, attrs)), id + " dropped or extra contacts")
	samples.sort()
	print("VOLLEY %s shots=%d instances=%d damage=%d median_us=%d p95_us=%d p99_us=%d" % [
		id, count, instances.size(), loss, samples[samples.size() >> 1],
		samples[ceili(samples.size() * 0.95) - 1], samples[ceili(samples.size() * 0.99) - 1]])
	for i in 6:
		manager.remove_weapon(0)

# 复用上一次射击的节点时不能残留碰撞、纹理、弹道或暴击来源。
func _check_reserve() -> void:
	manager.add_weapon(db.get_weapon_by_id("pistol"))
	target.position = Vector2(160, 0)
	manager._fire_weapon(0)
	var ball = get_first_node_in_group("player_attacks")
	var before: float = target.current_hp
	for frame in 6:
		await physics_frame
	_check(ball._rolling != null and ball._rolling.rotation != 0 and target.current_hp == before, "no ghost hit at previous position")
	for frame in 16:
		await physics_frame
	_check(target.current_hp == before - 7 and not has_group("player_attacks"), "one hit at new position")
	manager.remove_weapon(0)
	manager.add_weapon(db.get_weapon_by_id("laser_gun"))
	manager._fire_weapon(0)
	var beam = get_first_node_in_group("player_attacks")
	_check(beam == ball and beam._rolling == null and beam._shot == "bullet_laser"
			and beam.get_node("Sprite2D").rotation == 0 and beam._trail_length == 0 and beam._segment == 0,
			"non-rolling beam starts clean")
	# 模拟最后一击的受伤信号触发清场。
	target.damaged.connect(func(_loss): call_group("player_attacks", "queue_free"), CONNECT_ONE_SHOT)
	for frame in 22:
		await physics_frame
	_check(not is_instance_valid(beam) and manager._reserve.all(is_instance_valid), "wave cleanup is final")
	manager.remove_weapon(0)
	manager.add_weapon(db.get_weapon_by_id("shotgun"))
	target.position = Vector2(25, 0)
	for i in 18:
		manager._fire_weapon(0)
	_check(get_node_count_in_group("player_attacks") == 54, "reserve size never caps shots")
	for frame in 12:
		await physics_frame
	var stock: Array = manager._reserve.duplicate()
	_check(stock.size() == manager.MAX_RESERVE and not has_group("player_attacks"), "bounded, inactive reserve")
	var reused = stock[0]
	reused.max_range = 12
	reused.reset_flight()
	_check(reused.max_range == 600, "no stale range when next weapon lacks reach data")
	manager.free()
	_check(not stock.any(is_instance_valid), "no detached nodes after teardown")
