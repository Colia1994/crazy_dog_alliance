extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	var manager := root.get_node("GameManager")
	manager.go_to_character_select()
	await scene_changed
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	var game = current_scene
	var feedback = game._feedback
	var player = game.player
	game.spawner._formation.append("tank")
	game.spawner._spawn_one()
	var enemy = game.spawner._living.keys()[0]
	enemy.position = Vector2(200, 200)
	var hp: float = enemy.current_hp
	var body: Transform2D = enemy.transform
	var art := enemy.get_node("Sprite2D") as Sprite2D
	_check(art.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "smooth enemy")
	enemy.take_weapon_hit(4, Vector2(-3, 0), 0, true, "frost_bell")
	var impact = feedback._impacts[0]
	_check(impact.critical and impact.axis == Vector2.LEFT and impact.amount == 4, "actual critical and attack direction")
	_check(impact.spark != feedback._spark_color("flamethrower"), "elemental sparks")
	var state: int = player.attribute_system.combat_rng.state
	enemy._process(0.02)
	_check(art.position.x < -2 and art.modulate.r > 1.0, "flash and recoil")
	_check(enemy.transform == body and enemy.current_hp == hp - 4 and enemy.knockback_velocity == Vector2.ZERO,
			"no extra damage, movement or knockback")
	enemy._process(0.20)
	_check(art.modulate == Color.WHITE and art.position.x == 0, "recoil settles")
	_check(player.attribute_system.combat_rng.state == state, "no combat random draw")
	enemy.take_damage(1)
	_check(feedback._impacts.size() == 2 and not feedback._impacts[1].critical, "normal hits cannot inherit a critical")
	_check(feedback._impacts[1].offset != impact.offset, "separate nearby labels")
	enemy.take_damage(hp)
	_check(feedback._impacts[1].kind == feedback.Kind.KILL, "lethal feedback")
	var at: Vector2 = player.position
	player.take_damage(2)
	player._animate(0.02)
	var sprite: Sprite2D = player.get_node("Sprite2D")
	_check(feedback._impacts.back().kind == feedback.Kind.PLAYER and sprite.position.y < -6, "player hit reaction")
	_check(sprite.z_index > player.weapon_manager.weapon_sprites[0].z_index, "preserve face during swing")
	player.take_damage(2)
	_check(feedback._impacts.back().amount == 2, "invulnerable contact creates no extra indicator")
	player._animate(0.2)
	_check(player.position == at and player._hurt_left == 0, "player recoil is cosmetic")
	# 击杀的掉落与死亡信号会延迟到物理查询结束。
	await process_frame
	var drops := get_nodes_in_group("drops")
	_check(drops.size() == 2, "tank dropped material and experience")
	for drop in drops:
		var icon := drop.get_node("Sprite2D") as Sprite2D
		_check(icon.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				and icon.texture.get_size() * icon.scale == Vector2(18, 18), "filtered drop with original footprint")
	feedback._process(1.0)
	_check(feedback._impacts.is_empty() and not feedback.is_processing(), "feedback goes idle")
	print("Impact checks failed: ", failures)
	quit(int(failures > 0))
