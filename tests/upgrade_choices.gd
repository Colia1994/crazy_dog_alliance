extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/upgrade_choices.gd
const SAMPLES := 512
var failures := 0
var levels := LevelUpManager.new()
var attrs := AttributeSystem.new()
var db := ItemDatabase.new()
var characters := CharacterSystem.new()
var weapons
var ui
var picks := 0
var rolls := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(message)


func _run() -> void:
	for node in [attrs, levels, db, characters]:
		root.add_child(node)
	weapons = load("res://scripts/core/weapon_manager.gd").new()
	weapons.add_weapon(db.get_weapon_by_id("laser_gun"))
	levels.weapons = weapons
	levels.attribute_system = attrs
	_test_drafts()
	_test_limits()
	_test_queue()
	_test_late_swaps()
	await _test_ui()
	weapons.free()
	print("Upgrade choice checks failed: ", failures)
	quit(1 if failures else 0)


func _offer(seed_value: int) -> Array[UpgradeData]:
	levels.reset()
	levels.set_run_seed(seed_value)
	levels.add_xp(19)
	return levels.get_current_options()


func _keys(options: Array) -> Array:
	return options.map(func(u): return u.id.get_slice("_t", 0))


func _validate(options: Array, blocked := []) -> void:
	var keys := _keys(options)
	_check(keys.size() == 4, "four choices")
	_check(keys.any(func(k): return k in levels.SURVIVAL), "guaranteed survival option")
	for k in keys:
		_check(keys.count(k) == 1 and k not in blocked, "unusable or duplicate " + k)


func _test_drafts() -> void:
	var first_match := 0
	var all_keys := {}
	attrs.add_modifier("quality", GameEnums.Attribute.LUCK, 100)
	var mixed_tiers := false
	for run_seed in SAMPLES:
		var first := _offer(run_seed)
		_validate(first)
		for k in _keys(first):
			all_keys[k] = true
		if _keys(first)[0] == "elemental_damage":
			first_match += 1
		_check(levels.can_reroll() and levels.reroll_options(), "one free swap")
		var second := levels.get_current_options()
		_validate(second, _keys(first))
		for i in 4:
			mixed_tiers = mixed_tiers or first[i].tier != first[0].tier
			_check(second[i].tier == first[i].tier, "keep tier by slot")
		_check(not levels.can_reroll() and not levels.reroll_options(), "no second swap")
		_check(levels.get_current_options() == second, "rejected swap leaves group intact")
		levels.select_upgrade(0)
		var next := _keys(levels.get_current_options())
		attrs.reset()
		attrs.add_modifier("quality", GameEnums.Attribute.LUCK, 100)
		_check(_keys(_offer(run_seed)) == _keys(first), "repeatable initial group")
		levels.select_upgrade(0)
		# Different picks may affect luck, but none reaches a stat cap from zero.
		_check(_keys(levels.get_current_options()) == next, "swap does not consume next draw")
		attrs.reset()
		attrs.add_modifier("quality", GameEnums.Attribute.LUCK, 100)
		_offer(run_seed)
		levels.reroll_options()
		_check(_keys(levels.get_current_options()) == _keys(second), "repeatable second group")
	_check(mixed_tiers and all_keys.size() == 16, "all attributes and mixed tiers sampled")
	_check(first_match > SAMPLES * 0.35 and first_match < SAMPLES * 0.55, "bounded scaling preference")
	print("Laser first elemental choice: %d/%d" % [first_match, SAMPLES])


func _test_limits() -> void:
	for id in ["chunky", "ranger", "brawler"]:
		attrs.reset()
		levels.character = characters.get_character_by_id(id)
		attrs.apply_character_bonuses(levels.character)
		for attr in AttributeSystem.ATTRIBUTE_CAPS:
			attrs.add_modifier("caps", attr, 200)
		if id != "chunky":
			attrs.add_modifier("caps", GameEnums.Attribute.LIFE_STEAL, 100)
		var blocked := ["dodge", "range", "crit_chance", "life_steal"]
		if id == "ranger": blocked.append("melee_damage")
		if id == "brawler": blocked.append("ranged_damage")
		for run_seed in 128:
			_validate(_offer(run_seed), blocked)
			levels.reroll_options()
			_validate(levels.get_current_options(), blocked)
	levels.character = null
	attrs.reset()


func _test_queue() -> void:
	levels.reset()
	_check(not levels.reroll_options(), "no action before level up")
	_offer(12345)
	var initial := attrs.snapshot()
	levels.reroll_options()
	_check(levels.get_current_level() == 3 and levels.get_current_xp() == 0, "swap preserves level and XP")
	_check(attrs.snapshot() == initial, "no stat change on swap")
	var final := levels.get_current_options()
	levels.add_xp(14)
	_check(levels.get_current_options() == final and not levels.can_reroll(), "more XP does not replace pending choice")
	for i in 3:
		_check(levels.can_reroll() == (i > 0), "reset only after choice")
		levels.select_upgrade(0)
	_check(not levels.has_pending_upgrade() and not levels.can_reroll(), "drain queue")
	attrs.reset()


func _test_late_swaps() -> void:
	levels.reset()
	levels.set_run_seed(66537)
	attrs.add_modifier("quality", GameEnums.Attribute.LUCK, 100)
	levels.add_xp(2500)
	var tiers := {}
	while levels.has_pending_upgrade():
		var first := levels.get_current_options()
		_check(levels.reroll_options(), "one reroll available for every queued level")
		var second := levels.get_current_options()
		_validate(second)
		for i in 4:
			tiers[first[i].tier] = true
			_check(first[i].tier == second[i].tier, "late swap keeps each tier")
		levels.select_upgrade(0)
	_check(tiers.has(2) and tiers.has(3), "rare and legendary swaps covered")
	levels.reset()
	attrs.reset()


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	ui._unhandled_key_input(event)


func _test_ui() -> void:
	ui = load("res://scripts/ui/level_up_ui.gd").new()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(ui)
	ui.reroll_requested.connect(func():
		rolls += 1
		levels.reroll_options()
		ui.show_options(2, levels.get_current_options(), attrs, weapons, levels.can_reroll()))
	ui.upgrade_chosen.connect(func(i):
		picks += 1
		levels.select_upgrade(i))
	weapons.add_weapon(db.get_weapon_by_id("frost_bell"))
	attrs.add_modifier("preview", GameEnums.Attribute.DODGE, 59)
	var options: Dictionary = levels._templates_by_tier[2]
	ui.show_options(2, [options.elemental_damage, options.dodge, options.hp_regen, options.life_steal], attrs, weapons, true)
	await process_frame
	_check("元素 × 2" in ui._loadout.text and "2 把" in ui._option_buttons[0].get_child(5).text, "count matching weapons")
	_check("60%  上限" in ui._option_buttons[1].get_child(3).text, "capped preview")
	for button in ui._option_buttons:
		for child in button.get_children():
			_check(button.get_global_rect().encloses(child.get_global_rect()), "contents fit card")
	attrs.reset()
	ui.show_options(2, _offer(12345), attrs, weapons, true)
	paused = true
	_key(KEY_R)
	_key(KEY_R)
	ui._reroll_button.pressed.emit()
	_check(rolls == 1 and ui._reroll_button.disabled, "swap debounce")
	_key(KEY_2)
	_key(KEY_3)
	_key(KEY_R)
	for i in 15:
		await process_frame
	_check(picks == 1 and rolls == 1 and not ui.visible, "consume one pending pick while paused")
	ui.show_options(3, levels.get_current_options(), attrs, weapons, levels.can_reroll())
	_check(not ui._reroll_button.disabled, "free swap returns next level")
	ui._option_buttons[0].pressed.emit()
	_key(KEY_R)
	for i in 15:
		await process_frame
	_check(picks == 2 and rolls == 1, "cannot swap while confirming a card")
	paused = false
