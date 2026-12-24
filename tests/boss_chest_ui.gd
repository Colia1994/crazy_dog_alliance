# godot --headless --fixed-fps 60 --script res://tests/boss_chest_ui.gd
extends SceneTree

const Page := preload("res://scripts/ui/screen_page.gd")
var panel
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var failures := 0
var claims: Array[int] = []
var returns := 0
var leaked := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error("%s %s" % [root.size, reason])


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


func _run() -> void:
	root.add_child(db)
	root.add_child(attrs)
	var behind := Button.new()
	behind.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(behind)
	behind.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	behind.pressed.connect(func(): leaked += 1)
	panel = load("res://scripts/ui/boss_chest_ui.gd").new()
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(panel)
	panel.claimed.connect(func(i): claims.append(i); panel.hide())
	panel.back_requested.connect(func(): returns += 1; panel.hide())
	paused = true
	for size in [Vector2i(667, 375), Vector2i(844, 390), Vector2i(1024, 768)]:
		await _test_screen(size)
	await _test_catalog()
	print("Boss chest UI failures: ", failures)
	quit(int(failures != 0))


func _test_screen(dim: Vector2i) -> void:
	root.size = dim
	for frame in 2:
		await process_frame
	var view := root.get_visible_rect()
	var pad := Page.margins(view.size, {"windowWidth":dim.x, "windowHeight":dim.y,
		"safeArea":{"left":47,"right":dim.x-47}}, {"left":dim.x-100,"top":8,"height":32})
	panel._place_page(pad)
	var options: Array[Dictionary] = [
		{"data":db.get_weapon_by_id("shotgun"), "tier":3, "upgrade_index":2, "hint":"霰弹枪 T2 → T4"},
		{"data":db.get_item_by_id("dog_bone"), "tier":3, "upgrade_index":-1, "hint":"生存道具 · 立即生效"},
		{"data":db.get_item_by_id("hawk_lens"), "tier":2, "upgrade_index":-1, "hint":"远程成对 · 远程+3"},
	]
	var count := claims.size()
	panel.show_chest(20, options, attrs)
	await process_frame
	var safe := view.grow_side(SIDE_LEFT,-pad.x).grow_side(SIDE_RIGHT,-pad.y).grow(1)
	for node in panel.find_children("*", "Button", true, false):
		_check(safe.encloses(node.get_global_rect()), "safe tap target")
	_check(panel._covers[0].get_global_rect().encloses(view), "blocks full viewport")
	_check(panel._selected == -1 and panel._claim_btn.disabled, "no default reward")
	_check("每发" in panel._cards[0].effect.text and "T2" in panel._cards[0].hint.text,
			"shotgun and original tier shown")
	_tap(panel._claim_btn)
	_tap(panel._choices[0])
	_tap(panel._choices[0])
	_check(panel._selected == 0 and claims.size() == count and not panel._claim_btn.disabled,
			"double tapping only selects")
	_tap(panel._back_btn)
	panel._claim_btn.pressed.emit()
	_check(returns == count + 1 and claims.size() == count and not panel.visible, "free return")
	panel.show_chest(20, options, attrs)
	_check(panel._claim_btn.disabled and panel._selected == -1, "clear stale selection")
	_tap(panel._choices[1])
	_tap(panel._choices[2])
	_check("鹰眼镜片" in panel._claim_btn.text and panel._selected == 2, "latest choice wins")
	_tap(panel._claim_btn)
	_tap(panel._claim_btn)
	panel._claim_btn.pressed.emit()
	panel._back_btn.pressed.emit()
	_check(claims.size() == count + 1 and claims.back() == 2 and returns == count + 1, "claim once")
	_check(not panel.visible and leaked == 0, "no second tap through to shop")


func _test_catalog() -> void:
	var offers: Array[Dictionary] = []
	for weapon in db.get_all_weapons():
		offers.append({"data":weapon,"tier":3,"upgrade_index":-1,"hint":"新增远程 · 第 6 把"})
	for item in db.get_all_items():
		if item.tier >= 2:
			offers.append({"data":item,"tier":item.tier,"upgrade_index":-1,"hint":"生存道具 · 已有 10 件"})
	for start in range(0, offers.size(), 3):
		panel.show_chest(125, offers.slice(start, start + 3), attrs)
		for frame in 2:
			await process_frame
		for i in 3:
			var card: Dictionary = panel._cards[i]
			var button: Button = panel._choices[i]
			if not button.visible:
				continue
			_check(card.icon.texture != null and "125" in panel._subtitle.text, "icon and current wave")
			for field in [card.kind, card.title, card.hint, card.effect]:
				_check(button.get_global_rect().grow(1).encloses(field.get_global_rect()), "card bounds " + field.text)
			_check(card.effect.size.y <= 90 and card.effect.get_line_count() <= 3, card.title.text)
			_check(not card.title.get_rect().intersects(card.effect.get_rect()), "label fits above effect")
			_check(not card.effect.get_rect().intersects(card.hint.get_rect()), "effect fits above hint")
	print("Chest catalog checks: ", offers.size())
