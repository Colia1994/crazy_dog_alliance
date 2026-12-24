# godot --headless --fixed-fps 60 --script res://tests/mobile_shop.gd
extends SceneTree

const Page := preload("res://scripts/ui/screen_page.gd")
const WINDOWS := [Vector2i(667,375), Vector2i(844,390), Vector2i(1024,768), Vector2i(2077,960)]

var failures := 0
var shop
var game


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error("%s %s" % [root.size, reason])


# 同一根手指的位置同时发出触控和兼容鼠标事件。不可只调 pressed 跳过命中测试。
func _tap(button: Button) -> void:
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = point
		touch.pressed = down
		root.push_input(touch, false)
		var click := InputEventMouseButton.new()
		click.device = InputEvent.DEVICE_ID_EMULATION
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.pressed = down
		root.push_input(click, false)


func _check_bounds(panel: Control) -> void:
	var bounds := panel.get_global_rect().grow(1)
	for child in panel.find_children("*","Control",true,false):
		if child.is_visible_in_tree():
			_check(bounds.encloses(child.get_global_rect()), "panel overflow " + str(child.get_global_rect()))
			if child is Label or child is Button:
				for hint in ["右键", "回车", "方向键", "Esc", "    R", "    B"]:
					_check(not hint in child.text and not hint in child.tooltip_text, "desktop hint " + child.text)


func _test_screen(dim: Vector2i) -> void:
	root.size = dim
	for frame in 2:
		await process_frame
	var view := root.get_visible_rect()
	var pad := Page.margins(view.size, {"windowWidth":dim.x, "windowHeight":dim.y,
			"safeArea":{"left":47,"right":dim.x-47}}, {"left":dim.x-100,"top":8,"height":32})
	shop._place_page(pad)
	var safe := view.grow_side(SIDE_LEFT,-pad.x).grow_side(SIDE_RIGHT,-pad.y).grow(1)
	for node in [shop._gear_button, shop._build_button, shop._reroll_button, shop._next_wave_button]:
		_check(safe.encloses(node.get_global_rect()), "controls inside safe area")
	_check_bounds(shop._toolbar)
	_check_bounds(shop._gear_view)
	for card in shop._offers:
		_check_bounds(card.panel)
		_check(card.lock.size.y >= 50 and card.buy.size.y >= 58, "tap targets")
		_check(not card.kind.get_rect().intersects(card.badge.get_rect()), "rarity and type distinct")
		_check(not card.badge.get_rect().intersects(card.lock.get_rect()), "type and lock distinct")
	var offer = shop._offers[0]
	var funds: int = game.economy_manager.get_materials()
	_tap(offer.lock)
	_check(offer.locked and offer.lock.text == "已锁定" and offer.panel.get_theme_stylebox("panel").border_width_left > 0,
			"one tap locks the offer and lights the border")
	_tap(offer.lock)
	_check(not offer.locked and offer.lock.text == "锁定", "second tap releases the offer")

	_tap(shop._gear_button)
	await process_frame
	_check(shop._weapon_view.visible and not shop._build_view.visible, "open weapon sheet")
	_check(safe.encloses(shop._weapon_view.get_global_rect()), "weapon sheet safe")
	_check_bounds(shop._weapon_view)
	_check(shop._veil.get_global_rect().encloses(view), "shade full viewport")
	_tap(offer.lock)
	_check(not offer.locked and offer.buy.get_focus_mode_with_override() == Control.FOCUS_NONE, "weapon sheet blocks offers and focus")
	_tap(shop._gear_back)
	_check(not shop._veil.visible and offer.buy.get_focus_mode_with_override() != Control.FOCUS_NONE, "return to store")
	_tap(shop._build_button)
	await process_frame
	_check(shop._build_view.visible and not shop._weapon_view.visible, "open all items")
	_check(safe.encloses(shop._build_view.get_global_rect()), "item sheet safe")
	_check_bounds(shop._build_view)
	_tap(shop._next_page)
	await process_frame
	_check(shop._bag_page.text == "2 / 2" and shop._next_page.disabled, "second page by touch")
	_tap(shop._bag_buttons[1])
	_check(shop._link_panel.visible and shop._bag[11].name in shop._link_panel._title.text, "item details")
	_tap(shop._link_panel._back)
	_check(shop._build_view.visible and not shop._link_panel.visible, "return one level")
	_tap(shop._prev_page)
	_tap(shop._build_back)
	_check(not shop._veil.visible and game.economy_manager.get_materials() == funds, "browsing is free")


func _test_actions() -> void:
	var wm = game.player.weapon_manager
	var before: int = game.economy_manager.get_materials()
	_check("可合并" in shop._gear_button.text, "merge opportunity surfaced on shelf")
	_tap(shop._gear_button)
	var pair = shop._equipped[1]
	_check(pair.merge.visible and not pair.merge.disabled and shop._equipped[2].merge.disabled, "exact pair")
	_tap(pair.merge)
	_check(shop._confirm_merge.visible and "T2" in shop._details.text and "失去" in shop._details.text,
			"show result and set loss before merging")
	_tap(pair.merge)
	_check(not shop._confirm_merge.visible and wm.weapons.size() == 6, "repeat tap cancels")
	_tap(pair.merge)
	_tap(shop._confirm_merge)
	_check(wm.weapons.size() == 5 and wm.weapons[0].tier == 1 and not shop._confirm_merge.visible,
			"combine only once")
	_check(game.economy_manager.get_materials() == before and shop._equipped[0].merge.disabled, "no debit or stale action")
	var quote: int = shop._equipped[0].price
	_tap(shop._equipped[0].sell)
	_tap(shop._gear_back)
	_check(not shop._confirm_sale.visible and wm.weapons.size() == 5, "return cancels sale")
	_tap(shop._gear_button)
	_tap(shop._equipped[0].sell)
	_tap(shop._confirm_sale)
	_check(wm.weapons.size() == 4 and game.economy_manager.get_materials() == before + quote, "one sale")
	_tap(shop._gear_back)
	_tap(shop._offers[0].buy)
	_check(not shop._offers[0].buy.visible and game.economy_manager.get_materials() == before + quote - 7, "buy once")
	_tap(shop._next_wave_button)
	_check(not shop.visible and not paused, "leave shop")


func _run() -> void:
	var gm := root.get_node("GameManager")
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	root.focus_exited.disconnect(game._on_focus_lost)
	shop = game.shop_ui
	game.economy_manager.add_materials(400)
	game.wave_manager._complete_wave()
	game._sweep.finish()
	var db = game.item_database
	for id in ["fist", "pistol", "laser_gun", "wrench", "tesla_coil"]:
		game.player.weapon_manager.add_weapon(db.get_weapon_by_id(id))
	for item in db.get_all_items().slice(0, 13):
		game.shop_manager.owned_items.append(item)
		game.player.attribute_system.apply_item_bonuses(item)
	var first = game.shop_manager.get_slot(0)
	first.item_data = db.get_item_by_id("coffee")
	first.is_weapon = false
	first.item_tier = first.item_data.tier
	first.price = 7
	game._refresh_shop_ui()
	_check(not shop._veil.visible and not shop._weapon_view.visible and not shop._build_view.visible, "start compact")
	_check(shop._pocket_icons.filter(func(icon): return icon.is_visible_in_tree()).size() == 3
			and "+10" in shop._overflow.text, "preview three different owned items")
	for window in WINDOWS:
		await _test_screen(window)
	_test_actions()
	print("Mobile shop checks failed: ", failures)
	quit(int(failures != 0))
