# godot --headless --fixed-fps 60 --script res://tests/orbit_cost.gd
# 六把同阶武器同时开火，63 个索敌候选。分别计冷却步和齐射步，不含引擎物理与 GPU。
extends SceneTree

class Decoy extends Node2D:
	var current_hp := 1

const STEP := 1.0 / 60.0
const FRAMES := 900

var attrs := AttributeSystem.new()
var db := ItemDatabase.new()
var manager
var target
var fired := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		if failures <= 4:
			push_error(what)


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(attrs)
	arena.add_child(db)
	for i in 62:
		var other := Decoy.new()
		other.position = Vector2.from_angle(i * 0.67) * (410 - i)
		arena.add_child(other)
		other.add_to_group("enemies")
	target = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	arena.add_child(target)
	target.position = Vector2(25, 0)
	target.set_physics_process(false)
	target.current_hp = 100000.0
	manager = load("res://scripts/core/weapon_manager.gd").new()
	arena.add_child(manager)
	manager.attribute_system = attrs
	manager.set_physics_process(false)
	manager.weapon_fired.connect(func(_index): fired += 1)
	attrs.add_modifier("fast", GameEnums.Attribute.ATTACK_SPEED, 100)
	await _measure("smg", 1)
	await _measure("shotgun", 3)
	_retarget()
	print("Orbit failures: ", failures)
	quit(int(failures > 0))


func _measure(id: String, pellets: int) -> void:
	var weapon := db.get_weapon_by_id(id)
	for i in 6:
		manager.add_weapon(weapon, 2)
	var before: float = target.current_hp
	var charging := PackedInt64Array()
	var volleys := PackedInt64Array()
	var rounds := 0
	for frame in FRAMES:
		await physics_frame
		fired = 0
		var start := Time.get_ticks_usec()
		manager._physics_process(STEP)
		var elapsed := Time.get_ticks_usec() - start
		if fired:
			_check(fired == 6 and manager.target_enemy == target, "one target per volley")
			rounds += 1
		if frame >= 60:
			if fired:
				volleys.append(elapsed)
			else:
				charging.append(elapsed)
	for i in 15:
		await physics_frame
	var shots := rounds * 6 * pellets
	var damage: float = before - target.current_hp
	_check(rounds == ceili(FRAMES * STEP / DamageCalculator.cooldown(weapon, 2, attrs) - 1e-9), "fire cadence")
	_check(damage == shots * DamageCalculator.calculate_damage(weapon, 2, attrs), "no lost or repeated hits")
	charging.sort()
	volleys.sort()
	print("ORBIT %s shots=%d damage=%d cooldown_us=%d cooldown95_us=%d volley_us=%d volley95_us=%d" % [
			id, shots, damage, charging[charging.size() >> 1], charging[ceili(0.95 * charging.size()) - 1],
			volleys[volleys.size() >> 1], volleys[ceili(0.95 * volleys.size()) - 1]])
	for i in 6:
		manager.remove_weapon(0)


func _retarget() -> void:
	var other := Decoy.new()
	other.position = Vector2.LEFT * 80
	current_scene.add_child(other)
	other.add_to_group("enemies")
	for i in 6:
		manager.add_weapon(db.get_weapon_by_id("smg"), 2)
	manager._physics_process(STEP)
	call_group("player_attacks", "queue_free")
	target.queue_free()
	for frame in 3:
		manager._physics_process(STEP)
	# 改变攻速后，显示亮度仍由准确的当下冷却决定。
	attrs.remove_all_from_source("fast")
	manager._physics_process(STEP)
	var cooled: float = manager.weapons[0].cooldown_remaining
	var duration := DamageCalculator.cooldown(db.get_weapon_by_id("smg"), 2, attrs)
	var expected := 1.0 - 0.55 * cooled / duration
	_check(is_equal_approx(manager.weapon_sprites[0].modulate.r, expected), "live cooldown display")
	fired = 0
	manager._physics_process(STEP)
	_check(fired == 6 and manager.target_enemy == other, "reacquire surviving enemy")
	for shot in get_nodes_in_group("player_attacks"):
		if not shot.is_queued_for_deletion():
			_check(shot.direction.x < 0, "no shots at retired target")
