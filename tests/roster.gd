extends SceneTree

const Art := preload("res://scripts/utils/dog_portraits.gd")
const Motion := preload("res://scripts/utils/dog_motion.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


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


func _run() -> void:
	var manager := root.get_node("GameManager")
	manager.progress.wins = {"schnauzer":true, "ranger":true, "mage":true, "engineer":true}
	manager.go_to_character_select()
	await scene_changed
	var roster = current_scene
	await process_frame
	_check(roster._buttons_by_id.size() == 16 and roster._character_system.get_unlocked_characters().size() == 16,
			"all sixteen dogs after required victories")
	_key(KEY_RIGHT)
	_check(roster._selected_character.id == "apprentice", "arrow updates selected character")
	roster.set_run_seed(751)
	_key(KEY_ENTER)
	await process_frame
	_check(roster._armory.visible, "enter opens armory")
	_key(KEY_ESCAPE)
	await process_frame
	_check(roster._seed.text == "751" and roster._choose_weapon.has_focus(), "return preserves seed and focus")

	var previous: TextureRect
	var roles := []
	var colors := []
	for c in roster._character_system.get_unlocked_characters():
		var button: Button = roster._buttons_by_id[c.id]
		button.grab_focus()
		await process_frame
		_check(roster._selected_character == c and roster._name.text == c.display_name, c.id + " focus")
		_check(button.get_global_rect().encloses(roster._marker.get_global_rect()), c.id + " selected badge")
		var role: String = roster._role.text
		var tint: Color = roster._role.get_theme_color("font_color")
		_check(not role.is_empty() and role not in roles and tint not in colors, c.id + " unique role and color")
		_check(tint == Art.accent(c.id) and roster._choose_weapon.get_theme_stylebox("normal").bg_color == tint,
				c.id + " role and primary button use the same accent")
		if previous:
			_check(previous.scale == Vector2.ONE and previous.rotation == 0.0, c.id + " last tile settles")
		previous = roster._tiles[c.id]
		roles.append(role)
		colors.append(tint)
		var labels := []
		var picture := false
		for child in button.get_children():
			_check(button.get_global_rect().encloses(child.get_global_rect()), c.id + " tile overflow")
			if child is Label:
				labels.append(child.text)
				if child.text == role:
					_check(child.get_theme_color("font_color") == tint, c.id + " role color")
			if child is TextureRect:
				picture = child.texture != null and child.texture == roster._portrait.texture
				_check(not child.get_global_rect().intersects(roster._marker.get_global_rect()), c.id + " badge overlaps portrait")
		_check(c.display_name in labels and c.description.get_slice("，", 0) in labels and role in labels and picture, c.id + " visible name, role and portrait")
		var portrait: TextureRect = roster._portrait
		_check(portrait.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, c.id + " smooth portrait")
		var resting := portrait.get_transform()
		roster._elapsed = Motion.TIMING[c.id].z + 0.03
		roster._update_pose()
		_check(portrait.texture == root.get_node("SpriteGenerator").get_sprite("blink_" + c.id)
				and previous.texture == portrait.texture, c.id + " matching expression")
		_check(portrait.get_transform() != resting, c.id + " active portrait in motion")
		var gains: Label = roster._details
		var cost: Label = roster._cost
		_check(gains.get_line_count() <= gains.get_visible_line_count() and cost.get_line_count() <= cost.get_visible_line_count(), c.id + " clipped passive")
		_check(not gains.get_rect().intersects(cost.get_rect()), c.id + " benefit and cost overlap")
		_check(roster._picked.id == c.default_weapon_id() and roster._picked.display_name in roster._loadout.text
			and str(c.max_weapons) in roster._loadout.text, c.id + " loadout")
		_check(gains.text == c.passive_description and not gains.text.is_empty(), c.id + " advantage text")
		_check(cost.text == ("无额外限制" if c.restriction_description.is_empty() else c.restriction_description),
				c.id + " restriction text")
		match c.id:
			"apprentice": _check("偶数级最大生命 -1" in cost.text, "conditional health cost")
			"brawler", "gladiator": _check("禁用远程" in cost.text, c.id + " ranged ban")
			"ranger": _check("禁用近战" in cost.text, "melee ban")
			"one_armed": _check("最多 1 把武器" in cost.text, "single weapon limit")
			"hunter": _check("-100 收获" in cost.text, "harvest penalty")
			"chunky": _check("-100% 生命窃取" in cost.text, "life steal penalty")
			"mage": _check("各 -5" in cost.text, "non-elemental penalty")
			"entrepreneur": _check("-25% 商店价格" in gains.text, "discount is a benefit")
			"well_rounded": _check(gains.get_line_count() == 1, "avoid orphaned harvest character")
	_key(KEY_RIGHT)
	var random_button := root.gui_get_focus_owner()
	_check(random_button is Button and "随机队员" in random_button.text, "random tile reachable")
	_key(KEY_ENTER)
	_check(roster._buttons_by_id[roster._selected_character.id].get_global_rect().encloses(roster._marker.get_global_rect()), "random selection marker")
	print("Roster checks failed: ", failures)
	quit(int(failures > 0))
