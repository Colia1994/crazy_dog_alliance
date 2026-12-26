# godot --headless --fixed-fps 60 --script res://tests/level_touch.gd
extends SceneTree

var failures := 0
var picked: Array[int] = []
var swaps := 0
var ui
var cards: Array


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


# 走 Godot 的触摸分发，由引擎合成鼠标事件，不能直接发 pressed 信号。
func _touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * point
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _motion(point: Vector2, emulated := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	if emulated:
		event.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(event, true)


func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)


func _clear(reason: String) -> void:
	_check(ui.visible and not ui._choosing and not ui._reroll_button.has_focus(), reason)
	for card in cards:
		_check(not card.has_focus() and not card.is_pressed() and not card.get_child(0).visible, reason)
		_check(not card.get_child(4).get_rect().intersects(card.get_child(1).get_rect()), "rarity clear of icon")
		_check(card.get_theme_stylebox("hover") == card.get_theme_stylebox("normal"), "no lingering highlight")
		for child in card.get_children():
			if child.visible:
				_check(card.get_global_rect().encloses(child.get_global_rect()), "mobile content fits")


func _press(i: int) -> void:
	var button: Button = cards[i]
	var point := button.get_global_rect().get_center()
	_touch(point, true)
	var active := button.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
	var face := button.get_theme_stylebox("normal") as StyleBoxFlat
	var pressed := button.get_theme_stylebox("pressed") as StyleBoxFlat
	_check(active and not button.has_focus() and not ui._choosing, "acknowledge press immediately")
	_check(pressed.bg_color != face.bg_color and pressed.border_width_left > face.border_width_left, "pressed contrast")
	_touch(point, false)
	_check(ui._choosing and button.modulate.r > 1, "confirm exactly on release")


func _run() -> void:
	root.size = Vector2i(667, 375)
	var gm := root.get_node("GameManager")
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	ui = game.level_up_ui
	ui._touch_mode = true
	ui.upgrade_chosen.connect(func(i): picked.append(i))
	ui.reroll_requested.connect(func(): swaps += 1)
	game.level_up_manager.add_xp(33)
	game.wave_manager._complete_wave()
	game._sweep.finish()
	cards = ui._option_buttons
	_clear("phone first frame")
	var swap: Vector2 = ui._reroll_button.get_global_rect().get_center()
	_touch(swap, true)
	_check(swaps == 0 and ui._reroll_button.is_pressed(), "reroll down")
	_touch(swap, false)
	_check(swaps == 1 and ui._reroll_button.disabled, "reroll once on release")
	_clear("rerolled")
	var pos: Vector2 = cards[2].get_global_rect().get_center()
	_motion(pos, true)
	_motion(pos)
	_clear("synthetic mouse after touch")
	_key(KEY_Q)
	_clear("unrelated key keeps touch mode")
	_touch(pos, true)
	var drag := InputEventScreenDrag.new()
	drag.position = Vector2.ZERO
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	_touch(Vector2.ZERO, false)
	_clear("drag off to cancel")
	_press(2)
	await process_frame
	await process_frame
	_check(picked == [2], "one tap, one level")
	_clear("second level")
	_touch(pos, true)
	_touch(pos, false)
	_check(picked == [2] and not ui._choosing, "same point repeat blocked")
	_press(0)
	await process_frame
	await process_frame
	_check(picked == [2, 0], "another card accepts the next tap immediately")
	_clear("third level")
	root.size = Vector2i(844, 390)
	await process_frame
	_key(KEY_LEFT)
	_check(cards[3].has_focus() and cards[3].get_child(0).visible, "keyboard navigation restores shortcut labels")
	_key(KEY_DOWN)
	_check(ui._reroll_button.has_focus(), "keyboard reaches reroll")
	_key(KEY_R)
	_check(swaps == 2 and cards[3].has_focus(), "keyboard reroll retains column")
	_motion(cards[1].get_global_rect().get_center(), true)
	_clear("emulated mouse returns to touch controls")
	_key(KEY_2)
	await process_frame
	await process_frame
	_check(picked == [2, 0, 1] and game.shop_ui.visible, "keyboard number picks once")
	print("Level touch failures: ", failures)
	quit(int(failures > 0))
