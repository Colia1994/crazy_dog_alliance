# godot --headless --fixed-fps 60 --script res://tests/roof_watch.gd
extends SceneTree

const Watch := preload("res://scripts/core/roof_watch.gd")

class Target extends CharacterBody2D:
	var hits: Array[float] = []

	func take_damage(amount: float) -> void:
		hits.append(amount)


var failures := 0
var game
var spawner
var target := Target.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(label)


func _run() -> void:
	_schedule()
	root.size = Vector2i(844, 390)
	var gm := root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.start_new_game(null, 0, 1, "shotgun")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	spawner = game.spawner
	root.add_child(target)
	game.player.set_physics_process(false)
	game.player.weapon_manager.set_physics_process(false)
	for wave in [9, 13, 17, 22, 27, 32]:
		var trick := Watch.pick(1, wave)
		game._start_wave(wave - 1)
		game._enter_shop()
		await process_frame
		var hint: Label = game.shop_ui._shelf_hint
		_check(Watch.HINTS[trick] in hint.text, "shop announces the next move")
		if wave > 20:
			_check("首领" in hint.text, "keep the next boss objective")
		if wave == 17:
			_check("传说" in hint.text, "preserve legendary unlock tip")
		var width := hint.get_theme_font("font").get_string_size(hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1, hint.get_theme_font_size("font_size")).x
		_check(width <= 1220, "tip clipped at wave %d / %s" % [wave, hint.text])
		game._start_wave(wave)
		_check(spawner.watch == trick and Watch.BANNERS[trick] in game.hud._wave_banner.text, "HUD and shop agree")
		var changed := _formation(trick)
		game._start_wave(wave)
		spawner.watch = Watch.Trick.NONE
		_check(changed == _formation(Watch.Trick.NONE), "same units, stats, loot and positions with moves disabled")
	for wave in [1, 7, 8, 10, 12, 16, 19, 20, 23, 24, 25]:
		game._start_wave(wave)
		_check(spawner.watch == Watch.Trick.NONE, "no surprise attacks on elite or boss waves")
	for fps in [30, 60, 120]:
		for x in [0, 45, 46, 63, 80, 81, 126, 172]:
			_pair(fps, x)
	_corner()
	spawner.clear_wave()
	_check(not has_group("ranged_warning"), "wave clear releases the warning")
	print("Rooftop move checks failed: ", failures)
	quit(int(failures != 0))


func _schedule() -> void:
	var orders := {}
	for run_seed in 256:
		for waves in [[9, 13, 17], [22, 27, 32], [37, 42, 47]]:
			var order := []
			for wave in waves:
				var move := Watch.pick(run_seed, wave)
				order.append(move)
				_check(move == Watch.pick(run_seed, wave), "resume from wave")
			if waves[0] == 9:
				orders[str(order)] = true
			order.sort()
			_check(order == [1, 2, 3], "each move appears once")
	_check(orders.size() == 6, "all orders accessible")


# 取四整组真实刷怪队列，覆盖第二只浣熊、第二只鸽和第四只飞贼。
func _formation(expected: int) -> Array:
	var rows := []
	var found := [0, 0, 0, 0]
	for i in 32:
		spawner._spawn_one()
		var enemy = spawner._living.keys().back()
		rows.append([enemy.enemy_data.id, enemy.global_position, enemy.max_hp, enemy.speed,
				enemy.damage, enemy._material_yield, enemy.xp_value, enemy.lead_strike])
		if enemy.get_script() == spawner.CROW_SCRIPT and enemy.returns_once:
			found[Watch.Trick.RETURN] += 1
		elif enemy.get_script() == spawner.PEPPER_SCRIPT:
			found[Watch.Trick.PEPPERS] += 1
		elif enemy.get_script() == spawner.BARREL_SCRIPT:
			found[Watch.Trick.BARREL] += 1
	if expected != Watch.Trick.NONE:
		_check(found[expected] >= 1, "natural queue includes selected move")
		found[expected] = 0
	_check(found == [0, 0, 0, 0], "only the advertised move")
	rows.append([spawner._formation_rng.state, spawner._position_rng.state, spawner._loot_rng.state])
	return rows


func _bird():
	spawner._formation.append("ranged")
	spawner._spawn_one()
	var bird = spawner._living.keys().back()
	bird.target = target
	bird.position = Vector2(-180, 0)
	return bird


func _pair(fps: int, x: int) -> void:
	game._start_wave(9)
	target.hits.clear()
	target.position = Vector2.ZERO
	target.velocity = Vector2.RIGHT * 200
	var usual = _bird()
	var pair = _bird()
	_check(pair.get_script() == spawner.PEPPER_SCRIPT, "seed one starts with peppers")
	_check(pair._tick_cast(0.0) and not usual._tick_cast(0.0), "one global warning token")
	target.position.x = x
	target.velocity = Vector2.UP * 200
	var delta := 1.0 / fps
	for i in fps - 1:
		pair._tick_cast(delta)
	_check(target.hits.is_empty() and pair._cast_time > 0, "no damage before a second")
	_check(pair._strike_position == Vector2.ZERO and pair.second == Vector2(126, 0), "both centers stay locked")
	pair._tick_cast(delta + 0.00001)
	_check(target.hits.size() == int(x <= 45 or absi(x - 126) <= 45), "same radius as drawn")
	usual.position = target.position - Vector2(160, 0)
	_check(not pair._tick_cast(2.0) and usual._tick_cast(0.0), "only one cast then release")


func _corner() -> void:
	for side in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		game._start_wave(9)
		_bird()
		var pair = _bird()
		target.position = side * pair.ranged_limit
		target.velocity = side * 200
		pair.position = target.position - side * 105.0
		_check(not pair._tick_cast(0.0), "no offscreen cast")
		pair.camera = null
		_check(pair._tick_cast(0.0), "can cast inside fence")
		_check(pair.second == pair.second.clamp(-pair.ranged_limit, pair.ranged_limit), "second circle on roof")
		_check(pair._strike_position.distance_to(pair.second) >= 110, "escape gap by fence")
		pair.retire()
		_check(not has_group("ranged_warning") and not pair._tick_cast(2), "cancel queued hit")
