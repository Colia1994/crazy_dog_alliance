# godot --headless --fixed-fps 60 --script res://tests/encounter_warmup.gd
extends SceneTree

var game
var sprites: Dictionary
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _shop(wave: int) -> void:
	game._start_wave(wave)
	game._enter_shop()
	_check(paused and game.shop_ui.visible, "shop at wave %d" % wave)


func _encounter(wave: int, id: String) -> void:
	var key := "enemy_" + id
	_shop(wave - 1)
	var spawner = game.spawner
	var formation: int = spawner._formation_rng.state
	var position: int = spawner._position_rng.state
	var loot: int = spawner._loot_rng.state
	_check(not sprites.has(key), "cold shop entry " + id)
	await process_frame
	_check(not sprites.has(key), "no generation on first frame " + id)
	await create_timer(0.36).timeout
	var prepared = sprites.get(key)
	_check(prepared != null, "next encounter prepared " + id)
	_check(formation == spawner._formation_rng.state and position == spawner._position_rng.state
			and loot == spawner._loot_rng.state, "preview must not advance spawn streams")
	game.shop_ui.next_wave_pressed.emit()
	var mob
	for i in 18:
		if not spawner._living.is_empty():
			mob = spawner._living.keys().back()
			if mob.enemy_data.id == id:
				break
		spawner._spawn_one()
	_check(mob != null and mob.enemy_data.id == id and mob._art.texture == prepared,
			"live spawn reuses the prepared sprite " + id)
	spawner.clear_wave()
	await process_frame


func _run() -> void:
	var gm := root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.start_new_game(null, 0, 12345, "shotgun")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	sprites = root.get_node("SpriteGenerator").sprites
	_shop(8)
	await create_timer(0.36).timeout
	_check(not sprites.has("enemy_elite_ram") and not sprites.has("enemy_elite_oracle")
			and not sprites.has("enemy_boss"), "normal wave and startup stay cold")

	_shop(9)
	game.shop_ui.next_wave_pressed.emit()
	await create_timer(0.36).timeout
	_check(not sprites.has("enemy_elite_ram"), "early start cancels the pending task")
	_shop(9)
	game._pause_game(game.shop_ui)
	await create_timer(0.36).timeout
	_check(not sprites.has("enemy_elite_ram"), "do not prepare over the pause menu")
	game._resume_game()
	await create_timer(0.36).timeout
	_check(sprites.has("enemy_elite_ram") and not sprites.has("enemy_elite_oracle")
			and not sprites.has("enemy_boss"), "resume prepares only the upcoming encounter")

	for reselect in [false, true]:
		_shop(11)
		var old = weakref(game)
		game._new_run(reselect)
		await scene_changed
		await create_timer(0.36).timeout
		_check(old.get_ref() == null and not sprites.has("enemy_elite_oracle"),
				"release scene and pending work on restart or return")
		if reselect:
			gm.start_new_game(null, 0, 12345, "shotgun")
			gm.go_to_game()
			await scene_changed
		game = current_scene

	await _encounter(12, "elite_oracle")
	_check(not sprites.has("enemy_boss"), "boss not needed on wave 12")
	await _encounter(20, "boss")
	# 在独立测试进程中模拟没有主线缓存的无尽局。
	for id in ["elite_ram", "elite_oracle", "boss"]:
		sprites.erase("enemy_" + id)
	await _encounter(23, "elite_ram")
	await _encounter(24, "elite_oracle")
	await _encounter(25, "boss")
	print("Encounter warmup failures: ", failures)
	quit(int(failures != 0))
