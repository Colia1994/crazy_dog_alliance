extends SceneTree

# 主线胜利、开箱、整备和无尽首领都经过真实的场景和按钮，仅加速波次与击杀。
const Progress := preload("res://scripts/core/crew_progress.gd")
var gm
var game
var failures := 0
var settlements := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _tap(button: Button) -> void:
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = point
		touch.pressed = down
		root.push_input(touch, false)
		var click := InputEventMouseButton.new()
		click.device = InputEvent.DEVICE_ID_EMULATION
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.pressed = down
		root.push_input(click, false)


func _beat_boss(wave: int) -> void:
	var boss = get_first_node_in_group("enemies")
	_check(gm.current_wave == wave and boss.enemy_data.id == "boss", "milestone %d" % wave)
	boss.take_damage(boss.max_hp)
	await _frames(4)
	await game._sweep.finished
	await _frames(18)
	var report = game.game_over_ui
	_check(paused and report.visible and report._chest_btn.has_focus(), "chest ready on victory")
	_check(not report._chest_btn.get_rect().intersects(report._replay_btn.get_rect()), "replay away from chest")
	_check(root.get_visible_rect().encloses(report._card.get_global_rect()), "report in view")
	_check(game._chest_options.size() == 3 and gm.waves_survived == wave, "one chest per boss")


func _open() -> void:
	_tap(game.game_over_ui._chest_btn)
	_check(paused and game.chest_ui.visible and not game.game_over_ui.visible, "open over paused battle")


func _take(index: int) -> void:
	var chest = game.chest_ui
	_tap(chest._choices[index])
	_check(not chest._claim_btn.disabled, "select before confirming")
	_tap(chest._claim_btn)
	_check(not chest.visible and game._chest_options.is_empty(), "one tap claims")
	chest.claimed.emit(index)
	game.game_over_ui.chest_requested.emit()
	game._on_wave_completed(gm.current_wave)
	_check(game._chest_options.is_empty() and not chest.visible and not game.game_over_ui.visible,
			"stale events cannot repeat the reward")


func _next() -> void:
	var previous: int = gm.current_wave
	_check(game.shop_ui.visible and paused, "intermission after %d" % previous)
	_tap(game.shop_ui._next_wave_button)
	_check(gm.current_wave == previous + 1, "advance on touch")
	game.shop_ui.next_wave_pressed.emit()
	_check(gm.current_wave == previous + 1 and not paused and not game.shop_ui.visible, "no double advance")


func _run() -> void:
	root.size = Vector2i(844, 390)
	gm = root.get_node("GameManager")
	var temp := FileAccess.create_temp(FileAccess.WRITE, "endless", "cfg", true)
	var path := temp.get_path_absolute()
	temp.close()
	gm.progress = Progress.new(path)
	gm.game_over.connect(func(_won): settlements += 1)
	gm.go_to_character_select()
	await scene_changed
	var dog = current_scene._character_system.get_character_by_id("schnauzer")
	gm.start_new_game(dog, 0, 1093, "revolver")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	var wm = game.player.weapon_manager
	var starter = wm.weapons[0].data
	for i in range(1, wm.max_weapons):
		wm.add_weapon(starter, 3)
	game.economy_manager.add_materials(387)
	var locked = game.shop_manager.get_slot(0)
	locked.item_data = game.item_database.get_item_by_id("coffee")
	locked.price = 47
	locked.is_locked = true
	game._start_wave(20)
	game.level_up_manager.add_xp(8)
	await _beat_boss(20)
	_check(gm.last_run_victory and gm.newly_unlocked.id == "xiaoxue" and Progress.new(path).wins.has("schnauzer"),
			"unlock saved before continuing")
	_check(not game.level_up_ui.visible and game.level_up_manager.has_pending_upgrade(), "defer upgrades")
	var before = game._chest_options.duplicate()
	_open()
	_tap(game.chest_ui._back_btn)
	_check(game.game_over_ui.visible and wm.weapons[0].tier == 0, "return without granting")
	_open()
	_check(game._chest_options == before and before[0].upgrade_index == 0, "same options on reopen")
	game.chest_ui.claimed.emit(-1)
	game.chest_ui.claimed.emit(3)
	_check(game.chest_ui.visible and wm.weapons[0].tier == 0, "invalid selection ignored")
	var funds: int = gm.current_materials
	_take(0)
	_check(wm.weapons[0].tier == 3 and wm.weapons.size() == wm.max_weapons and gm.current_materials == funds,
			"free T1 to T4 in place, no sale")
	_check(game.level_up_ui.visible and not game.shop_ui.visible and paused, "resume pending level")
	game.level_up_ui._option_buttons[0].pressed.emit()
	await _frames(3)
	_check(locked.is_locked and locked.price == 47 and game.shop_ui._next_wave_button.text.contains("21"),
			"keep locked price and advertise next wave")
	_next()
	_check(game.hud._wave_label.text.contains("无尽") and game.hud._wave_bar.segments == 5
			and is_equal_approx(game.hud._wave_bar.ratio, 0.2), "new five-wave meter")
	_check(gm.run_seed == 1093 and gm.current_level == 2 and gm.current_character == dog
			and gm.current_materials == funds and game.player.current_hp == game.player.max_hp, "keep run state")
	for wave in range(21, 25):
		game.wave_manager._advance(90)
		await game._sweep.finished
		_check(gm.waves_survived == wave and gm.progress.best_wave == wave, "count completed waves only")
		if wave == 24:
			_check("首领" in game.shop_ui._next_wave_button.text, "advertise next boss")
		_next()
	_check("首领" in game.hud._wave_label.text and game.hud._wave_bar.ratio == 1.0, "end of cycle")
	await _beat_boss(25)
	_check(not game.game_over_ui._unlock_label.visible and settlements == 1, "no second main victory")
	_open()
	_check(game._chest_options.all(func(o): return o.data is ItemData), "maxed weapons give all items")
	var item: ItemData = game._chest_options[0].data
	var attrs = game.player.attribute_system
	var old_stats: Dictionary = attrs.snapshot()
	var balance: int = gm.current_materials
	_take(0)
	_check(game.shop_manager.owned_items == [item] and attrs.snapshot() != old_stats
			and gm.current_materials == balance, "apply and list exactly one free item")
	_next()
	for wave in range(26, 30):
		game.wave_manager._advance(90)
		await game._sweep.finished
		_next()
	game.wave_manager._advance(91)
	await _frames(18)
	var report = game.game_over_ui
	_check(report.visible and "超时" in report._title_label.text and not report._chest_btn.visible
			and report._stats[0].text == "29" and gm.waves_survived == 29, "no chest or credit on timeout")
	var saved = Progress.new(path)
	_check(gm.last_run_victory and saved.wins.has("schnauzer") and saved.best_wave == 29, "keep success")
	_check(game.shop_manager.get_reroll_cost(1000) == game.shop_manager.get_reroll_cost(40)
			and game.shop_manager._calc_price(110, 1000, 1.0) == 590, "prices stop scaling")
	_tap(report._replay_btn)
	await scene_changed
	game = current_scene
	_check(gm.current_wave == 1 and not gm.last_run_victory and gm.progress.best_wave == 29
			and game._chest_options.is_empty() and game.shop_manager.owned_items.is_empty(), "new run reset")
	game._start_wave(20)
	await _beat_boss(20)
	_open()
	var reward: WeaponData = game._chest_options[0].data
	_take(0)
	wm = game.player.weapon_manager
	_check(wm.weapons.size() == 2 and wm.weapons[1].data == reward and wm.weapons[1].tier == 3,
			"legendary new weapon with space")
	_next()
	game.player.take_damage(9999)
	_check(gm.last_run_victory and game.game_over_ui.visible and not game.game_over_ui._chest_btn.visible
			and gm.progress.best_wave == 29, "dying in endless keeps both records")
	DirAccess.remove_absolute(path)
	print("Endless flow failures: ", failures)
	quit(int(failures > 0))
