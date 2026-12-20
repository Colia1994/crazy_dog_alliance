extends SceneTree

const Stat := GameEnums.Attribute
var failures := 0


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
	current_scene.set_run_seed(218)
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	var game = current_scene
	var shop = game.shop_ui
	var dialog = shop._link_panel
	var stats = shop._attribute_panel
	game.wave_manager._complete_wave()
	game.economy_manager.add_materials(200)
	for i in 4:
		var slot = game.shop_manager.get_slot(i)
		slot.item_data = game.item_database.get_item_by_id(["tracer_round","drum_mag","hand_wrap","hawk_lens"][i])
		slot.is_weapon = false
		slot.item_tier = slot.item_data.tier
		slot.price = 10
	game._refresh_shop_ui()
	for frame in 24: await process_frame
	var drum = shop._offers[1]
	_check(not drum.links.stack and drum.links.benefit and not shop._offers[2].links.benefit, "weapon-specific hints")
	_click(shop._offers[0].buy)
	_check(not shop._offers[0].link_button.visible and drum.links.stack and "曳光弹" in drum.link_item.text,
			"replace link after buying a matching item")
	var balance: int = game.economy_manager.get_materials()
	var state: Dictionary = game.player.attribute_system.snapshot()
	_click(drum.link_button)
	await process_frame
	_check(dialog.visible and "快装弹鼓" in dialog._title.text and "左轮" in dialog._weapon.text,
			"shop opens real item details")
	_check(dialog._rows.get_child_count() >= 4 and dialog._rows.get_child(1).get_child(2).get_theme_color("font_color") == shop.A.CORAL,
			"highlight range penalty beside DPS")
	_key(KEY_B)
	_click(shop._next_wave_button)
	_check(dialog.visible and paused and shop._gear_view.visible, "no click or B through item details")
	_key(KEY_ESCAPE)
	_check(not dialog.visible and drum.link_button.has_focus(), "return to item")
	_click(shop._stat_buttons[Stat.CRIT_CHANCE])
	_check(stats.visible and stats._selected == Stat.CRIT_CHANCE, "click a stat directly")
	_key(KEY_RIGHT)
	_check(stats._selected == Stat.ENGINEERING, "keyboard picks another stat")
	_key(KEY_ESCAPE)
	_check(not stats.visible and shop._stat_buttons[Stat.CRIT_CHANCE].has_focus(), "return to attribute")
	_key(KEY_B)
	_click(shop._bag_link)
	_check(dialog.visible and "曳光弹" in dialog._title.text and "当前" in dialog._mode.text, "one owned copy")
	_key(KEY_ESCAPE)
	_check(not dialog.visible and shop._build_view.visible, "Esc returns one level")
	_key(KEY_ESCAPE)
	_check(game.economy_manager.get_materials() == balance and game.player.attribute_system.snapshot() == state,
			"inspection is read-only")
	_click(shop._next_wave_button)
	await process_frame
	game._pause_game()
	var menu = game.pause_menu
	for frame in 4: await process_frame
	_click(menu._attribute_button)
	_check(menu._attribute_panel.visible, "pause attribute panel")
	_key(KEY_ESCAPE)
	_check(paused and menu.visible and not menu._attribute_panel.visible, "attribute panel does not unpause")
	var link = menu._items_container.find_children("*", "Button", true, false)[0]
	_click(link)
	_check(menu._link_panel.visible and "曳光弹" in menu._link_panel._title.text, "pause item links")
	_key(KEY_ESCAPE)
	_check(paused and menu.visible and link.has_focus(), "return to inventory")
	_key(KEY_ESCAPE)
	_check(not paused, "resume after closing overlays")
	print("Loadout details failed: ", failures)
	quit(int(failures > 0))
