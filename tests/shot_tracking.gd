# godot --headless --fixed-fps 60 --script res://tests/shot_tracking.gd
extends SceneTree

const ENEMY := "res://scenes/enemies/enemy_base.tscn"
var db := ItemDatabase.new()
var stats := AttributeSystem.new()
var wm
var failed := 0
var landed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(db)
	arena.add_child(stats)
	wm = load("res://scripts/core/weapon_manager.gd").new()
	wm.attribute_system = stats
	arena.add_child(wm)
	wm.set_physics_process(false)
	# 两个方向都要验证，特别是贴着上沿的左向枪口。
	for lateral in [122, 308]:
		landed = 0
		for id in ["pistol", "shotgun", "laser_gun", "revolver", "rubber_ball", "fetch_disc", "gear_hound", "rivet_gun"]:
			for side in [-1, 1]:
				await _crossing(id, side, lateral)
		print("Crossing shots at %d px/s landed: %d/16" % [lateral, landed])
	await _moving_bounce()
	await _recoil()
	await _bounded_aim()
	print("Shot tracking failures: ", failed)
	quit(int(failed != 0))


func _enemy(pos: Vector2, velocity: Vector2):
	var enemy = load(ENEMY).instantiate()
	current_scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.position = pos
	enemy.current_hp = 500
	enemy.velocity = velocity
	return enemy


func _release(id: String):
	wm.add_weapon(db.get_weapon_by_id(id))
	var before := stats.combat_rng.state
	wm._physics_process(1.0 / 60)
	_check(stats.combat_rng.state == before, "aim must not reroll combat")
	return get_first_node_in_group("player_attacks")


func _clear() -> void:
	wm.remove_weapon(0)
	call_group("enemies", "retire")
	call_group("player_attacks", "queue_free")
	await physics_frame
	await process_frame


func _crossing(id: String, side: int, lateral: int) -> void:
	var enemy = _enemy(Vector2(131 * side, 0), Vector2(0, lateral * side))
	var shot = _release(id)
	var start: Vector2 = shot.position
	var dir: Vector2 = shot.direction
	if id in wm.MUZZLES:
		var gun: Sprite2D = wm.weapon_sprites[0]
		var tilt: float = wm.SHOTGUN_TILT * side if id == "shotgun" else 0
		_check(dir.is_equal_approx(Vector2.from_angle(gun.rotation - tilt)), id + " barrel and launch disagree")
	var relative_velocity: Vector2 = dir * shot.speed - enemy.velocity
	var distance: Vector2 = enemy.position - start
	var time := distance.dot(relative_velocity) / relative_velocity.length_squared()
	_check(time > 0.0 and (distance - time * relative_velocity).length() < 0.1, id + " did not aim ahead")
	for i in 36:
		await physics_frame
		enemy.position += enemy.velocity / 60
		if enemy.current_hp < 500:
			landed += 1
			break
	_check(enemy.current_hp < 500, id + " missed crossing target")
	await _clear()


func _moving_bounce() -> void:
	var first = _enemy(Vector2(55, 0), Vector2.ZERO)
	var next = _enemy(Vector2(33, 120), Vector2(125, 0))
	var shot = _release("rubber_ball")
	var turned := false
	for i in 35:
		await physics_frame
		next.position += next.velocity / 60
		if not turned and first.current_hp < 500 and is_instance_valid(shot):
			turned = true
			_check(shot.direction.x > 0.13, "bounce must lead the second runner")
			_check(shot._incoming_trail > shot._trail_length
					and shot.direction.rotated(shot._incoming_angle).is_equal_approx(Vector2.RIGHT),
					"entry trail must stay on its original course")
	_check(turned and first.current_hp == 492 and next.current_hp == 492, "bounce did not connect")
	await _clear()


func _recoil() -> void:
	var pivot := Vector2.UP * float(wm.WEAPON_ORBIT_RADIUS)
	var enemy = _enemy(pivot + Vector2.LEFT * 2, Vector2(0, 120))
	var shot = _release("revolver")
	var gun: Sprite2D = wm.weapon_sprites[0]
	_check(shot.position.is_equal_approx(pivot) and shot.direction.is_equal_approx(Vector2.LEFT), "point-blank muzzle overshot")
	var tip := gun.position + Vector2.LEFT * float(gun.get_meta("barrel"))
	_check(tip.is_equal_approx(pivot + Vector2.RIGHT * float(wm.RECOIL.revolver)), "gun poked through target")
	wm.target_enemy = null
	wm._physics_process(1.0 / 60)
	_check(gun.flip_v and not gun.position.is_equal_approx(pivot), "recoil snapped to idle on the first frame")
	for i in 6:
		await physics_frame
		wm._physics_process(1.0 / 60)
	_check(enemy.current_hp < 500, "missed on top of barrel")
	_check(wm.weapons[0].kick_left == 0 and gun.position.is_equal_approx(pivot), "recoil must return to rest")
	await _clear()


func _bounded_aim() -> void:
	var enemy = _enemy(Vector2.RIGHT * 330, Vector2.DOWN * 900)
	var shot = _release("star_bow")
	var axis: Vector2 = shot.direction
	var pivot := Vector2.UP * float(wm.WEAPON_ORBIT_RADIUS)
	# 限制预瞄距离。击退、冲锋等短暂加速不能把武器拖向远处。
	var meeting: Vector2 = pivot + axis * (enemy.position.x / axis.x)
	_check(meeting.y <= 210.0 * 0.36 + 0.01, "unbounded lead")
	enemy.velocity = Vector2.UP * 300
	for i in 3:
		await physics_frame
	_check(shot.direction == axis, "projectile changed direction after firing")
	await _clear()
