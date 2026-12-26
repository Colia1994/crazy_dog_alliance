# godot --headless --fixed-fps 60 --script res://tests/melee_order.gd
extends SceneTree

class Target extends StaticBody2D:
	var id: int
	var hits: Array

	func take_damage(amount: float, _axis := Vector2.ZERO, _force := 0.0) -> void:
		hits.append([id, amount])


func _initialize() -> void:
	_run.call_deferred()


func _shape(parent: CollisionObject2D) -> void:
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	parent.add_child(shape)


func _run() -> void:
	var db := ItemDatabase.new()
	var attrs := AttributeSystem.new()
	var arena := Node2D.new()
	for node in [db, attrs, arena]:
		root.add_child(node)
	var hits := []
	var positions := [55, 10, 15, 5, 20, 15, 905, 910]
	for i in positions.size():
		var target := Target.new()
		target.id = i
		target.hits = hits
		target.position.x = positions[i]
		target.add_to_group("enemies")
		target.collision_layer = 0 if i in [5, 7] else 2
		_shape(target)
		arena.add_child(target)
		if i != 1:
			var area := Area2D.new()
			area.collision_layer = 2
			_shape(area)
			target.add_child(area)
	# 5 和 7 都只能通过子受击区命中，但在各自的挥击范围内最早。2 与 5 等距。
	arena.move_child(arena.get_child(5), 0)
	arena.move_child(arena.get_child(7), 0)
	var order := {"knife":[5, 0, 1, 2, 3, 4], "sword":[7, 6],
			"tesla_coil":[3, 1, 5, 2], "storm_lantern":[3, 1, 5, 2, 4, 0]}
	var attacks := []
	for id in order:
		var attack = load("res://scenes/weapons/melee_attack.tscn").instantiate()
		attack.position.x = 900 if id == "sword" else 0
		arena.add_child(attack)
		attack.set_physics_process(false)
		attack.setup(Vector2.RIGHT, db.get_weapon_by_id(id), 2, attrs)
		attack.crit_chance_total = 0.5
		attacks.append(attack)
	for frame in 3:
		await physics_frame
	var oracle := RandomNumberGenerator.new()
	oracle.seed = 126
	attrs.combat_rng.seed = oracle.seed
	var failures := 0
	for attack in attacks:
		hits.clear()
		attack._resolve_hits()
		var expected := []
		for target_id in order[attack.weapon.id]:
			var mult: float = attack.crit_multiplier if oracle.randf() < 0.5 else 1.0
			expected.append([target_id, attack.damage * mult])
		if hits != expected or attrs.combat_rng.state != oracle.state:
			failures += 1
			push_error("%s expected %s, got %s" % [attack.weapon.id, expected, hits])
	print("Melee order failures: ", failures)
	quit(int(failures > 0))
