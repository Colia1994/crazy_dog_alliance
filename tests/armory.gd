extends SceneTree

# Exercise the live controls and start real games with every new weapon.
var failures := 0
var gm
var roster
var armory


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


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


func _select_screen() -> void:
	gm.go_to_character_select()
	await scene_changed
	roster = current_scene
	armory = roster._armory
	roster.set_run_seed(12345)
	await process_frame


func _run() -> void:
	gm = root.get_node("GameManager")
	gm.progress.wins = {"schnauzer":true, "ranger":true, "mage":true, "engineer":true}
	await _select_screen()
	_check(roster._weapons.get_all_weapons().size() == 35, "weapon count")
	_check_weapon_scaling()
	for id in ["wrench", "rivet_gun"]:
		var data = roster._weapons.get_weapon_by_id(id)
		var base := [9, 13, 23, 36] if id == "wrench" else [8, 12, 22, 34]
		var attrs := AttributeSystem.new()
		attrs.reset()
		attrs.add_modifier("test", GameEnums.Attribute.ENGINEERING, 20)
		for tier in 4:
			var damage := DamageCalculator.calculate_damage(data, tier, attrs)
			var gain := 18 if id == "wrench" else int([13, 13, 15, 17][tier])
			_check(is_equal_approx(damage, base[tier] + gain), "tier scaling " + id)
		attrs.free()
	roster._validate_seed("0")
	_check(roster._choose_weapon.disabled and roster._confirm_button.disabled, "both routes validate seed")
	roster.set_run_seed(12345)
	_key(KEY_ENTER)
	await process_frame
	_check(armory.visible and armory._selected.id == "fist", "keyboard opens on default")
	_check(armory._grid.columns == 8, "eight columns in the full armory")
	_key(KEY_RIGHT)
	_check(armory._selected.id == "rivet_gun", "arrow selects rivet gun")
	_key(KEY_RIGHT)
	_check(armory._selected.id == "impact_drill", "arrow selects drill")
	_click(armory._tabs[2])
	await process_frame
	_check(armory._grid.columns == 6 and not armory._tiles.fist.visible, "ranged filter")
	_check(armory._tiles.rivet_gun.visible and armory._tiles.rivet_gun.summary.visible, "ranged stats")
	_check(not armory._tiles.impact_drill.visible, "drill belongs to specials")
	_click(armory._tiles.rubber_ball)
	_check(roster._picked.id == "rubber_ball", "click updates pick")
	_key(KEY_R)
	var rolled: String = roster._picked.id
	_check(rolled != "rubber_ball" and roster._picked.weapon_type == WeaponData.WeaponType.RANGED, "filtered random")
	_key(KEY_ESCAPE)
	await process_frame
	_check(roster._roster.visible and not armory.visible and not armory._demo.is_processing(), "return stops demo")
	_check(roster._choose_weapon.has_focus() and roster._picked.id == rolled and roster._seed.text == "12345", "back keeps choice")
	_click(roster._choose_weapon)
	await process_frame
	_check(armory._selected.id == rolled, "reopen keeps weapon")
	_click(armory._tabs[2])
	await process_frame
	_click(armory._tiles.rubber_ball)
	_click(armory._shuffle)
	_check(armory._selected.id == rolled, "seeded reroll repeat")
	_key(KEY_ESCAPE)
	await _check_choices()
	for id in ["twin_fang", "riot_shield", "shotgun", "rubber_ball", "frost_bell", "tesla_coil"] + armory.NEW_GEAR:
		await _check_start(id)
	var ranger = roster._character_system.get_character_by_id("ranger")
	gm.start_new_game(ranger, GameEnums.DangerLevel.D0, 12345, "twin_fang")
	gm.go_to_game()
	await scene_changed
	_check(current_scene.player.weapon_manager.weapons[0].data.id == "pistol", "invalid starter falls back")
	print("Armory checks failed: ", failures)
	quit(int(failures > 0))


func _check_weapon_scaling() -> void:
	var attrs := AttributeSystem.new()
	attrs.reset()
	var ranger = roster._character_system.get_character_by_id("ranger")
	attrs.apply_character_bonuses(ranger)
	var pistol = roster._weapons.get_weapon_by_id("pistol")
	_check(DamageCalculator.reach(pistol, 0, attrs) == 270, "preserve the ranger's reach")
	_check(is_equal_approx(DamageCalculator.calculate_damage(pistol, 0, attrs), 7.7)
			and "+10% 伤害" in ranger.passive_description, "ranger damage matches description")
	attrs.reset()
	# Direct scaling, three independent pellets, and bouncing projectiles use
	# the same ranged coefficient. The attack's geometry is not its scaling family.
	var factors := {"pistol":0.567, "revolver":1.134, "smg":0.315, "rocket_launcher":1.35,
		"crossbow":1.35, "shotgun":0.432, "rubber_ball":0.684, "star_bow":1.278, "whistle_dart":0.495}
	for weapon in roster._weapons.get_all_weapons():
		if weapon.weapon_type != WeaponData.WeaponType.RANGED:
			continue
		for tier in 4:
			var base := DamageCalculator.calculate_damage(weapon, tier, attrs)
			_check(base == weapon.base_damage[tier], "preserve base damage " + weapon.id)
			attrs.add_modifier("test", GameEnums.Attribute.RANGED_DAMAGE, 20)
			var added := DamageCalculator.calculate_damage(weapon, tier, attrs) - base
			var factor: float = [0.792, 0.846, 0.936, 1.008][tier] if weapon.id == "fetch_disc" else factors.get(weapon.id, 0.0)
			_check(is_equal_approx(added, 20.0 * factor), "ranged scaling " + weapon.id)
			attrs.remove_all_from_source("test")
	var laser = roster._weapons.get_weapon_by_id("laser_gun")
	attrs.add_modifier("test", GameEnums.Attribute.ELEMENTAL_DAMAGE, 20)
	_check(is_equal_approx(DamageCalculator.calculate_damage(laser, 3, attrs), 42.2), "laser still scales with element")
	attrs.free()


func _check_choices() -> void:
	var safe := root.get_visible_rect()
	var grid: Rect2 = armory.get_global_transform() * Rect2(52, 198, 768, 372)
	for character in roster._character_system.get_all_characters():
		roster._buttons_by_id[character.id].pressed.emit()
		roster._choose_weapon.pressed.emit()
		await process_frame
		var banned: Array[String] = character.banned_weapon_types
		_check(armory._tabs[1].disabled == ("MELEE" in banned), "melee restrictions")
		_check(armory._tabs[2].disabled == ("RANGED" in banned), "ranged restrictions")
		for w in roster._weapons.get_all_weapons():
			_check(armory._tiles.has(w.id) == (character.allows_weapon(w) and not w.legendary), "pool for " + character.id + " " + w.id)
		for tab in armory._tabs:
			if tab.disabled:
				continue
			tab.pressed.emit()
			await process_frame
			for tile in armory._tiles.values():
				if not tile.visible:
					continue
				_check(safe.encloses(tile.get_global_rect()), "card offscreen")
				_check(grid.encloses(tile.get_global_rect()), "card leaves grid")
				for child in tile.get_children():
					if child.visible:
						_check(tile.get_global_rect().encloses(child.get_global_rect()), "card content overflow " + tile.title.text)
		armory._back.pressed.emit()


func _check_start(id: String) -> void:
	var hero: String = {"shotgun":"ranger", "rubber_ball":"hunter", "tesla_coil":"engineer",
		"frost_bell":"mage", "riot_shield":"gladiator", "twin_fang":"brawler",
		"rivet_gun":"engineer", "impact_drill":"engineer"}[id]
	roster._buttons_by_id[hero].pressed.emit()
	roster._choose_weapon.pressed.emit()
	await process_frame
	_click(armory._tiles[id])
	var labels: Array = armory._stats.map(func(label): return label.text)
	var title: String = armory._title.text
	_check(roster._picked.id == id and armory._icon.texture != null, "click " + id)
	if id == "shotgun" or id == "rivet_gun":
		_key(KEY_ENTER)
	else:
		_click(armory._launch)
	await scene_changed
	var p = current_scene.player
	var wm = p.weapon_manager
	var data: WeaponData = wm.weapons[0].data
	_check(gm.run_seed == 12345 and wm.weapons.size() == 1 and data.id == id, "equip " + id)
	_check(data.display_name == title and gm.current_character.default_weapon_id() != id, "template preserved")
	var icon: Texture2D = wm.weapon_sprites[0].texture
	_check(icon.get_size() == Vector2(20,20) and icon.get_image().get_size() == Vector2i(96,96),
			id + " high-resolution art retains the combat orbit size")
	var attrs: AttributeSystem = p.attribute_system
	var damage := "%.1f" % DamageCalculator.calculate_damage(data, 0, attrs)
	_check(labels[0] == (damage + " × 3" if id == "shotgun" else damage), "preview damage " + id)
	_check(labels[1] == "%.2f 秒" % DamageCalculator.cooldown(data, 0, attrs), "preview interval " + id)
	_check(labels[2] == "%d px" % roundi(DamageCalculator.reach(data, 0, attrs)), "preview distance " + id)
	_check(labels[3] == "%d%%" % roundi(data.crit_chance[0] * 100), "preview crit " + id)
	_check(current_scene.shop_manager.can_purchase_weapon(data, 0, wm).will_merge, "starter can merge")
	if id in ["rivet_gun", "impact_drill"]:
		await _check_engineering(wm, data, attrs)
	current_scene.wave_manager._complete_wave()
	current_scene._sweep.finish()
	var shop = current_scene.shop_ui
	shop._gear_button.pressed.emit()
	shop._equipped[0].inspect.grab_focus()
	_check(title in shop._details.text and damage in shop._details.text, "actual equipped details " + id)
	await _select_screen()


func _check_engineering(wm, data: WeaponData, attrs: AttributeSystem) -> void:
	var gun := data.id == "rivet_gun"
	_check(data.damage_scaling == WeaponData.DamageScaling.ENGINEERING, "engineering scaling " + data.id)
	_check(wm.weapon_sprites[0].texture == root.get_node("SpriteGenerator").get_sprite("icon_" + data.id),
		"equipped icon " + data.id)
	var targets := []
	for x in [40, 100, 160] if gun else [40, -55, 130]:
		var target = load("res://scenes/enemies/enemy_base.tscn").instantiate()
		target.position = Vector2(x, -wm.WEAPON_ORBIT_RADIUS if gun else 0)
		current_scene.add_child(target)
		target.set_physics_process(false)
		target.current_hp = 100
		targets.append(target)
	# 让武器在正常物理帧中自动发射，首击后暂停后续开火。
	for tick in 4:
		await physics_frame
		if has_group("player_attacks"):
			break
	wm.set_physics_process(false)
	var shot = get_first_node_in_group("player_attacks")
	_check(shot != null, "starter fires " + data.id)
	if shot == null:
		return
	var expected := DamageCalculator.calculate_damage(data, 0, attrs)
	_check(shot.damage == expected and shot.weapon == data, "real attack uses preview stat")
	_check(shot.crit_chance_total == data.crit_chance[0], "real attack uses preview crit")
	for i in 20:
		await physics_frame
	var hit: float = 100 - targets[0].current_hp
	if gun:
		_check(is_equal_approx(hit, expected) and is_equal_approx(100 - targets[1].current_hp, hit), "rivet pierces first enemy once")
	else:
		_check(is_equal_approx(hit, expected) or is_equal_approx(hit, expected * data.crit_multiplier), "drill hits in front")
		_check(targets[0].knockback_velocity.length() == 32 and targets[1].current_hp == 100, "weak thrust, no back hit")
	_check(targets[2].current_hp == 100, "no third hit " + data.id)
	for target in targets:
		target.retire()
