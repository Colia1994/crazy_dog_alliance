extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/pause_items.gd
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.start_new_game(null, 0, 12345, "fist")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	var ui = game.pause_menu
	var grid = ui._items_container
	game._pause_game()
	await process_frame
	_check("持有道具" in ui._items_title.text and grid.get_child_count() == 1 and
			"尚未" in grid.get_child(0).text, "empty inventory")
	_check(ui._resume_button.has_focus(), "resume receives focus")
	_key(KEY_ESCAPE)
	_check(not paused and not ui.visible, "escape resumes")

	var db = game.item_database
	var owned = game.shop_manager.owned_items
	for item in db.get_all_items():
		owned.append(item)
	owned.append(db.get_item_by_id("coffee"))
	var player = game.player
	game.player = null
	var empty: Dictionary = game._build_pause_data()
	game.player = player
	_check(empty.weapons.is_empty() and empty.hp == 0 and not empty.items.is_empty(), "pause without player")
	for id in ["twin_fang","laser_gun","rubber_ball","wrench","pistol"]:
		game.player.weapon_manager.add_weapon(db.get_weapon_by_id(id))
	var data: Dictionary = game._build_pause_data()
	_check(data.items.size() == db.get_all_items().size() and data.weapons.size() == 6, "full loadout")
	game._pause_game()
	for i in 5:
		await process_frame
	_check(root.get_visible_rect().encloses(ui._center_panel.get_global_rect()), "pause stays on screen")
	_check_weapons(ui._weapons_container, game.player.weapon_manager.weapons)
	_check(grid.get_child_count() == data.items.size() and "上下滑动" in ui._items_hint.text, "scroll guidance")
	_check(ui._items_scroll.get_global_rect().encloses(grid.get_child(5).get_global_rect()), "two complete rows")
	for i in data.items.size():
		var entry = data.items[i]
		var card = grid.get_child(i)
		var labels := {}
		for label in card.find_children("*", "Label", true, false):
			labels[label.text] = label
			_check(card.get_global_rect().encloses(label.get_global_rect()), "card bounds " + entry.id)
		_check(labels.has(entry.category) and labels.has(entry.base_description), "category and effect " + entry.id)
		_check(card.find_children("*", "TextureRect", true, false)[0].texture != null, "icon " + entry.id)
		if entry.id == "coffee":
			_check(labels.has("×2/4"), "duplicate count and stack limit")
		if entry.id in ["flux_core", "wolf_medal"]:
			var active: bool = entry.id == "wolf_medal"
			var tint: Color = ui.A.MINT if active else ui.A.GOLD
			_check(entry.pair_active == active and labels.has(entry.pair_hint) and
					labels[entry.pair_hint].get_theme_color("font_color") == tint, "separate conditional bonus " + entry.id)

	for i in data.items.size():
		_key(KEY_DOWN)
	await process_frame
	var scroll = ui._items_scroll
	_check(scroll.scroll_vertical > 0 and scroll.get_global_rect().encloses(grid.get_child(-1).get_global_rect()),
			"keyboard reaches last item")
	var bottom: int = scroll.scroll_vertical
	_key(KEY_UP)
	_check(scroll.scroll_vertical < bottom, "scroll back")
	_key(KEY_ENTER)
	_check(not paused and not ui.visible, "enter resumes")
	game._pause_game()
	await process_frame
	_check(scroll.scroll_vertical == 0, "reopen at first item")
	print("Pause inventory checks failed: ", failures)
	quit(1 if failures else 0)


func _check_weapons(row: HBoxContainer, slots: Array) -> void:
	var scroll: ScrollContainer = row.get_parent()
	_check(not scroll.get_h_scroll_bar().visible and row.get_child_count() == 6, "six visible weapons")
	var families := []
	for i in slots.size():
		var weapon: WeaponData = slots[i].data
		var card: Control = row.get_child(i)
		var family: String = BuildRules.NAMES[weapon.damage_scaling]
		var category := family + "武器"
		families.append(family)
		_check(scroll.get_global_rect().encloses(card.get_global_rect()), "weapon card bounds " + weapon.id)
		var labels := {}
		for label in card.find_children("*", "Label", true, false):
			labels[label.text] = label
			_check(card.get_global_rect().encloses(label.get_global_rect()) and
					label.get_line_count() <= label.get_visible_line_count(), "weapon label bounds " + weapon.id)
		_check(labels.has(category) and labels.has(weapon.display_name) and labels.has(weapon.description)
				and labels.has("T%d" % (slots[i].tier + 1)), "weapon details " + weapon.id)
		var icon = card.find_children("*", "TextureRect", true, false)[0]
		_check(icon.texture != null and icon.texture == root.get_node("SpriteGenerator").get_sprite("icon_" + weapon.id)
				and card.get_global_rect().encloses(icon.get_global_rect()), "weapon icon " + weapon.id)
	for family in BuildRules.NAMES:
		_check(family in families, "family coverage " + family)
