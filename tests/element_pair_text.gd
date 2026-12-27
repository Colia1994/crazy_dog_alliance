# godot --headless --fixed-fps 60 --script res://tests/element_pair_text.gd
extends SceneTree

const Page := preload("res://scripts/ui/screen_page.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	for other in ["sword", "shotgun"]:
		await _check_pair(other)
	print("Element loss text failures: ", failures)
	quit(int(failures > 0))


func _check_pair(other: String) -> void:
	var gm = root.get_node("GameManager")
	gm.start_new_game(null, 0, 218, "flamethrower")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	var ui = game.shop_ui
	var wm = game.player.weapon_manager
	var db = game.item_database
	for id in ["flamethrower", other, other]:
		wm.add_weapon(db.get_weapon_by_id(id))
	var attrs: AttributeSystem = game.player.attribute_system
	var guarded := other == "shotgun"
	var loss := "失去 元素2件 · 移速+4% 回复+1 闪避+6%"
	for id in ["aurora_lamp", "static_pin"] if guarded else ["aurora_lamp"]:
		var item = db.get_item_by_id(id)
		game.shop_manager.owned_items.append(item)
		attrs.apply_item_bonuses(item)
	loss += " 攻速+6% 混搭伤害+30% 护甲+2" if guarded else " 混搭伤害+30%"
	game._recompute_dynamic_passives()
	game.wave_manager._complete_wave()
	game._sweep.finish()
	for frame in 20:
		await process_frame
	game._refresh_shop_ui()
	ui._gear_button.pressed.emit()
	for dim in [Vector2i(667, 375), Vector2i(844, 390)]:
		root.size = dim
		for frame in 2:
			await process_frame
		var view := root.get_visible_rect()
		var pad := Page.margins(view.size, {"windowWidth": dim.x, "windowHeight": dim.y,
				"safeArea": {"left": 47, "right": dim.x - 47}}, {"left": dim.x - 100, "top": 8, "height": 32})
		ui._place_page(pad)
		for merging in [false, true]:
			var weapon = ui._equipped[0]
			var action = weapon.merge if merging else weapon.sell
			action.pressed.emit()
			await process_frame
			var details: Label = ui._details
			var button: Button = ui._confirm_merge if merging else ui._confirm_sale
			_check(button.visible and not details.get_global_rect().intersects(button.get_global_rect()), "controls")
			_check(details.get_theme_font_size("font_size") >= 19 and details.get_line_count() <= 2, "legible size")
			var start := details.text.find(loss)
			_check(start >= 0 and ("护甲+2" in details.text) == guarded, "loss text " + details.text)
			if start >= 0:
				var row := details.get_character_bounds(start).position.y
				for i in range(start, start + loss.length()):
					if details.text[i] == " ":
						continue
					var glyph := details.get_character_bounds(i)
					_check(glyph.has_area() and Rect2(Vector2.ZERO, details.size).grow(1).encloses(glyph), "clipped")
					if glyph.position.y != row:
						_check(false, "split bonus at %s on %s" % [details.text.substr(i), dim])
						break
			action.pressed.emit()
	var armor := attrs.get_attribute(GameEnums.Attribute.ARMOR)
	var damage := attrs.get_attribute(GameEnums.Attribute.DAMAGE)
	ui._equipped[0].merge.pressed.emit()
	ui._confirm_merge.pressed.emit()
	_check(wm.get_weapon_count() == 3 and wm.weapons[0].tier == 1, "one actual T2 after merging")
	_check(attrs.get_attribute(GameEnums.Attribute.ARMOR) == armor - (2 if guarded else 0), "only guard lost")
	_check(attrs.get_attribute(GameEnums.Attribute.DAMAGE) == damage - 30, "mixed damage removed")
