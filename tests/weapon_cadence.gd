extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/weapon_cadence.gd
const STEP := 1.0 / 60.0
const SECONDS := 12
var manager
var attrs := AttributeSystem.new()
var db := ItemDatabase.new()
var enemy
var shots := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(attrs)
	arena.add_child(db)
	enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	arena.add_child(enemy)
	enemy.position = Vector2(24, 0)
	enemy.current_hp = 100000
	enemy.set_physics_process(false)
	manager = load("res://scripts/core/weapon_manager.gd").new()
	arena.add_child(manager)
	manager.attribute_system = attrs
	manager.weapon_fired.connect(func(_i): shots += 1)
	await physics_frame
	attrs.add_modifier("speed", GameEnums.Attribute.ATTACK_SPEED, 30)
	var before := await _measure_smg()
	attrs.apply_item_bonuses(db.get_item_by_id("coffee"))
	var after := await _measure_smg()
	_check(after > before, "coffee should raise sustained damage at +30% attack speed")
	attrs.add_modifier("cap", GameEnums.Attribute.ATTACK_SPEED, 500)
	manager.add_weapon(db.get_weapon_by_id("impact_drill"), 3)
	shots = 0
	for frame in 60 * SECONDS:
		await physics_frame
	_check(shots == 150, "special weapon at 0.08s cooldown should fire 150 times in 12 seconds")
	await _check_interruptions()
	print("Weapon cadence failures: ", failures)
	quit(int(failures > 0))


func _measure_smg() -> float:
	var smg := db.get_weapon_by_id("smg")
	manager.add_weapon(smg, 3)
	var start_hp: float = enemy.current_hp
	shots = 0
	for frame in 60 * SECONDS:
		await physics_frame
	manager.remove_weapon(0)
	for frame in 6:
		await physics_frame
	var dps: float = (start_hp - enemy.current_hp) / SECONDS
	var preview := DamageCalculator.calculate_dps(smg, 3, attrs)
	print("SMG in %ds: %d shots, %.3f DPS, %.3f preview" % [SECONDS, shots, dps, preview])
	_check(is_equal_approx(dps, preview), "continuous shots should match the preview")
	return dps


func _check_interruptions() -> void:
	shots = 0
	await physics_frame
	var slot = manager.weapons[0]
	var remaining: float = slot.cooldown_remaining
	_check(shots == 1 and is_equal_approx(remaining, 0.08), "start at a fresh attack")
	paused = true
	for frame in 12:
		await physics_frame
	_check(slot.cooldown_remaining == remaining, "pausing freezes cooldown")
	paused = false
	manager.set_physics_process(false)
	manager.target_enemy = Node2D.new()
	current_scene.add_child(manager.target_enemy)
	manager._tick_weapons(STEP)
	_check(shots == 1 and is_equal_approx(slot.cooldown_remaining, remaining - STEP),
			"switching targets does not reset the current cooldown")
	manager.target_enemy = null
	for frame in 60:
		manager._tick_weapons(STEP)
	_check(shots == 1 and slot.cooldown_remaining == 0, "no target cannot bank shots")
	manager.target_enemy = enemy
	manager._tick_weapons(STEP)
	_check(shots == 2 and slot.cooldown_remaining == 0.08, "first shot spends a full cooldown")
	enemy.position = Vector2(800, 0)
	for frame in 60:
		manager._tick_weapons(STEP)
	_check(shots == 2 and slot.cooldown_remaining == 0, "out-of-range time cannot bank shots")
	enemy.position = Vector2(24, 0)
	manager._tick_weapons(0)
	manager._tick_weapons(2.0)
	manager._tick_weapons(0)
	_check(shots == 4 and slot.cooldown_remaining == 0.08, "a long tick fires at most once")
