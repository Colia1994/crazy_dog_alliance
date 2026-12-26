extends SceneTree

const Progress := preload("res://scripts/core/crew_progress.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.progress = Progress.new("")
	root.size = Vector2i(844,390)
	for locked in [true, false]:
		if not locked:
			gm.progress.wins = {"schnauzer":true, "ranger":true, "mage":true, "engineer":true}
		gm.go_to_character_select()
		await scene_changed
		var roster = current_scene
		for c in roster._character_system.get_all_characters():
			var tile: Button = roster._buttons_by_id[c.id]
			var portrait: TextureRect = roster._tiles[c.id]
			var icon: TextureRect = roster._gear_icons[c.id]
			var labels := tile.find_children("*", "Label", false, false)
			var previous = roster._picked
			tile.pressed.emit()
			await process_frame
			_check(roster._shown.id == c.id and roster._role.text == c.role and roster._description.text == c.tactic,
					c.id + " role and recommended opener")
			_check(labels[2].text == c.role and labels[2].get_theme_font_size("font_size") >= 19,
					c.id + " play style readable even when locked")
			_check(icon.texture != null and icon.texture == roster._weapon_icon.texture, c.id + " starting weapon")
			_check(not icon.get_global_rect().intersects(labels[2].get_global_rect()), c.id + " weapon label")
			for label: Label in labels:
				_check(not label.get_global_rect().intersects(portrait.get_global_rect()), c.id + " portrait")
				_check(not label.get_global_rect().intersects(roster._marker.get_global_rect()), c.id + " selection marker")
			_check(roster._card.get_rect().size.x >= roster._description.get_rect().end.x, c.id + " tactic width")
			if not gm.is_unlocked(c):
				_check(roster._picked == previous and roster._choose_weapon.disabled, c.id + " preview only")
				continue
			var alternate: WeaponData = roster._weapons.get_weapon_by_id("knife" if c.id == "hunter" else "laser_gun")
			if not c.allows_weapon(alternate):
				alternate = roster._weapons.get_weapon_by_id("knife")
			roster._equip(alternate)
			_check(roster._description.text == c.opener_hint(alternate) and icon.texture == roster._weapon_icon.texture,
					c.id + " manual choice updates both displays")
			if c.id == "hunter":
				_check("无法触发远射" in roster._description.text, "no sniper claim for a knife")
			if c.id == "samoyed":
				_check("没有溅射" in roster._description.text, "no splash claim for a laser")
			for weapon in roster._catalog:
				if c.allows_weapon(weapon):
					roster._equip(weapon)
					_check(roster._description.get_minimum_size().x <= 396,
							c.id + " alternate hint fits " + weapon.id)
			roster._equip(roster._weapons.get_weapon_by_id(c.default_weapon_id()))
			_check(roster._description.text == c.tactic, c.id + " restore recommendation")
	print("Crew identity checks failed: ", failures)
	quit(1 if failures else 0)
