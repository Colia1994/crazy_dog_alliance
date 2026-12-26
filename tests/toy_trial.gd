# godot --headless --fixed-fps 60 --script res://tests/toy_trial.gd
extends SceneTree

const Box := preload("res://scripts/economy/toy_box.gd")
var failures := 0
var gm
var game
var bags
var chests


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new("")
	bags = load("res://scripts/core/snack_tree.gd")
	chests = load("res://scripts/economy/small_chest.gd")
	var seen := {}
	for code in range(1, 80):
		var id := Box.pick_id(code, 0)
		if id in seen:
			continue
		seen[id] = true
		await _new_game(code)
		await _check_claim(id)
		if seen.size() == 3:
			break
	_check(seen.size() == 3, "all three toys have a trial")
	await _new_game(218)
	var wave := _pair_wave(2)
	var missed = await _deliver(wave, true)
	game.wave_manager._complete_wave()
	_check(missed._collected and game._toy == null and not game._trial_pin and not game.hud._toy_icon,
			"sweep collects the normal prizes only")
	game._sweep.finish()
	await _new_game(218)
	var late = await _deliver(_pair_wave(8), false)
	late._on_body_entered(game.player)
	_check(not game._toy and not game._trial_pin, "later pairs do not repeat a trial")
	await _new_game(218)
	var last = await _deliver(wave, true)
	last._on_body_entered(game.player)
	_check(game._borrowed, "loan active before loss")
	game._end_run(false)
	await process_frame
	_check(not game._borrowed and not game._toy and not game.hud._toy_icon.visible, "end-run cancels loan")
	print("Trial parcel checks failed: ", failures)
	quit(int(failures > 0))


func _new_game(code: int) -> void:
	paused = false
	gm.start_new_game(null, 0, code, "fist")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	game.player.weapon_manager.set_physics_process(false)


func _pair_wave(start: int) -> int:
	for wave in range(start, start + 6):
		if bags.plan(gm.run_seed, wave, 60).get("paired", false):
			return wave
	return -1


func _deliver(wave: int, shoot: bool):
	game._start_wave(wave)
	# 保留这一波，靠近指令要能展示 2 秒。停刷且场上为空会触发提前清场。
	game.spawner.set_physics_process(false)
	game.wave_manager.set_clock_enabled(false)
	var roll: Dictionary = game._tree_roll
	game._on_wave_timer_updated(roll.remaining - 0.01)
	var bag = game._snack_tree
	_check(bag.landed and bag.paired, "double drop landed")
	if shoot:
		bag.take_damage(bag.current_hp)
	else:
		bag.try_unzip(0, 0.56)
	await process_frame
	var drops := get_nodes_in_group("drops")
	_check(drops.size() == 2 + int(chests.from_tree(gm.run_seed, wave)), "unchanged material, healing and chest count")
	return drops.front()


func _check_claim(id: String) -> void:
	var wave := _pair_wave(2)
	var drop = await _deliver(wave, id != Box.BALL)
	_check(not game._toy and game._trial_pin.get_parent() == drop, "opening neither equips nor grants an extra drop")
	var states := [game.shop_manager._rng.state, gm.loot_motion.state, game._attribute_system.combat_rng.state]
	var pin = game._trial_pin.texture
	var fx = game._feedback
	var at: Vector2 = game._trial_pin.global_position
	fx._reserved = fx._number_exclusion()
	_check(fx._reserved.get_center().is_equal_approx(fx.to_local(at)), "reserve actual bouncing pickup")
	if not fx._impacts.is_empty():
		var hit = fx._impacts.back()
		fx._layout_number(hit, ThemeDB.fallback_font, Rect2(at - Vector2(320,220), Vector2(640,440)))
		var ink := Rect2(hit.pos - Vector2(0,hit.size), Vector2(hit.width,hit.size + 4)).grow(5)
		_check(not ink.intersects(Rect2(fx.to_local(at), Vector2.ZERO).grow(18)), "keep damage text off toy")
	var prize: String = game.hud._wave_banner.text
	drop._on_body_entered(game.player)
	var toy = game._toy
	_check(fx._number_exclusion() == Rect2(), "pickup clears the text exclusion immediately")
	drop.force_collect()
	_check(game._borrowed and toy and toy.id == id and toy.is_physics_processing() and toy == game._toy,
			"pickup activates just once before the next wave")
	_check(states == [game.shop_manager._rng.state, gm.loot_motion.state, game._attribute_system.combat_rng.state],
			"trial uses no shop, loot or combat rolls")
	_check(game.hud._toy_icon.texture == pin and game.hud._hp_bar.size.x == 151 and
			game.hud._trial_hint.text == Box.TRIAL_HINT[id], "HUD shows the same toy and a usable instruction")
	var hint: Label = game.hud._trial_hint
	_check(game.hud._wave_banner.text == prize and hint.visible and
			not hint.get_global_rect().intersects(game.hud._wave_banner.get_global_rect()),
			"instant pickup does not replace or cover the prize numbers")
	if id == Box.DISC:
		paused = true
		for frame in 130:
			await process_frame
		_check(hint.visible, "pause retains the trial instructions")
		paused = false
		for frame in 130:
			await process_frame
		_check(not hint.visible, "trial instructions leave the arena clear")
	_check(game.shop_manager.owned_items.is_empty() and game._toys_seen == 0, "no inventory entry or chest rotation")
	game._small_chests.append(chests.ELITE)
	game.wave_manager._complete_wave()
	_check(not game._toy and not game._borrowed and not toy.is_physics_processing() and not game.hud._toy_icon.visible and not game.hud._trial_hint
			and game.hud._hp_bar.size.x == 208 and game.hud._xp_bar.size.x == 208, "retire before sweep")
	game._sweep.finish()
	_check(game._chest_options[2].data.id == id, "same toy remains available to keep")
	game.chest_ui._choices[2].pressed.emit()
	game.chest_ui._claim_btn.pressed.emit()
	var kept = game._toy
	_check(kept and kept != toy and kept.id == id and not game._borrowed and game.hud._toy_icon.visible
			and game.hud._xp_bar.size.x == 151, "confirmed choice reuses HUD and keeps a fresh toy")
	game._start_wave(wave + 1)
	_check(game._toy == kept and kept.is_physics_processing(), "permanent choice survives into next wave")
	await process_frame
	_check(not is_instance_valid(toy), "old trial node freed")
