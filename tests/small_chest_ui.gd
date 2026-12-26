# godot --headless --fixed-fps 60 --script res://tests/small_chest_ui.gd
extends SceneTree

var panel
var attrs := AttributeSystem.new()
var offers: Array[Dictionary] = []
var claims: Array[int] = []
var returns := 0
var next_source := ""
var failures := 0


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


func _cancel() -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = down
		root.push_input(key, true)


func _claimed(index: int) -> void:
	claims.append(index)
	if next_source.is_empty():
		panel.hide()
	else:
		# 同帧交给下一箱，不依赖隐藏或重新创建面板清空选择。
		panel.show_chest(10, offers, attrs, next_source)
		next_source = ""


func _run() -> void:
	var db := ItemDatabase.new()
	root.add_child(db)
	root.add_child(attrs)
	for id in ["coffee", "fertilizer", "metal_detector"]:
		var item := db.get_item_by_id(id)
		offers.append({"data":item, "tier":item.tier, "upgrade_index":-1, "hint":"%s道具" % item.category})
	panel = load("res://scripts/ui/boss_chest_ui.gd").new()
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(panel)
	panel.claimed.connect(_claimed)
	panel.back_requested.connect(func(): returns += 1)
	paused = true
	for dim in [Vector2i(667, 375), Vector2i(844, 390), Vector2i(1024, 768)]:
		root.size = dim
		await process_frame
		await _test_sequence()
	print("Small chest UI failures: ", failures)
	quit(int(failures != 0))


func _test_sequence() -> void:
	claims.clear()
	var previous := returns
	panel.show_chest(10, offers, attrs, "精英")
	await process_frame
	_check("小宝箱" in panel._title.text and "精英" in panel._subtitle.text, "elite chest")
	_check(panel._skip_btn.visible and not panel._back_btn.visible and panel._claim_btn.disabled, "no report")
	for node in panel.find_children("*", "Button", true, false):
		if node.is_visible_in_tree():
			_check(root.get_visible_rect().encloses(node.get_global_rect()), "mobile button bounds")
	_cancel()
	panel._back_btn.pressed.emit()
	_check(panel.visible and returns == previous, "no shortcut to report")
	_tap(panel._choices[1])
	_tap(panel._skip_btn)
	_check(claims.is_empty() and "确认放弃" in panel._claim_btn.text, "ask before discarding")
	_tap(panel._skip_btn)
	_check(claims.is_empty() and panel._claim_btn.disabled, "repeat at same spot cannot discard")
	_tap(panel._skip_btn)
	_cancel()
	_check(panel._claim_btn.disabled and returns == previous, "cancel skips no chest")
	_tap(panel._skip_btn)
	_tap(panel._choices[2])
	_check("免费领取" in panel._claim_btn.text and "金属探测器" in panel._claim_btn.text, "can pick instead")
	next_source = "主人空投"
	_tap(panel._claim_btn)
	_tap(panel._claim_btn)
	_check(claims == [2] and panel.visible and "主人空投" in panel._subtitle.text, "one claim advances one box")
	_check(panel._selected == -1 and panel._claim_btn.disabled, "no stale selection")
	_tap(panel._choices[1])
	_tap(panel._skip_btn)
	_tap(panel._claim_btn)
	panel._claim_btn.pressed.emit()
	_check(claims == [2, -1] and not panel.visible and returns == previous, "one confirmed skip")
	panel.show_chest(20, offers, attrs)
	_check(panel._back_btn.visible and not panel._skip_btn.visible and "金骨宝箱" in panel._title.text,
			"reuse for boss")
	panel._skip_btn.pressed.emit()
	_check(panel._claim_btn.disabled and claims == [2, -1], "boss cannot skip")
	_tap(panel._back_btn)
	_check(returns == previous + 1, "boss still has report")
