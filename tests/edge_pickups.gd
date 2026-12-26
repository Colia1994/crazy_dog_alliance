extends SceneTree

const STEP := 1.0 / 60.0
var failures := 0
var received := Vector2i.ZERO
var half: Vector2


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(message)


func _run() -> void:
	await _test_field("well_rounded", ArenaBorder.FULL_FIELD)
	await _test_field("brawler", ArenaBorder.FIELD)
	print("Edge pickups failed: ", failures)
	quit(int(failures > 0))


func _test_field(id: String, field: Rect2) -> void:
	half = field.end
	paused = false
	var manager := root.get_node("GameManager")
	manager.go_to_character_select()
	await scene_changed
	current_scene.set_run_seed(218)
	current_scene._buttons_by_id[id].pressed.emit()
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	var game = current_scene
	_check(game.player.field == field, "selected field for " + id)
	game.spawner.set_physics_process(false)
	_check(game.player.get_pickup_radius() == 60, "standard pickup radius")
	game.player.materials_collected.connect(func(n: int): received.x += n)
	game.player.xp_collected.connect(func(n: int): received.y += n)
	var rng := RandomNumberGenerator.new()
	rng.state = manager.loot_motion.state
	await _kill(game, Vector2(210, 130), Vector2.ZERO, rng)
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			var side := Vector2(x, y)
			if side == Vector2.ZERO:
				continue
			for margin in [-24, 100]:
				await _kill(game, side * (half + Vector2.ONE * margin), side, rng)
	# 额外一对不靠近狗狗，只在波末回收。
	await _kill(game, Vector2(half.x + 80, 120), Vector2.RIGHT, rng, true)
	_check(rng.state == manager.loot_motion.state, "edge correction must not reroll the bounce")


func _kill(game, origin: Vector2, side: Vector2, rng: RandomNumberGenerator, wave_end := false) -> void:
	game.player.position = Vector2.ZERO
	game.spawner._spawn_one()
	var enemy = game.spawner._living.keys().back()
	enemy.global_position = origin
	var expected := received + Vector2i(enemy._material_yield, enemy.xp_value)
	enemy.take_damage(enemy.current_hp)
	# 死亡信号在生成两枚掉落后发出，此时还没推进第一帧弹射。
	await enemy.died
	var drops := get_nodes_in_group("drops")
	_check(drops.size() == 2, "material and XP at %s" % origin)
	for drop in drops:
		var velocity := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 120.0)
		_check(drop.field == game.player.field, "enemy drops use the active field")
		var limit := half - Vector2(16, 16)
		_check(drop.global_position == origin.clamp(-limit, limit), "nearest safe landing from %s" % origin)
		if side == Vector2.ZERO:
			_check(drop.global_position == origin and drop._bounce_velocity.is_equal_approx(velocity),
					"unchanged in-field spawn and bounce")
		else:
			drop._bounce_velocity = side.normalized() * 120.0
		var inside := true
		for frame in 25:
			drop._physics_process(STEP)
			var pos: Vector2 = drop.global_position
			inside = inside and pos == pos.clamp(-limit, limit)
		_check(inside, "unreachable drop from %s landed at %s" % [origin, drop.global_position])
		if side.x != 0:
			_check(drop.global_position.x * side.x < limit.x, "horizontal rebound")
		if side.y != 0:
			_check(drop.global_position.y * side.y < limit.y, "vertical rebound")
	if wave_end:
		game.wave_manager._complete_wave()
	else:
		game.player.position = origin.clamp(-half, half)
		for drop in drops:
			for frame in 8:
				drop._physics_process(STEP)
	_check(received == expected, "both pickups credited at %s" % origin)
	game.wave_manager._collect_remaining_drops()
	_check(received == expected, "no double credit at %s" % origin)
	await process_frame
