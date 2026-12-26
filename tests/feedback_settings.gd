# godot --headless --fixed-fps 60 --script res://tests/feedback_settings.gd
extends "res://tests/sound_controls.gd"

const Page := preload("res://scripts/ui/screen_page.gd")
const Pacing := preload("res://scripts/core/frame_pacing.gd")
const SUMMARY := "第 19 波平均 59 帧/秒    超过 50 毫秒 3 帧"


func _safe_pad() -> Vector2:
	var dim := root.size
	return Page.margins(root.get_visible_rect().size, {"windowWidth":dim.x, "windowHeight":dim.y,
		"safeArea":{"left":47, "right":dim.x-47}}, {"left":dim.x-100, "top":8, "height":32})


func _selected(panel, mode: int) -> void:
	_check(Pacing.get_mode() == mode, "selection applies immediately")
	_check(panel._description.text == panel.EXPLANATIONS[mode], "current explanation")
	for i in panel._options.size():
		var button: Button = panel._options[i]
		_check(button.button_pressed == (i == mode), "exactly one selected")
		_check(button.get_theme_stylebox("pressed").bg_color != button.get_theme_stylebox("normal").bg_color,
				"mode selection remains distinct without focus")


func _layout(panel, pad: Vector2) -> void:
	panel._place_settings(pad)
	for tick in 4:
		await process_frame
	var safe := root.get_visible_rect().grow_side(SIDE_LEFT, -pad.x).grow_side(SIDE_RIGHT, -pad.y).grow(1)
	_check(panel.get_global_rect().grow(1).encloses(root.get_visible_rect()), "full-screen input shield")
	var controls: Array[Node] = panel.find_children("*", "Control", true, false)
	var touch: Array[Rect2] = []
	for node: Control in controls:
		if not node.is_visible_in_tree():
			continue
		var area := node.get_global_rect()
		_check(safe.encloses(area), "outside safe region " + str(node.get_path()))
		if node is Label:
			_check(node.get_line_count() == 1 and node.get_visible_line_count() == 1, "one line " + node.text)
		if node is Button or node is Label:
			var width := node.get_theme_font("font").get_string_size(node.text, HORIZONTAL_ALIGNMENT_LEFT,
					-1, node.get_theme_font_size("font_size")).x
			_check(width <= node.size.x, "no clipping " + node.text)
		if node is Button or node is HSlider:
			var pixels := root.get_final_transform() * area
			_check(pixels.size.y >= 43 and pixels.size.x >= 75, "small touch control " + str(pixels))
			for other in touch:
				_check(not pixels.intersects(other), "touch regions overlap")
			touch.append(pixels)
	_check(touch.size() == 7, "seven visible controls")
	print(root.size, " options ", touch[3], "  summary ", panel._summary.visible)


func _drag_off(button: Button, other: Button) -> void:
	var start := button.get_global_rect().get_center()
	var end := other.get_global_rect().get_center()
	_pointer(start, true)
	var drag := InputEventMouseMotion.new()
	drag.device = InputEvent.DEVICE_ID_EMULATION
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = end
	drag.relative = end - start
	root.push_input(drag, true)
	_pointer(end, false)


func _run() -> void:
	var gm := root.get_node("GameManager")
	var sound := root.get_node("Soundtrack")
	root.size = Vector2i(667, 375)
	gm.go_to_main_menu()
	await scene_changed
	var menu = current_scene
	var panel = menu._sound_panel
	_check(menu._sound_button.text == "游戏设置", "main settings entry")
	_check("[M]" in menu._music_btn.text, "desktop audio shortcut")
	panel._touch_mode = true
	menu._show_music(sound.enabled)
	menu._place_page(_safe_pad())
	await process_frame
	_click(menu._sound_button)
	await _layout(panel, _safe_pad())
	_check(panel.visible and not panel._summary.visible, "no wave stats on main menu")
	_check(panel._options[Pacing.Mode.AUTO].text == "自动" and panel._options[Pacing.Mode.FULL].text == "完整"
			and panel._options[Pacing.Mode.LIGHT].text == "精简", "labels match combat behavior")
	_check("[M]" not in menu._music_btn.text and "[M]" not in panel._mute.text, "hide touch shortcuts")
	_selected(panel, Pacing.Mode.AUTO)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_check(panel._options[0].has_focus(), "down enters selected mode")
	_key(KEY_RIGHT)
	_check(panel._options[1].has_focus(), "horizontal mode navigation")
	_selected(panel, Pacing.Mode.AUTO)
	_key(KEY_ENTER)
	_selected(panel, Pacing.Mode.FULL)
	_key(KEY_DOWN)
	_check(panel._done.has_focus(), "down leaves mode row")
	_key(KEY_UP)
	_check(panel._options[1].has_focus(), "up returns to current mode")
	_drag_off(panel._options[2], panel._options[0])
	_selected(panel, Pacing.Mode.FULL)
	_click(panel._options[2])
	_selected(panel, Pacing.Mode.LIGHT)
	_click(panel._options[2])
	_selected(panel, Pacing.Mode.LIGHT)
	_click(panel._done)
	_check(menu._sound_button.has_focus(), "menu focus restored")
	gm.start_new_game(null, 0, 218, "shotgun")
	gm.go_to_game()
	await scene_changed
	var pause = current_scene.pause_menu
	_key(KEY_ESCAPE)
	for tick in 4:
		await process_frame
	_check(paused and pause._sound_button.text == "设置", "pause settings entry")
	panel = pause._sound_panel
	panel._touch_mode = true
	_click(pause._sound_button)
	_check(panel._summary.visible and panel._summary.text == current_scene._build_pause_data().frame_summary,
			"game pause forwards the wave data")
	_key(KEY_ESCAPE)
	for dim in [Vector2i(667, 375), Vector2i(844, 390)]:
		root.size = dim
		pause.show_pause({"wave":19, "frame_summary":SUMMARY})
		for tick in 4:
			await process_frame
		_click(pause._sound_button)
		await _layout(panel, _safe_pad())
		_selected(panel, Pacing.Mode.LIGHT)
		_check(panel._summary.visible and panel._summary.text == SUMMARY, "pause displays summary")
		_key(KEY_ESCAPE)
		_check(paused and not panel.visible and pause._sound_button.has_focus(), "settings pop only")
	for summary in ["第 3 波数据采集中", ""]:
		pause.show_pause({"wave":3, "frame_summary":summary})
		pause._sound_button.pressed.emit()
		_check(panel._summary.text == summary and panel._summary.visible == (summary != ""), "no stale summary")
		panel.close()
	print("Feedback settings failures: ", failures)
	quit(int(failures > 0))
