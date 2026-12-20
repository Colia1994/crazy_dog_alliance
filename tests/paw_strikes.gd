extends SceneTree

var failures := 0
var db := ItemDatabase.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	root.add_child(db)
	for id in ["fist", "snow_claw", "spring_bone"]:
		await _strike(id)
	await _strike("fist", true)
	_preview()
	print("Paw strike checks failed: ", failures)
	quit(int(failures > 0))


func _enemy(at: Vector2, boss := false):
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	var data := EnemyData.new()
	if boss:
		data.enemy_type = EnemyData.EnemyType.BOSS
	data.base_hp = 100
	enemy.position = at
	current_scene.add_child(enemy)
	enemy.setup(data, GameEnums.DangerLevel.D0)
	enemy.set_physics_process(false)
	return enemy


func _strike(id: String, fast := false) -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	var player = load("res://scenes/characters/player.tscn").instantiate()
	arena.add_child(player)
	var weapon := db.get_weapon_by_id(id)
	var attrs: AttributeSystem = player.attribute_system
	if fast:
		attrs.add_modifier("test", GameEnums.Attribute.ATTACK_SPEED, 600)
	var front = _enemy(Vector2(0,-49))
	var boss = _enemy(Vector2(0,-76), true)
	var side = _enemy(Vector2(66,0))
	var behind = _enemy(Vector2(0,64))
	var normal_speed: float = front.speed
	var wm = player.weapon_manager
	wm.add_weapon(weapon)
	for frame in 3:
		await physics_frame
		if get_first_node_in_group("player_attacks"):
			break
	var hit = get_first_node_in_group("player_attacks")
	_check(hit != null and not wm.weapon_sprites[0].visible, id + " one physical attack, no floating icon")
	if hit == null:
		arena.free()
		return
	wm.set_physics_process(false)
	_check(hit.striker == player._runner and hit.direction == Vector2.UP, id + " forward aim")
	_check(hit._strike_phase() < 0 and front.current_hp == 100, id + " lift before contact")
	_check(hit.lifetime <= DamageCalculator.cooldown(weapon,0,attrs), id + " retract by next swing")
	if id != "spring_bone":
		_check(player._runner._strike_dir == Vector2.UP, id + " body follows the attack")
	paused = true
	for frame in 3:
		await process_frame
	_check(front.current_hp == 100 and not hit._resolved, id + " paused before contact")
	paused = false
	# physics_frame fires before physics callbacks. Observe the state after one tick.
	await physics_frame
	await process_frame
	var remaining := 100 - weapon.base_damage[0]
	_check(is_zero_approx(hit._strike_phase()) and front.current_hp == remaining, id + " contact on first hit tick")
	_check(boss.current_hp == remaining and boss._frost_left == 0 and boss.knockback_velocity == Vector2.ZERO,
			id + " boss takes damage without control")
	_check(side.current_hp == 100 and behind.current_hp == 100, id + " frontal strip only")
	_check(is_equal_approx(front.speed, normal_speed * (0.7 if id == "snow_claw" else 1.0)), id + " chill")
	if id == "spring_bone":
		_check(front.knockback_velocity == Vector2.UP * weapon.knockback[0], id + " spring impulse")
	await process_frame
	_check(hit._strike_phase() > 0, id + " retract after contact")
	for frame in 14:
		await physics_frame
	_check(not is_instance_valid(hit) and front.current_hp == remaining, id + " exactly one hit per swing")
	arena.free()


func _preview() -> void:
	var demo = load("res://scripts/ui/weapon_demo.gd").new()
	root.add_child(demo)
	for id in ["fist", "snow_claw", "fetch_disc", "snowball", "spring_bone"]:
		var weapon := db.get_weapon_by_id(id)
		var dog := weapon.owner_id if not weapon.owner_id.is_empty() else "well_rounded"
		demo.preview(dog,weapon)
		demo._process(0.53)
		_check(demo._runner._id == dog and demo._runner._strike_left == 0, id + " preview before contact")
		demo._process(0.02)
		_check((demo._runner._strike_left > 0) == (id in ["fist", "snow_claw"]), id + " preview contact")
		if id in ["fetch_disc", "snowball"]:
			var key := "bullet_disc" if id == "fetch_disc" else "bullet_snow"
			_check(demo._shot == root.get_node("SpriteGenerator").get_sprite(key), id + " matching projectile")
	demo.free()
