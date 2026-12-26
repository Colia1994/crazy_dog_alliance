extends SceneTree

# 使用微信包中的中文字体复跑，可发现桌面默认字体未触发的宽度和行高问题。
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)


func _label(label: Label, minimum: int) -> void:
	var px := label.get_theme_font_size("font_size")
	var rect := label.get_global_rect()
	_check(px >= minimum, "small text %s at %d" % [label.text, px])
	_check(label.get_parent_control().get_global_rect().grow(1).encloses(rect), "outside card " + label.text)
	_check(root.get_visible_rect().encloses(rect), "outside viewport " + label.text)
	_check(label.get_line_count() <= label.get_visible_line_count(), "cut line " + label.text)
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		for line in label.text.split("\n"):
			var width := label.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			_check(width <= label.size.x + 1, "short box " + line)


func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.progress.wins = {"schnauzer":true, "ranger":true, "mage":true, "engineer":true}
	root.size = Vector2i(844,390)
	gm.go_to_character_select()
	await scene_changed
	var roster = current_scene
	roster.set_run_seed(123456789)
	for character in roster._character_system.get_all_characters():
		roster._show_dog(character)
		await process_frame
		var labels = roster._buttons_by_id[character.id].find_children("*", "Label", false, false)
		for label in labels:
			_label(label, 17)
		_check(not labels[0].get_rect().intersects(labels[2].get_rect()), "name overlaps role " + character.id)
		for label in [roster._breed, roster._details, roster._cost, roster._equipment_label, roster._loadout]:
			_label(label, 18)
		_check(roster._details.get_rect().end.y <= roster._cost.position.y, "trait overlaps cost " + character.id)
		_check(roster._cost.get_rect().end.y <= roster._keepsake.position.y, "cost overlaps keepsake " + character.id)
	roster._buttons_by_id.schnauzer.pressed.emit()
	roster._choose_weapon.pressed.emit()
	var armory = roster._armory
	# 强制复用刚刚展示过大号标题的卡片，在八列显示时不能沿用旧字宽。
	for tab in [3, 0, 2]:
		armory._tabs[tab].pressed.emit()
		await process_frame
		for tile in armory._tiles.values():
			if not tile.visible:
				continue
			_label(tile.title, 19)
			if tile.summary.visible:
				_label(tile.summary, 17)
			if not tile.marker.text.is_empty():
				_label(tile.marker, 16)
				_check(not tile.marker.get_rect().intersects(tile.art.get_rect()), "badge over gun " + tile.title.text)
	armory._tiles.shotgun.pressed.emit()
	await process_frame
	_check("×3" in armory._tiles.shotgun.summary.text, "missing pellet count")
	for label in [armory._title, armory._scaling, armory._state, armory._effect]:
		_label(label, 18)
	_check(not armory._title.get_rect().intersects(armory._scaling.get_rect()), "weapon name overlaps scaling")
	for label in armory._stats:
		_label(label, 21)

	root.size = Vector2i(667,375)
	gm.start_new_game(null, 0, 218, "shotgun")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	var options: Dictionary = game.level_up_manager._templates_by_tier[2]
	var ui = game.level_up_ui
	game.player.weapon_manager.add_weapon(game.item_database.get_weapon_by_id("gear_hound"), 3)
	ui.show_options(2, [options.ranged_damage, options.engineering, options.luck, options.max_hp],
			game.player.attribute_system, game.player.weapon_manager, true)
	await process_frame
	for card in ui._option_buttons:
		_label(card.get_child(2), 26)
		_label(card.get_child(3), 22)
		_label(card.get_child(5), 19)
	ui.hide()
	game.wave_manager._complete_wave()
	game._sweep.finish()
	for i in 20:
		await process_frame
	var shop = game.shop_ui
	var db = game.item_database
	var offers := [db.get_weapon_by_id("shotgun"), db.get_item_by_id("coffee"),
		db.get_weapon_by_id("tesla_coil"), db.get_weapon_by_id("gear_hound")]
	for i in offers.size():
		var slot = game.shop_manager.get_slot(i)
		slot.item_data = offers[i]
		slot.is_weapon = offers[i] is WeaponData
		slot.item_tier = i if slot.is_weapon else offers[i].tier
		slot.price = 123
	game._refresh_shop_ui()
	await process_frame
	for offer in shop._offers:
		_label(offer.title, 25)
		for label in [offer.kind, offer.badge, offer.description, offer.preview]:
			_label(label, 18)
	var coffee = shop._offers[1]
	_label(coffee.cost_line, 18)
	_label(coffee.link_summary, 18)
	coffee.link_button.pressed.emit()
	await process_frame
	var links = shop._link_panel
	_check(links.visible and links._footnote.visible, "expected weapon comparison")
	for label in [links._base, links._item, links._weapon, links._mode, links._footnote]:
		_label(label, 18)
	for label in links._rows.find_children("*", "Label", true, false):
		_label(label, 19)
	links.close()
	# 快装弹鼓同时提高秒伤和降低射程，叠加鹰眼镜片时联动摘要最容易被截掉。
	var slot = game.shop_manager.get_slot(1)
	slot.item_data = db.get_item_by_id("drum_mag")
	slot.item_tier = slot.item_data.tier
	game._refresh_shop_ui()
	await process_frame
	var summary: Label = shop._offers[1].link_summary
	_label(summary, 18)
	_check("秒伤↑" in summary.text and "射程↓" in summary.text, "missing tradeoff " + summary.text)
	for id in ["drum_mag", "hawk_lens"]:
		game.shop_manager.owned_items.append(db.get_item_by_id(id))
	gm.current_level = 28
	gm.current_wave = 19
	game._refresh_shop_ui()
	await process_frame
	_label(summary, 18)
	_label(shop._wave_label, 18)
	_check(shop._wave_label.get_rect().end.x < shop._keepsake.position.x, "wave overlaps keepsake")
	shop._build_button.pressed.emit()
	await process_frame
	var button: Button = shop._bag_link
	var bounds := button.get_theme_font("font").get_multiline_string_size(button.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size"))
	_check(button.visible and shop._bag_links.stack, "expected multi-item combo")
	_check(bounds.x <= 364 and bounds.y <= 58, "clipped inventory links " + button.text)
	print("Menu legibility failures: ", failures)
	quit(int(failures > 0))
