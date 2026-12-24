extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/snack_attacks.gd
class Snack extends Area2D:
	var current_hp := 100.0
	var hits := 0

	func take_damage(amount: float) -> void:
		current_hp -= amount
		hits += 1


var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var manager
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(db)
	root.add_child(attrs)
	attrs.add_modifier("test", GameEnums.Attribute.CRIT_CHANCE, 100)
	for scenario in [_priority, _paw, _frost, _coil, _pistol, _disc, _rocket]:
		var arena := Node2D.new()
		root.add_child(arena)
		current_scene = arena
		manager = load("res://scripts/core/weapon_manager.gd").new()
		arena.add_child(manager)
		manager.attribute_system = attrs
		# 只开火一次，让近战和弹丸在正常的物理帧内完成碰撞。
		manager.weapon_fired.connect(func(_index): manager.set_physics_process(false))
		attrs.combat_rng.seed = 4381
		await scenario.call()
		arena.queue_free()
		await process_frame
	print("Snack attack failures: ", failures)
	quit(int(failures > 0))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _snack(x: float, y := 0.0) -> Snack:
	var tree := Snack.new()
	tree.position = Vector2(x, y)
	tree.collision_layer = 2
	tree.collision_mask = 0
	tree.monitoring = false
	tree.monitorable = true
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 8
	tree.add_child(shape)
	tree.add_to_group("snack_trees")
	current_scene.add_child(tree)
	return tree


func _enemy(x: float, y := 0.0):
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	enemy.position = Vector2(x, y)
	current_scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.current_hp = 100
	return enemy


func _fire(id: String, enemy_hits: int) -> void:
	manager.add_weapon(db.get_weapon_by_id(id))
	for frame in 30:
		await physics_frame
	var expected := RandomNumberGenerator.new()
	expected.seed = 4381
	for i in enemy_hits:
		expected.randf()
	_check(attrs.combat_rng.state == expected.state, id + " only rolls for enemies")


func _priority() -> void:
	var tree := _snack(136)
	manager._update_target()
	_check(manager.target_enemy == null, "ignore distant trees alone")
	var enemy = _enemy(160)
	manager._update_target()
	_check(manager.target_enemy == enemy, "distant trees never steal aim")
	tree.position.x = 135
	manager._update_target()
	_check(manager.target_enemy == tree, "tree at the distance limit")
	enemy.position.x = 135
	manager._update_target()
	_check(manager.target_enemy == enemy, "enemy wins a tie")
	enemy.position.x = 100
	var near := _snack(20)
	manager._update_target()
	_check(manager.target_enemy == near, "closest living tree")
	near.current_hp = 0
	manager._update_target()
	_check(manager.target_enemy == enemy, "ignore felled trees")
	near.current_hp = 1
	near.queue_free()
	manager._update_target()
	_check(manager.target_enemy == enemy, "ignore retiring trees")


func _paw() -> void:
	var tree := _snack(40)
	var side := _snack(0, 60)
	await _fire("fist", 0)
	_check(tree.hits == 1 and tree.current_hp == 92 and side.hits == 0, "one noncritical forward claw")


func _frost() -> void:
	_enemy(40)
	var tree := _snack(-120)
	var far := _snack(-180)
	await _fire("frost_bell", 1)
	_check(tree.hits == 1 and tree.current_hp == 91 and far.hits == 0, "elemental area coverage")


func _coil() -> void:
	var tree := _snack(20)
	var targets := [_enemy(40), _enemy(60), _enemy(80), _enemy(100)]
	var fifth = _enemy(120)
	await _fire("tesla_coil", 4)
	_check(tree.hits == 1 and tree.current_hp == 90, "coil damages the tree")
	for enemy in targets:
		_check(enemy.current_hp == 80, "coil retains all four enemy slots")
	_check(fifth.current_hp == 100, "coil still capped at four enemies")


func _pistol() -> void:
	var tree := _snack(140)
	var enemy = _enemy(170)
	await _fire("pistol", 1)
	_check(tree.hits == 1 and tree.current_hp == 93 and enemy.current_hp == 86,
			"pistol passes through a tree outside aim distance")


func _disc() -> void:
	var tree := _snack(36)
	var targets := [_enemy(85), _enemy(128), _enemy(128, 72)]
	await _fire("fetch_disc", 3)
	_check(tree.hits == 1, "disc strikes tree on its way")
	for enemy in targets:
		_check(enemy.current_hp == 80, "tree preserves pierce and bounce")


func _rocket() -> void:
	# 发射筒位于玩家上方，树与后排敌人应沿枪口射线对齐。
	var y: float = -manager.WEAPON_ORBIT_RADIUS
	var direct := _snack(40, y)
	var enemy = _enemy(86, y)
	var splash := _snack(86, y + 40)
	var far := _snack(86, y + 77)
	await _fire("rocket_launcher", 1)
	_check(enemy.current_hp == 58, "critical rocket hits the enemy behind a tree")
	_check(direct.hits == 1 and direct.current_hp == 79, "direct hit and splash only count once")
	_check(splash.hits == 1 and splash.current_hp == 89.5 and far.hits == 0, "noncritical half splash inside radius")
