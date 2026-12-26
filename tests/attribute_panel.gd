extends SceneTree

const Stat := GameEnums.Attribute
var failures := 0
var closed := 0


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


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	var manager := root.get_node("GameManager")
	manager.go_to_character_select()
	await scene_changed
	current_scene._buttons_by_id.schnauzer.grab_focus()
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	var game = current_scene
	game._toggle_pause()
	var menu = game.pause_menu
	var panel = load("res://scripts/ui/attribute_panel.gd").new()
	menu.add_child(panel)
	panel.closed.connect(func(): closed += 1)
	_check(not panel.visible, "starts hidden")
	var wm = game.player.weapon_manager
	for id in ["sword", "frost_bell", "impact_drill", "shotgun", "laser_gun"]:
		wm.add_weapon(game.item_database.get_weapon_by_id(id), 2)
	var attrs: AttributeSystem = game.player.attribute_system
	attrs.apply_item_bonuses(game.item_database.get_item_by_id("scope"))
	attrs.add_modifier("upgrade:crit", Stat.CRIT_CHANCE, 6)
	BuildRules.apply(attrs, wm.weapons, [])
	var rng_state := attrs.combat_rng.state
	menu._resume_button.grab_focus()
	panel.open(attrs, wm.weapons, Stat.CRIT_CHANCE)
	await process_frame
	_check(panel._buttons[8].has_focus() and panel._total.text == "29%", "initial selection with all bonuses")
	var sources = panel._sources.get_children()
	_check(sources.size() == 6 and sources[5].get_child(0).text == "专属", "comb bonus has its own source")
	for n in 6:
		_check(sources[n].get_child(1).text == ["0%", "+12%", "+3%", "+6%", "+4%", "+4%"][n], "modifier breakdown")
	_check(panel._outcome.get_child_count() == 7, "all six weapons")
	_check("45%" in panel._outcome.get_child(4).get_child(2).text, "drill adds base crit")
	_key(KEY_RIGHT)
	_check(panel._selected == Stat.ENGINEERING and panel._outcome.get_child_count() == 2, "only engineering gear")
	_key(KEY_DOWN)
	_check(panel._selected == Stat.SPEED and "208" in panel._outcome.get_child(1).text, "effective speed")
	_click(panel._buttons[Stat.ARMOR])
	# 左轮、霰弹枪和两把元素武器触发混搭护甲，独立于道具一列。
	_check(panel._total.text == "2" and "8.93" in panel._outcome.get_child(1).text, "guard alone")
	attrs.add_modifier("item:armor", Stat.ARMOR, 5)
	sources = panel._sources.get_children()
	_check(sources[2].get_child(1).text == "+5" and sources[4].get_child(1).text == "+2", "item and set armor")
	_check(panel._total.text == "7" and "7.04" in panel._outcome.get_child(1).text, "combined armor")
	BuildRules.apply(attrs, wm.weapons.slice(0, 5), [])
	_check(panel._total.text == "5" and "7.69" in panel._outcome.get_child(1).text, "armor example updates live")
	BuildRules.apply(attrs, wm.weapons, [])
	attrs.add_modifier("item:sight", Stat.RANGE, 70)
	attrs.add_modifier("item:attack", Stat.ATTACK_SPEED, 50)
	for i in panel._buttons.size():
		panel._buttons[i].grab_focus()
		await process_frame
		_check(panel._selected == i and not panel._tip.text.is_empty(), "selection %d" % i)
		for label in panel.find_children("*", "Label", true, false):
			_check(root.get_visible_rect().encloses(label.get_global_rect()), "clipped " + label.text)
		if i == Stat.RANGE:
			_check(panel._total.text == "80%" and "超出 15%" in panel._limit.text, "capped range and excess")
			_check(panel._outcome.get_child(1).get_child(2).text.ends_with("%d 像素" % roundi(
					DamageCalculator.reach(wm.weapons[0].data, 0, attrs))), "weapon reach")
		if i == Stat.ATTACK_SPEED:
			_check(panel._outcome.get_child(1).get_child(2).text.ends_with("%.2f 秒" % DamageCalculator.cooldown(
					wm.weapons[0].data, 0, attrs)), "weapon cooldown")
	_key(KEY_TAB)
	_check(panel._back.has_focus(), "focus reaches return")
	_key(KEY_TAB)
	_check(panel._buttons[0].has_focus(), "tab stays inside modal")
	_click(menu._resume_button)
	_check(panel.visible and paused, "backdrop prevents click through")
	_key(KEY_ESCAPE)
	_check(not panel.visible and closed == 1 and paused and menu._resume_button.has_focus(), "escape restores pause focus")
	panel.open(attrs, [], Stat.MELEE_DAMAGE)
	await process_frame
	_check("没有" in panel._outcome.get_child(1).text, "empty loadout")
	_click(panel._back)
	_check(not panel.visible and closed == 2 and paused, "return button")
	_check(attrs.combat_rng.state == rng_state, "inspection consumed combat RNG")
	print("Attribute panel checks failed: ", failures)
	quit(int(failures > 0))
