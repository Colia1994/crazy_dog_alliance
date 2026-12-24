extends SceneTree

# Test the real inventory sprites and projectile scenes together, including the left-facing barrel.
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var db := ItemDatabase.new()
	var stats := AttributeSystem.new()
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(db)
	arena.add_child(stats)
	var wm = load("res://scripts/core/weapon_manager.gd").new()
	arena.add_child(wm)
	wm.attribute_system = stats
	wm.set_physics_process(false)
	var target := Node2D.new()
	arena.add_child(target)
	wm.target_enemy = target
	var count := 0
	for weapon in db.get_all_weapons():
		if weapon.weapon_type != WeaponData.WeaponType.RANGED:
			continue
		count += 1
		for tier in 4:
			wm.position = Vector2(215, -130)
			var axis := Vector2.from_angle(tier * PI / 2 + 0.55)
			var reach := DamageCalculator.reach(weapon, tier, stats)
			target.position = wm.position + axis * (reach - 1)
			wm.add_weapon(weapon, tier)
			wm._fire_weapon(0)
			var sprite: Sprite2D = wm.weapon_sprites[0]
			var shot = get_first_node_in_group("player_attacks")
			var start: Vector2 = shot.global_position
			var end: Vector2 = start + shot.direction * shot.max_range
			_check(shot.direction.is_equal_approx(start.direction_to(target.position)), weapon.id + " target")
			_check(is_equal_approx(end.distance_to(wm.position), reach), weapon.id + " budget")
			if weapon.id in wm.MUZZLES:
				var tip: Vector2 = (wm.MUZZLES[weapon.id] - Vector2(48,48)) * sprite.texture.get_size() / 96
				if sprite.flip_v:
					tip.y *= -1
				var muzzle: Vector2 = wm.position + sprite.get_meta("base_pos") + sprite.transform.basis_xform(sprite.offset + tip)
				_check(start.distance_to(muzzle) < 0.01, weapon.id + " leaves muzzle")
			else:
				_check(is_equal_approx(start.distance_to(wm.position), 16), weapon.id + " leaves paw")
			wm.position += Vector2(80, 37)
			_check(shot.global_position == start, weapon.id + " independent movement")
			for attack in get_nodes_in_group("player_attacks"):
				attack.free()
			target.position = wm.position + sprite.get_meta("base_pos") + Vector2(2,0)
			wm._fire_weapon(0)
			shot = get_first_node_in_group("player_attacks")
			_check((target.global_position - shot.global_position).dot(shot.direction) >= 0, weapon.id + " close shot")
			for attack in get_nodes_in_group("player_attacks"):
				attack.free()
			wm.remove_weapon(0)
			await process_frame
	print("Weapon origins: ", count, " x 4, failures: ", failures)
	quit(int(failures != 0))
