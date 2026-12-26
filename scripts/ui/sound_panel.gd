extends ColorRect

const A = preload("res://scripts/ui/arcade.gd")
const Page := preload("res://scripts/ui/screen_page.gd")
const Pacing := preload("res://scripts/core/frame_pacing.gd")
const ROW_HEIGHT := 84
const MODES := ["自动", "完整", "精简"]
const EXPLANATIONS := [
	"持续掉帧时减少普通伤害数字，流畅后恢复。",
	"掉帧时也照常显示伤害数字。",
	"只减少密集的普通伤害数字，受伤、重击、暴击等照常显示。",
]

var _touch_mode := OS.has_feature("web") or OS.has_feature("mobile")
var _center: CenterContainer
var _options: Array[Button] = []
var _description: Label
var _summary: Label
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


func mute_shortcut() -> String:
	return "" if _touch_mode else "    [M]"


func open(frame_summary := "") -> void:
	if not _music:
		_build_ui()
	_previous = get_viewport().gui_get_focus_owner()
	_update_volumes()
	_update_mute(Soundtrack.enabled)
	_summary.text = frame_summary
	_summary.visible = not frame_summary.is_empty()
	_show_mode(Pacing.get_mode())
	show()
	_layout()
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
	_center = CenterContainer.new()
	add_child(_center)
	resized.connect(_layout)
	var panel := PanelContainer.new()
	var style := A.box(Color("251f3d"), A.LINE, 2, 10)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = 836
	_center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	panel.add_child(stack)

	var header := HBoxContainer.new()
	stack.add_child(header)
	var title := A.label(header, "游戏设置", Rect2(), 34, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mute = A.button(header, "", Rect2(), A.LINE, false, 22)
	_mute.custom_minimum_size = Vector2(196, ROW_HEIGHT)
	_mute.pressed.connect(Soundtrack.toggle)
	_music = _slider(stack, "背景音乐", A.GOLD)
	_effects = _slider(stack, "游戏音效", A.MINT)
	_music.value_changed.connect(func(value: float): Soundtrack.set_music_percent(roundi(value)))
	_effects.value_changed.connect(func(value: float): Soundtrack.set_effects_percent(roundi(value)))
	_effects.drag_ended.connect(func(_changed: bool): Soundtrack.play_sample())

	_build_feedback(stack)

	var footer := HBoxContainer.new()
	stack.add_child(footer)
	_hint = A.label(footer, "", Rect2(), 21, A.DIM)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_done = A.button(footer, "完成", Rect2(), A.GOLD, true, 22)
	_done.custom_minimum_size = Vector2(196, ROW_HEIGHT)
	_done.pressed.connect(close)

	_bind_focus()
	Soundtrack.volumes_changed.connect(_update_volumes)
	Soundtrack.enabled_changed.connect(_update_mute)


func _build_feedback(stack: VBoxContainer) -> void:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 10)
	stack.add_child(section)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	section.add_child(row)
	A.label(row, "伤害数字", Rect2(), 24)
	var group := ButtonGroup.new()
	for mode in MODES.size():
		var button := A.button(row, MODES[mode], Rect2(), A.LINE, false, 24)
		button.custom_minimum_size.y = ROW_HEIGHT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = group
		for state in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, A.box(A.MINT, A.MINT, 1))
			button.add_theme_color_override("font_" + state + "_color", A.INK)
		button.pressed.connect(_choose_mode.bind(mode))
		_options.append(button)
	_description = A.label(section, "", Rect2(), 22, A.DIM)
	_summary = A.label(section, "", Rect2(), 22, A.MINT)
	_summary.add_theme_stylebox_override("normal", A.box(A.INK, A.INK, 8))
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _bind_focus() -> void:
	var order: Array[Control] = [_mute, _music, _effects]
	order.append_array(_options)
	order.append(_done)
	for i in order.size():
		var entry := order[i]
		entry.focus_previous = entry.get_path_to(order[i - 1])
		entry.focus_next = entry.get_path_to(order[(i + 1) % order.size()])
		entry.focus_neighbor_top = entry.focus_previous
		entry.focus_neighbor_bottom = entry.focus_next
		entry.focus_neighbor_left = NodePath(".")
		entry.focus_neighbor_right = NodePath(".")
	for i in _options.size():
		var option := _options[i]
		option.focus_neighbor_top = option.get_path_to(_effects)
		option.focus_neighbor_bottom = option.get_path_to(_done)
		if i > 0:
			option.focus_neighbor_left = option.focus_previous
		if i + 1 < _options.size():
			option.focus_neighbor_right = option.focus_next


func _layout() -> void:
	if visible:
		_place_settings(Page.insets(get_viewport_rect().size))


func _place_settings(pad: Vector2) -> void:
	# 主菜单为避开胶囊会缩小整页。弹窗单独居中，保持和暂停页相同的触控尺寸。
	_center.scale = Vector2.ONE / get_global_transform().get_scale()
	_center.position = (Vector2(pad.x, 0) - global_position) * _center.scale
	_center.size = get_viewport_rect().size - Vector2(pad.x + pad.y, 0)


func _choose_mode(mode: int) -> void:
	Pacing.set_mode(mode)
	_show_mode(mode)


func _show_mode(mode: int) -> void:
	var selected := _options[mode]
	selected.button_pressed = true
	_description.text = EXPLANATIONS[mode]
	_effects.focus_neighbor_bottom = _effects.get_path_to(selected)
	_done.focus_neighbor_top = _done.get_path_to(selected)


func _slider(parent: Control, title: String, tint: Color) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	parent.add_child(row)
	var caption := A.label(row, title, Rect2(), 24)
	var slider := HSlider.new()
	slider.accessibility_name = title
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = ROW_HEIGHT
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
	_mute.text = ("静音" if enabled else "恢复声音") + mute_shortcut()
	A.style(_mute, A.LINE if enabled else A.MINT)
	_hint.text = "调节音效后松手试听" if enabled else "已静音，音量设置仍会保存"
