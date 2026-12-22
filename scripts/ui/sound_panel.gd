extends ColorRect

const A = preload("res://scripts/ui/arcade.gd")

var _previous: Control
var _music: HSlider
var _effects: HSlider
var _mute: Button
var _done: Button
var _hint: Label
var _readouts: Dictionary[HSlider, Label] = {}


func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("09071ade")


func open() -> void:
	if not _music:
		_build_ui()
	_previous = get_viewport().gui_get_focus_owner()
	_update_volumes()
	_update_mute(Soundtrack.enabled)
	show()
	_music.grab_focus()


func close() -> void:
	hide()
	Soundtrack.save_settings()
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():
		_previous.grab_focus()
	_previous = null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
	elif _effects.has_focus() and (event.is_action_released("ui_left") or event.is_action_released("ui_right")):
		Soundtrack.play_sample()


func _build_ui() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := A.box(Color("251f3d"), A.LINE, 2, 10)
	style.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = 680
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 18)
	panel.add_child(stack)

	var header := HBoxContainer.new()
	stack.add_child(header)
	var title := A.label(header, "音量设置", Rect2(), 31, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mute = A.button(header, "", Rect2())
	_mute.custom_minimum_size = Vector2(182, 52)
	_mute.pressed.connect(Soundtrack.toggle)
	_music = _slider(stack, "背景音乐", A.GOLD)
	_effects = _slider(stack, "游戏音效", A.MINT)
	_music.value_changed.connect(func(value: float): Soundtrack.set_music_percent(roundi(value)))
	_effects.value_changed.connect(func(value: float): Soundtrack.set_effects_percent(roundi(value)))
	_effects.drag_ended.connect(func(_changed: bool): Soundtrack.play_sample())

	var footer := HBoxContainer.new()
	stack.add_child(footer)
	_hint = A.label(footer, "", Rect2(), 18, A.DIM)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_done = A.button(footer, "完成", Rect2(), A.GOLD, true, 22)
	_done.custom_minimum_size = Vector2(182, 56)
	_done.pressed.connect(close)

	var order: Array[Control] = [_mute, _music, _effects, _done]
	for i in order.size():
		var entry := order[i]
		entry.focus_previous = entry.get_path_to(order[i - 1])
		entry.focus_next = entry.get_path_to(order[(i + 1) % order.size()])
		entry.focus_neighbor_top = entry.focus_previous
		entry.focus_neighbor_bottom = entry.focus_next
		entry.focus_neighbor_left = NodePath(".")
		entry.focus_neighbor_right = NodePath(".")
	Soundtrack.volumes_changed.connect(_update_volumes)
	Soundtrack.enabled_changed.connect(_update_mute)


func _slider(parent: Control, title: String, tint: Color) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	parent.add_child(row)
	var caption := A.label(row, title, Rect2(), 23)
	var slider := HSlider.new()
	slider.accessibility_name = title
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 68
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.scrollable = false
	slider.step = 1
	var base := A.box(A.LINE, A.LINE, 0)
	var fill := A.box(tint, tint, 0)
	for track in [base, fill]:
		track.set_corner_radius_all(7)
		track.set_content_margin_all(7)
	slider.add_theme_stylebox_override("slider", base)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.focus_entered.connect(func(): caption.add_theme_color_override("font_color", tint))
	slider.focus_exited.connect(func(): caption.add_theme_color_override("font_color", A.PAPER))
	slider.add_theme_icon_override("grabber", _knob(tint))
	slider.add_theme_icon_override("grabber_highlight", _knob(tint.lightened(0.5)))
	row.add_child(slider)
	var number := A.label(row, "", Rect2(), 23, tint, HORIZONTAL_ALIGNMENT_RIGHT)
	number.custom_minimum_size.x = 76
	_readouts[slider] = number
	return slider


func _knob(tint: Color) -> Texture2D:
	var knob := GradientTexture2D.new()
	knob.width = 32
	knob.height = 32
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(1, 0.5)
	knob.gradient = Gradient.new()
	knob.gradient.offsets = PackedFloat32Array([0.0, 0.64, 0.70, 0.89, 1.0])
	knob.gradient.colors = PackedColorArray([A.PAPER, A.PAPER, tint, tint, Color(tint, 0.0)])
	return knob


func _update_volumes() -> void:
	_music.set_value_no_signal(Soundtrack.music_percent)
	_effects.set_value_no_signal(Soundtrack.effects_percent)
	_readouts[_music].text = "%d%%" % Soundtrack.music_percent
	_readouts[_effects].text = "%d%%" % Soundtrack.effects_percent


func _update_mute(enabled: bool) -> void:
	_mute.text = "静音    [M]" if enabled else "恢复声音    [M]"
	A.style(_mute, A.LINE if enabled else A.MINT)
	_hint.text = "调节音效后松手试听" if enabled else "已静音，音量设置仍会保存"
