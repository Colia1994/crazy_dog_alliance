extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/snack_trees.gd
var failures := 0
var game
var gm
var tree_script
var examples := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	tree_script = load("res://scripts/core/snack_tree.gd")
	gm = root.get_node("GameManager")
	change_scene_to_file(gm.CHARACTER_SELECT_SCENE)
	await scene_changed
	current_scene.set_run_seed(218)
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	game = current_scene
	_check_rolls()
	await _claw_harvest()
	await _gold()
	await _fruit()
	await _cleanup()
	print("Snack tree failures: ", failures)
	quit(int(failures != 0))


func _check_rolls() -> void:
	var locations := {}
	var times := {}
	for run_id in range(218, 258):
		var first: Dictionary = tree_script.plan(run_id, 1, 24.0)
		_check(first.kind == 0, "teach material tree first")
		locations[first.spot] = true
		times[first.remaining] = true
		for start in [2, 8, 14]:
			var bag := []
			for wave in range(start, start + 6):
				var roll: Dictionary = tree_script.plan(run_id, wave, 60.0)
				_check(roll == tree_script.plan(run_id, wave, 60.0), "repeatable wave")
				bag.append(roll.get("kind", -1))
				if roll.is_empty():
					continue
				if run_id == 218 and not roll.paired:
					examples[roll.kind] = wave
				_check(ArenaBorder.FIELD.grow(-60).has_point(roll.spot), "reachable spawn")
				_check(roll.remaining >= 21 and roll.remaining <= 45, "approach time")
			bag.sort()
			_check(bag == [-1, 0, 0, 1, 1, 2], "no rare-tree drought or jackpot streak")
		_check(tree_script.plan(run_id, 20, 90.0).is_empty(), "boss arena stays clear")
	_check(locations.size() > 34 and times.size() > 34, "position and timing vary across seeds")


func _spawn(wave: int):
	game._start_wave(wave)
	game.spawner.set_physics_process(false)
	var roll: Dictionary = game._tree_roll
	game._on_wave_timer_updated(roll.remaining + 0.1)
	_check(not has_group("snack_trees"), "wait until rolled time")
	game._on_wave_timer_updated(roll.remaining)
	game._on_wave_timer_updated(roll.remaining - 0.1)
	_check(get_node_count_in_group("snack_trees") == 1, "one tree at a time")
	var tree = get_first_node_in_group("snack_trees")
	_check(tree.position.distance_to(game.player.position) >= 170, "no spawning under the dog")
	_check(not tree.is_in_group("enemies") and game.spawner.get_alive_count() == 0, "no enemy budget")
	return tree


func _claw_harvest() -> void:
	var roll: Dictionary = game._tree_roll
	var tree = _spawn(1)
	_check("贴近" in game.hud._wave_banner.text, "explain the first tree")
	_check(game.player.weapon_manager.weapons[0].data.id == "fist", "real starting claws")
	var coins: int = game.economy_manager.get_materials()
	var rng_state: int = game.player.attribute_system.combat_rng.state
	var loot_state: int = gm.loot_motion.state
	game.player.position = tree.position - Vector2(50, 0)
	for i in 120:
		await physics_frame
		if game.economy_manager.get_materials() > coins:
			break
	_check(not has_group("snack_trees"), "auto claws break the tree")
	_check(game.economy_manager.get_materials() == coins + roll.value, "magnet collects the rolled reward once")
	_check(gm.enemies_killed == 0, "no fake kills")
	_check(game.player.attribute_system.combat_rng.state == rng_state and gm.loot_motion.state == loot_state,
			"no enemy combat or loot randomness consumed")
	await process_frame


func _gold() -> void:
	var tree = _spawn(examples[2])
	var spot: Vector2 = tree.position
	var roll: Dictionary = tree_script.plan(218, examples[2], game.wave_manager.get_current_wave_data().duration)
	var coins: int = game.economy_manager.get_materials()
	var xp: int = game.level_up_manager.get_current_xp()
	tree.take_damage(1)
	_check(tree.current_hp == roll.hp - 1 and not has_group("drops"), "no loot before break")
	tree.take_damage(roll.hp)
	tree.take_damage(roll.hp)
	await process_frame
	var banner: Label = game.hud._wave_banner
	_check("捡金骨" in banner.text and banner.size.x <= 184, "explain before granting a jackpot")
	_check(get_node_count_in_group("drops") == 1, "one biscuit despite simultaneous hits")
	_check(game.economy_manager.get_materials() == coins and game.level_up_manager.get_current_xp() == xp,
			"no automatic jackpot for a distant shot")
	game.player.position = spot
	for i in 12:
		await physics_frame
	_check(game.economy_manager.get_materials() == coins + roll.value, "biscuit materials")
	_check(game.level_up_manager.get_current_xp() == xp + roll.bonus_xp, "biscuit XP")
	await process_frame
	_check("材料" in banner.text and "经验" in banner.text and banner.size.x <= 184, "gold reward fits")


func _fruit() -> void:
	var tree = _spawn(examples[1])
	var fruit_spot: Vector2 = tree.position
	game.player.current_hp -= 7
	var hp: float = game.player.current_hp
	tree.take_damage(tree.current_hp)
	await process_frame
	_check("捡果" in game.hud._wave_banner.text, "manual fruit pickup is clear")
	_check(game.player.current_hp == hp, "must pick up the fruit")
	game.player.position = fruit_spot
	for i in 12:
		await physics_frame
	_check(game.player.current_hp >= hp + 3 and game.player.current_hp <= hp + 5, "heart fruit heals")


func _cleanup() -> void:
	_spawn(1)
	game.wave_manager._advance(100)
	await game._sweep.finished
	await process_frame
	_check(not has_group("snack_trees") and not has_group("drops"), "no reward for skipped tree")
	game._start_wave(20)
	_check(game._tree_roll.is_empty() and not has_group("snack_trees"), "clean boss start")
