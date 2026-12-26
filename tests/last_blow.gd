# godot --headless --fixed-fps 60 --script res://tests/last_blow.gd
extends SceneTree

var game
var dog
var gm
var result
var failures := 0
var observed := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _attacker(id: String, behavior = null):
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	if behavior:
		enemy.set_script(behavior)
	game.add_child(enemy)
	enemy.target = dog
	enemy.setup(game.spawner._enemy_data_lookup[id], 0, 19)
	return enemy


func _reset() -> void:
	dog.begin_wave()
	_check(dog.last_blow == &"", "no stale cause")
	dog.current_hp = 1


func _fits(label: Label) -> bool:
	var width := label.get_theme_font("font").get_string_size(label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	return width <= label.size.x


func _expect(id: StringName) -> void:
	_check(dog.current_hp == 0 and dog.last_blow == id, "wrong final hit for " + str(id))
	dog.take_enemy_hit(999, &"basic")
	_check(dog.last_blow == id, "late contact cannot overwrite death")
	result.show_result(false, 8, 40, 10, false, false, dog.last_blow)
	_check(result._boss_tip.visible and result._boss_tip.text == result.ADVICE[id]
			and _fits(result._boss_tip), "advice fits " + str(id))
	observed[id] = true


func _run() -> void:
	root.size = Vector2i(667, 375)
	gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.start_new_game(null, 0, 218, "pistol")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	root.focus_exited.disconnect(game._on_focus_lost)
	game.spawner.set_physics_process(false)
	paused = false
	gm.sync_wave(9)
	result = game.game_over_ui
	dog = load("res://scenes/characters/player.tscn").instantiate()
	game.add_child(dog)
	dog.global_position = Vector2(330, 0)
	# 用实际接触区逐个碰撞，不把技能造成的伤害归给旁边那只小怪。
	for id in game.spawner._enemy_data_lookup:
		_reset()
		var enemy = _attacker(id)
		enemy.set_physics_process(false)
		enemy._can_cast = false
		enemy.global_position = dog.global_position
		for tick in 4:
			await physics_frame
			if enemy._hitbox.overlaps_body(dog):
				break
		_check(not paused and enemy._hitbox.overlaps_body(dog), "live contact " + id)
		enemy._physics_process(1.0 / 60)
		_expect(id)
		enemy.queue_free()
	dog.global_position = Vector2.ZERO
	var boss = _attacker("boss")
	_reset()
	var attrs = dog.attribute_system
	attrs.add_modifier("dodge", GameEnums.Attribute.DODGE, 60)
	attrs.combat_rng.seed = 42
	boss._deal_skill_damage(999)
	_check(dog.last_blow == &"" and dog.current_hp == 1 and not dog.is_invulnerable, "dodge has no cause")
	attrs.remove_all_from_source("dodge")
	dog.begin_wave()
	boss.seal.ignite(dog.global_position)
	boss.seal.tick(1.1, dog, 100)
	_check(dog.current_hp == 1 and dog.last_blow == &"", "guard is not a defeat")
	boss._deal_skill_damage(999)
	_check(dog.last_blow == &"", "invulnerability is not a defeat")
	dog.is_invulnerable = false
	boss.seal.tick(0.6, dog, 10)
	_expect(&"burn")
	_reset()
	boss.seal.ignite(dog.global_position)
	boss.seal.tick(1.1, dog, 100)
	_expect(&"ignition")
	# 冲锋与残火重叠。谁真正扣掉最后一点血，以命中调用为准。
	for pair in [[boss.BossPhase.DASH, &"boss_dash"], [boss.BossPhase.RING, &"shock_ring"],
			[boss.BossPhase.CROSS, &"fissure"], [boss.BossPhase.AFTERSHOCK, &"aftershock"]]:
		_reset()
		boss._phase = pair[0]
		boss._deal_skill_damage(99)
		_expect(pair[1])
	boss.seal.cancel()
	var bird = _attacker("fast", game.spawner.CROW_SCRIPT)
	_reset()
	bird._deal_skill_damage(99)
	_expect(&"crow_dive")
	_reset()
	bird._returning = true
	bird._deal_skill_damage(99)
	_expect(&"crow_return")
	_reset()
	_attacker("tank", game.spawner.BARREL_SCRIPT)._deal_skill_damage(99)
	_expect(&"barrel")
	for kind in [&"pepper", &"pepper_lead", &"pepper_pair"]:
		_reset()
		var caster = _attacker("ranged", game.spawner.PEPPER_SCRIPT if kind == &"pepper_pair" else null)
		caster.lead_strike = kind == &"pepper_lead"
		caster.add_to_group("ranged_warning")
		caster._cast_time = 0.01
		caster._strike_position = dog.global_position
		if kind == &"pepper_pair":
			caster._strike_position += Vector2(126, 0)
			caster.second = dog.global_position
		caster._tick_cast(0.02)
		_expect(kind)
	_reset()
	_attacker("elite_ram", game.spawner.ELITE_SCRIPT)._deal_skill_damage(99)
	_expect(&"ram_rush")
	_reset()
	var oracle = _attacker("elite_oracle", game.spawner.ELITE_SCRIPT)
	oracle._hit_target()
	_expect(&"three_marks")
	_reset()
	oracle.state = oracle.State.ECHO
	oracle.add_to_group("ranged_warning")
	oracle.echo_center = dog.global_position
	oracle._remaining = 0.01
	oracle._tick_cast(0.02)
	_expect(&"echo")
	_check(observed.size() == result.ADVICE.size(), "every documented source has a check")
	gm.sync_wave(30)
	gm.progress.best_wave = 29
	result.show_result(false, 29, 2000, 45, false, false, &"burn")
	_check("灼烧" in result._boss_tip.text and "30" in result._title_label.text and
			"29" in result._seed_label.text and "218" in result._seed_label.text and
			_fits(result._seed_label) and _fits(result._title_label), "endless keeps best and seed")
	gm.sync_wave(20)
	result.show_result(false, 19, 1880, 41, true, false, &"burn")
	_check("反击" in result._boss_tip.text, "a timeout never reuses an earlier wound")
	result.show_result(true, 20, 1881, 41, false, true, &"burn")
	_check(not result._boss_tip.visible, "no defeat tip on a win")
	gm.sync_wave(9)
	result.hide()
	game.player.current_hp = 1
	bird.target = game.player
	bird._deal_skill_damage(99)
	_check(paused and result.visible and "折返" in result._boss_tip.text, "fatal hit reaches the real result scene")
	print("Last blow sources ", observed.size(), " failures ", failures)
	quit(int(failures > 0))
