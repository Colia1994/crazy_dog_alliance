extends SceneTree

const RECRUITS := {"xiaoxue":"schnauzer", "collie":"ranger", "samoyed":"mage", "dachshund":"engineer"}
var failures := 0
var gm: Node
var roster


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)


func _mouse(control: Control, click := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = control.get_global_rect().get_center()
	motion.relative = Vector2(3, 1)
	root.push_input(motion, true)
	if click:
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = motion.position
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			root.push_input(event, true)


func _select() -> void:
	gm.go_to_character_select()
	await scene_changed
	roster = current_scene
	await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	await _select()
	gm.current_character = roster._character_system.get_character_by_id("xiaoxue")
	gm.starting_weapon_id = "snow_claw"
	await _select()
	_check(roster._selected_character.id == "well_rounded" and roster._picked.id == "fist",
			"stale locked selection cannot be restored")
	var dogs: Dictionary = roster._buttons_by_id
	dogs.schnauzer.grab_focus()
	_key(KEY_ENTER)
	await process_frame
	roster._armory._tiles.knife.grab_focus()
	_key(KEY_ESCAPE)
	for id in RECRUITS:
		await _inspect(id)
	_check(roster._selected_character.id == "schnauzer" and roster._picked.id == "knife", "kept chosen kit")
	_key(KEY_DOWN)
	_check(roster._shown.id == "dachshund" and roster._confirm_button.disabled, "arrow to locked row")
	_key(KEY_RIGHT)
	var random_button := root.gui_get_focus_owner()
	_key(KEY_ENTER)
	_check(random_button is Button and "随机队员" in random_button.text and not roster._confirm_button.disabled,
			"keyboard can leave locked row via random button")
	for turn in 64:
		_key(KEY_R)
		_check(roster._selected_character.unlocked_by_default and roster._shown == roster._selected_character,
				"random picks from available dogs")
	for id in RECRUITS:
		await _recruit(id)
	print("Unlock UI checks failed: ", failures)
	quit(int(failures > 0))


func _inspect(id: String) -> void:
	var button: Button = roster._buttons_by_id[id]
	var dog: CharacterData = roster._character_system.get_character_by_id(id)
	var winner: CharacterData = roster._character_system.get_character_by_id(RECRUITS[id])
	var condition := "用%s通关" % winner.display_name
	_check(button.get_children().any(func(c): return c is Label and c.text == condition), id + " unlock on tile")
	_mouse(button)
	_check(roster._shown == dog and roster._selected_character.id == "schnauzer" and roster._picked.id == "knife",
			id + " hover preserves loadout")
	var weapon: WeaponData = roster._weapons.get_weapon_by_id(dog.default_weapon_id())
	_check(weapon.display_name in roster._loadout.text and "专属" in roster._loadout.text
			and roster._equipment_label.text == weapon.description and roster._keepsake.visible, id + " signature preview")
	_check(condition in roster._warning.text, id + " condition visible")
	_mouse(roster._choose_weapon)
	_check(roster._shown.id == "schnauzer" and not roster._choose_weapon.disabled, id + " hover ends")
	_mouse(button, true)
	roster.set_run_seed(218)
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_mouse(roster._choose_weapon, true)
	_mouse(roster._confirm_button, true)
	roster._seed.text_submitted.emit("218")
	roster._confirm_button.pressed.emit()
	await process_frame
	_check(current_scene == roster and not roster._armory.visible and roster._confirm_button.disabled
			and roster._choose_weapon.disabled and roster._shown == dog, id + " launch blocked")
	_key(KEY_ESCAPE)
	_check(roster._shown == roster._selected_character and roster._buttons_by_id.schnauzer.has_focus()
			and not roster._confirm_button.disabled and roster._seed.text == "218", id + " back to prior choice")


func _recruit(id: String) -> void:
	var winner: CharacterData = roster._character_system.get_character_by_id(RECRUITS[id])
	gm.start_new_game(winner)
	gm.sync_wave(20)
	gm.finish_run(true, roster._character_system)
	await _select()
	roster._buttons_by_id[id].grab_focus()
	_check(roster._selected_character.id == id and not roster._choose_weapon.disabled, id + " selectable")
	_key(KEY_ENTER)
	await process_frame
	var armory = roster._armory
	var weapon: WeaponData = armory._selected
	_check(weapon.owner_id == id and armory._available.size() == 24
			and armory._available.filter(func(w): return w.owner_id != "").size() == 1, id + " signature pool")
	_check(roster._selected_character.display_name + "专属" in armory._scaling.text, id + " badge")
	var stats: Array = armory._stats.map(func(label): return label.text)
	armory._tiles.fist.grab_focus()
	_check(armory._tiles[weapon.id].marker.text == "专属", id + " unique weapon still visible")
	armory._tiles[weapon.id].grab_focus()
	_key(KEY_ENTER)
	await scene_changed
	var player = current_scene.player
	var attrs: AttributeSystem = player.attribute_system
	_check(gm.current_character.id == id and player.weapon_manager.weapons[0].data.id == weapon.id,
			id + " actual starting weapon")
	var crit := weapon.crit_chance[0] * 100 + attrs.get_attribute(GameEnums.Attribute.CRIT_CHANCE)
	_check(stats == ["%.1f" % DamageCalculator.calculate_damage(weapon, 0, attrs),
			"%.2f 秒" % DamageCalculator.cooldown(weapon, 0, attrs),
			"%d px" % roundi(DamageCalculator.reach(weapon, 0, attrs)), "%d%%" % roundi(crit)], id + " live stats")
	await _select()
	_check(roster._selected_character.id == id and roster._picked.id == weapon.id, id + " restore unlocked starter")
