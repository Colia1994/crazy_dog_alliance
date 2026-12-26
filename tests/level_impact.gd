# godot --headless --fixed-fps 60 --script res://tests/level_impact.gd
extends SceneTree

const Stat := GameEnums.Attribute
var levels := LevelUpManager.new()
var attrs := AttributeSystem.new()
var db := ItemDatabase.new()
var gear
var ui
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures <= 10:
			push_error(reason)


func _run() -> void:
	root.size = Vector2i(667, 375)
	for node in [attrs, levels, db]:
		root.add_child(node)
	gear = load("res://scripts/core/weapon_manager.gd").new()
	ui = load("res://scripts/ui/level_up_ui.gd").new()
	root.add_child(ui)
	gear.add_weapon(db.get_weapon_by_id("shotgun"), 1)
	gear.add_weapon(db.get_weapon_by_id("fist"))
	gear.add_weapon(db.get_weapon_by_id("pistol"))
	var options: Dictionary = levels._templates_by_tier[0]
	attrs.add_modifier("preview", Stat.ARMOR, -1)
	var stats := attrs.snapshot()
	var rng := attrs.combat_rng.state
	var mods := attrs._modifiers.duplicate(true)
	ui.show_options(2, [options.ranged_damage, options.melee_damage, options.attack_speed, options.armor], attrs, gear, true)
	await process_frame
	_check("霰弹枪 T2" in _tip(0) and "2 把" in _tip(0), "first matching tier and weapon count")
	_check("每弹" in _impact(0) and "12 → 12.43" in _impact(0), "independent pellets " + _impact(0))
	_check("爪击 T1" in _tip(1) and "8 → 9.3" in _impact(1), "claws use melee scaling " + _impact(1))
	_check("3 把" in _tip(2) and "0.72 → 0.69秒" in _impact(2), "attack interval " + _impact(2))
	_check("10 点" in _tip(3) and "10.6 → 10" in _impact(3), "negative armor " + _impact(3))
	ui.show_options(2, [options.engineering, options.damage, options.range, options.crit_chance], attrs, gear)
	_check("还没装备工程武器" == _tip(0) and _impact(0).is_empty(), "clear previous details on swap")
	_check("每弹" in _impact(1) and "12 → 12.48" in _impact(1), "generic damage " + _impact(1))
	_check("155 → 167.4" in _impact(2) and "减半" in ui._instruction.text, "range rule " + _impact(2))
	_check("每弹均伤" in _impact(3) and "12 → 12.36" in _impact(3), "expected pellet " + _impact(3))
	_check(attrs.snapshot() == stats and attrs._modifiers == mods and attrs.combat_rng.state == rng,
			"preview does not consume combat RNG or edit loadout stats")
	_test_limits(options)
	await _test_layout()
	gear.free()
	print("Level impact checks failed: ", failures)
	quit(int(failures > 0))


func _tip(i: int) -> String:
	return ui._option_buttons[i].get_child(5).text


func _impact(i: int) -> String:
	return ui._option_buttons[i].get_child(6).text


func _test_limits(options: Dictionary) -> void:
	attrs.reset()
	gear.weapons.clear()
	gear.add_weapon(db.get_weapon_by_id("knife"))
	gear.add_weapon(db.get_weapon_by_id("fist"))
	attrs.add_modifier("test", Stat.CRIT_CHANCE, 98)
	attrs.add_modifier("test", Stat.DODGE, 59)
	attrs.add_modifier("test", Stat.ATTACK_SPEED, 500)
	attrs.add_modifier("test", Stat.HARVESTING, -100)
	ui.show_options(2, [options.crit_chance, options.dodge, options.attack_speed, options.harvesting], attrs, gear)
	_check("爪击" in _tip(0) and "1 把" in _tip(0), "skip dagger at crit cap")
	_check("100%  上限" in ui._option_buttons[0].get_child(3).text, "crit cap")
	_check("60%  上限" in ui._option_buttons[1].get_child(3).text, "dodge cap")
	_check("不变" in _tip(2) and _impact(2).is_empty(), "all cooldowns at floor")
	_check("为正" in _tip(3) and "减半" not in ui._instruction.text, "negative harvest and reroll")
	attrs.reset()
	attrs.add_modifier("test", Stat.MAX_HP, -20)
	attrs.add_modifier("test", Stat.HP_REGEN, -3)
	ui.show_options(2, [options.damage, options.max_hp, options.hp_regen, options.speed], attrs)
	_check("还没装备" in _tip(0), "no weapon")
	_check("不变" in _tip(1) and "+0" in ui._option_buttons[1].get_child(2).text, "actual HP floor")
	_check("为正" in _tip(2) and "200 → 208" in _impact(3), "regen and running speed")


func _test_layout() -> void:
	attrs.reset()
	for attr in [Stat.MELEE_DAMAGE, Stat.RANGED_DAMAGE, Stat.ELEMENTAL_DAMAGE, Stat.ENGINEERING, Stat.DAMAGE]:
		attrs.add_modifier("late", attr, 391)
	var options: Dictionary = levels._templates_by_tier[3]
	for weapon in db.get_all_weapons():
		gear.weapons.clear()
		gear.add_weapon(weapon, 3)
		var scaling = options[LevelUpManager.SCALING_KEYS[weapon.damage_scaling]]
		ui.show_options(23, [scaling, options.attack_speed, options.range, options.crit_chance], attrs, gear)
		await process_frame
		for card in ui._option_buttons:
			_check(card.size == Vector2(273,310), "unchanged touch area")
			var bottom := 0.0
			for i in [2, 3, 5, 6]:
				var label: Label = card.get_child(i)
				var px := label.get_theme_font_size("font_size")
				var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				_check(px >= 19 and not label.text.is_empty() and width <= label.size.x, "legible " + label.text)
				_check(card.get_global_rect().encloses(label.get_global_rect()), "outside card " + label.text)
				_check(label.position.y >= bottom and label.get_visible_line_count() == 1, "overlap " + label.text)
				bottom = label.get_rect().end.y
