# godot --headless --fixed-fps 60 --script res://tests/roof_motion.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)


func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	var dog = game.player
	var rng: int = dog.attribute_system.combat_rng.state
	# Sky and vents never become obstacles. Splashes originate at the planted paw.
	dog.position = ArenaBorder.POOLS[0]
	for i in 14:
		dog._animate(1.0/60, Vector2.RIGHT * 200)
	_check(not dog._ripples.is_empty() and dog._prints.is_empty(), "running in water")
	for i in 30:
		dog._animate(1.0/60, Vector2.ZERO)
	_check(dog._ripples.is_empty() and dog.position == ArenaBorder.POOLS[0], "ripples expire without moving the dog")
	_check(not ArenaBorder.on_water(ArenaBorder.POOLS[1], ArenaBorder.FIELD)
		and ArenaBorder.on_water(ArenaBorder.POOLS[1], ArenaBorder.FULL_FIELD), "compact roof has only one pool")
	_check(rng == dog.attribute_system.combat_rng.state, "movement consumes no combat rolls")
	var spawner = game.spawner
	for id in ["basic", "tank", "fast", "ranged", "elite_ram", "elite_oracle", "boss"]:
		spawner._formation = [id] as Array[String]
		spawner._spawn_one()
		var mob = spawner._living.keys().back()
		mob.position = Vector2.ZERO
		dog.position = Vector2.RIGHT * 220
		mob._process(0.1)
		_check(mob._art.flip_h and mob.transform == Transform2D.IDENTITY, id + " faces right")
		dog.position = Vector2(-2, 31)
		mob._process(0.1)
		_check(mob._art.flip_h, id + " close facing stable")
		dog.position = Vector2.LEFT * 220
		mob._process(0.1)
		_check(not mob._art.flip_h and mob.transform == Transform2D.IDENTITY, id + " faces left")
		if id == "ranged":
			mob._cast_time = 0.3
			mob._strike_position = Vector2.RIGHT * 220
		elif id.begins_with("elite"):
			dog.position = Vector2.RIGHT * 220
			mob._lock_attack()
			dog.position = Vector2.LEFT * 220
		elif id == "boss":
			mob._phase = mob.BossPhase.WINDUP
			mob._dash_end = Vector2.RIGHT * 220
		else:
			continue
		mob._process(0.04)
		_check(mob._art.flip_h, id + " faces locked attack even when player crosses")
	print("Roof motion checks failed: ", failures)
	quit(int(failures > 0))
