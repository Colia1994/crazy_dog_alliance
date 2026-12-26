extends "res://scripts/ui/screen_page.gd"

signal menu_requested

const Impact := preload("res://scripts/ui/level_impact.gd")
const A = preload("res://scripts/ui/arcade.gd")
signal upgrade_chosen(index: int)
signal reroll_requested

# Each upgrade changes one attribute. Use the same enum as AttributeSystem.
const ICONS := ["item_dog_bone", "item_bandage", "item_bloody_hand", "item_focus",
	"icon_fist", "icon_pistol", "icon_torch", "item_coffee", "icon_knife", "icon_wrench",
	"item_scope", "item_leather_vest", "item_little_frog", "item_running_shoes", "item_clover", "item_piggy_bank"]
const PERCENT := ["life_steal","damage","attack_speed","crit_chance","range","dodge","speed"]
const FAMILIES := BuildRules.NAMES
var _option_buttons: Array[Button] = []
var _level_label: Label
var _remaining: Label
var _loadout: Label
var _menu_button: Button
var _reroll_button: Button
var _reroll_hint: Label
var _instruction: Label
var _touch_mode := OS.has_feature("web") or OS.has_feature("mobile")
var _choosing := false
var _selected := 0
var _deal: Tween
var _picked_card: Rect2
var _repeat_until := 0


func _ready() -> void:
	visible = false
	var veil := ColorRect.new()
	veil.color = Color("100d21ed")
	add_child(veil)
	_fit_screen([veil])
	_menu_button = A.button(self, "菜单", Rect2(64, 18, 100, 54))
	_menu_button.pressed.connect(func():
		if not _choosing:
			menu_requested.emit())


func _build_ui() -> void:
	var extra := 2 if _touch_mode else 0
	A.icon(self, SpriteGenerator.get_sprite("drop_xp"), Rect2(61, 95, 46, 46))
	_level_label = A.label(self, "", Rect2(120, 84, 336, 62), 38, A.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_remaining = A.label(self, "", Rect2(464, 92, 752, 48), 21 + extra, A.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_loadout = A.label(self, "", Rect2(66, 149, 1150, 36), 20 + extra, A.DIM)
	for i in 4:
		var btn := A.button(self, "", Rect2(64 + 293*i, 211, 273, 310))
		_option_buttons.append(btn)
		btn.pressed.connect(_on_pick.bind(i))
		btn.focus_entered.connect(_remember.bind(i))
		btn.gui_input.connect(_follow_mouse.bind(btn))
		var key := A.label(btn, str(i+1), Rect2(18, 18, 32, 32), 17, A.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		key.add_theme_stylebox_override("normal", A.box(A.INK, A.LINE, 1))
		A.icon(btn, null, Rect2(89, 42, 95, 95))
		A.label(btn, "", Rect2(0, 139, 273, 44), 27 + extra, A.PAPER, HORIZONTAL_ALIGNMENT_CENTER, true)
		A.label(btn, "", Rect2(0, 183, 273, 38), 23 + extra, A.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		A.label(btn, "", Rect2(140, 18, 114, 32), 19 + extra, A.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		A.label(btn, "", Rect2(10, 231, 253, 32), 19 + extra, A.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		A.label(btn, "", Rect2(10, 264, 253, 34), 20, A.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_reroll_button = A.button(self, "", Rect2(956, 562, 260, 54), A.LINE, false, 19 + extra)
	_reroll_button.pressed.connect(_on_reroll)
	_reroll_button.gui_input.connect(_follow_mouse.bind(_reroll_button))
	_reroll_hint = A.label(self, "", Rect2(604, 562, 328, 54), 19 + extra, A.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_instruction = A.label(self, "点选一项强化", Rect2(66, 562, 444, 54), 19 + extra, A.DIM)
	for i in _option_buttons.size():
		var btn := _option_buttons[i]
		btn.focus_neighbor_left = btn.get_path_to(_option_buttons[i-1])
		btn.focus_neighbor_right = btn.get_path_to(_option_buttons[(i+1) % _option_buttons.size()])
		btn.focus_neighbor_bottom = btn.get_path_to(_reroll_button)
	_sync_controls()


func _sync_controls() -> void:
	# 模拟鼠标按下也会自动取得焦点。触控下直接禁用，避免抬手后留框。
	var mode := Control.FOCUS_NONE if _touch_mode else Control.FOCUS_ALL
	_menu_button.focus_mode = mode
	_reroll_button.focus_mode = mode
	for btn in _option_buttons:
		btn.focus_mode = mode
		btn.get_child(0).visible = not _touch_mode
		var tier: Label = btn.get_child(4)
		tier.position = Vector2(0, 10) if _touch_mode else Vector2(140, 18)
		tier.size.x = btn.size.x if _touch_mode else 114
		tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _touch_mode else HORIZONTAL_ALIGNMENT_RIGHT


func _remember(index: int) -> void:
	_selected = index
	_reroll_button.focus_neighbor_top = _reroll_button.get_path_to(_option_buttons[index])


func _follow_mouse(event: InputEvent, btn: Button) -> void:
	if event is InputEventMouseMotion and not _touch_mode and not _choosing and not btn.disabled and not btn.has_focus():
		btn.grab_focus()


func show_options(level: int, options: Array, attrs: AttributeSystem, weapons: WeaponManager = null,
		can_reroll: bool = false) -> void:
	if _option_buttons.is_empty():
		_build_ui()
	_choosing = false
	_level_label.text = "%d 级强化" % level
	var count := GameManager.current_level - level
	_remaining.text = "本波还能选 %d 次" % (count + 1) if count > 0 else ""
	_reroll_button.disabled = not can_reroll
	_reroll_button.text = "免费换一组" if can_reroll else "这一级已换过"
	_reroll_hint.text = "每级一次，保留品质" if can_reroll else ""
	var slots: Array = weapons.weapons if weapons else []
	var counts := BuildRules.count_slots(slots)
	var active := PackedStringArray()
	for i in counts.size():
		if counts[i] > 0:
			active.append("%s × %d" % [FAMILIES[i], counts[i]])
	_loadout.text = "选一项强化" if active.is_empty() else "装备     " + "      ".join(active)

	# 快速重抽时停止上一轮动画，避免旧卡和新卡争用颜色。
	if _deal:
		_deal.kill()
	_deal = create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_instruction.text = "点选一项强化"
	var sample := Impact.copy_stats(attrs)
	for i in _option_buttons.size():
		var btn := _option_buttons[i]
		_show_card(btn, options[i], attrs, sample, slots, counts)
		btn.modulate = Color(1, 1, 1, 0.85)
		_deal.tween_property(btn, "modulate", Color.WHITE, 0.07)
	sample.free()
	visible = true
	if not _touch_mode:
		_option_buttons[_selected].grab_focus()


func _show_card(btn: Button, u: UpgradeData, attrs: AttributeSystem, sample: AttributeSystem,
		slots: Array, counts: Array) -> void:
	var tint: Color = A.TIERS[u.tier]
	var key := u.id.rsplit("_t", true, 1)[0]
	var attr: int = GameEnums.Attribute[key.to_upper()]
	var before := attrs.get_attribute(attr)
	var cap := LevelUpManager.cap_for(attr)
	var change := float(u.get(key + "_change"))
	sample.add_modifier("preview", attr, change)
	var after := minf(sample.get_attribute(attr), cap)
	var suffix := "%" if key in PERCENT else ""
	A.style(btn, tint)
	var face := A.box(A.CARD.lerp(tint, 0.048 * u.tier), tint, 0 if u.tier == 0 else 2)
	face.border_width_top = 2 if u.tier == 0 else 6
	btn.add_theme_stylebox_override("normal", face)
	btn.add_theme_stylebox_override("hover", face)
	var pressed := face.duplicate() as StyleBoxFlat
	pressed.bg_color = face.bg_color.lerp(tint, 0.18)
	pressed.border_color = A.PAPER
	pressed.set_border_width_all(4)
	pressed.border_width_top = 6
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("hover_pressed", pressed)
	var focus := A.box(Color.TRANSPARENT, A.PAPER, 2)
	focus.set_expand_margin_all(5)
	btn.add_theme_stylebox_override("focus", focus)
	btn.get_child(1).texture = SpriteGenerator.get_sprite(ICONS[attr])
	var title := u.display_name
	if after - before < change:
		title = title.replace("+%d" % change, "+%d" % (after - before))
	btn.get_child(2).text = title
	btn.get_child(2).add_theme_color_override("font_color", tint)
	btn.get_child(2).add_theme_color_override("font_outline_color", tint)
	btn.get_child(3).text = "%d%s   →   %d%s" % [before, suffix, after, suffix]
	if after == cap:
		btn.get_child(3).text += "  上限"
	btn.get_child(4).text = "%s    T%d" % [A.RARITY[u.tier], u.tier + 1]
	btn.get_child(4).add_theme_color_override("font_color", tint)
	var tip: Label = btn.get_child(5)
	var family := LevelUpManager.SCALING_KEYS.find(key)
	var matches: bool = family >= 0 and counts[family] > 0
	var result: Label = btn.get_child(6)
	var lines: Array
	if family >= 0 and not matches:
		lines = ["还没装备%s武器" % FAMILIES[family], ""]
	else:
		lines = Impact.describe(key, family, slots, attrs, sample, before, after)
	sample.remove_modifier("preview", attr)
	if key == "range" and not slots.is_empty():
		_instruction.text = "近战和特殊武器的射程加成减半"
	tip.text = lines[0]
	tip.add_theme_color_override("font_color", tint if matches else A.DIM)
	# 无尽模式的四位伤害保留完整前后数值，只收紧这一行的字号。
	var px := 22 if _touch_mode else 20
	var font := result.get_theme_font("font")
	while px > 19 and font.get_string_size(lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 253:
		px -= 1
	result.add_theme_font_size_override("font_size", px)
	result.text = lines[1]
	result.visible = not result.text.is_empty()
	tip.position.y = 231 if result.visible else 248
	btn.accessibility_name = "%s，%s，%s，%s" % [A.RARITY[u.tier], title, btn.get_child(3).text, tip.text]
	if result.visible:
		btn.accessibility_name += "，" + result.text


func _input(event: InputEvent) -> void:
	if visible and not _choosing and not _option_buttons.is_empty():
		if not _touch_mode and (event is InputEventScreenTouch or
				(event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION)):
			_touch_mode = true
			_sync_controls()
		elif _touch_mode and event is InputEventKey and event.pressed and not event.echo:
			# 音量键和系统返回不切换到键盘布局。
			if event.keycode not in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_ENTER, KEY_KP_ENTER,
					KEY_SPACE, KEY_TAB, KEY_R, KEY_1, KEY_2, KEY_3, KEY_4]:
				return
			_touch_mode = false
			_sync_controls()
			_option_buttons[_selected].grab_focus()
	if not (event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)):
		return
	# 仅拦截原位连点。触摸可能紧跟着模拟鼠标，且没有双击标记。
	if not event.pressed or (not visible and GameManager.current_state != GameEnums.GameState.SHOP):
		return
	var twice: bool = event.double_tap if event is InputEventScreenTouch else event.double_click
	if (visible and _choosing) or (_picked_card.has_point(event.position) and
			((visible and twice) or Time.get_ticks_msec() < _repeat_until)):
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.pressed or event.echo or _choosing:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		menu_requested.emit()
	elif _option_buttons.is_empty():
		return
	elif event.keycode == KEY_R and not _reroll_button.disabled:
		get_viewport().set_input_as_handled()
		_reroll_button.pressed.emit()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
		get_viewport().set_input_as_handled()
		_option_buttons[event.keycode - KEY_1].pressed.emit()


func _on_reroll() -> void:
	if _choosing or not visible or _reroll_button.disabled:
		return
	_reroll_button.disabled = true
	reroll_requested.emit()


func _on_pick(index: int) -> void:
	if _choosing or not visible:
		return
	_choosing = true
	_reroll_button.disabled = true
	if not _touch_mode:
		_option_buttons[index].grab_focus()
	_deal.kill()
	_picked_card = _option_buttons[index].get_global_rect()
	_repeat_until = Time.get_ticks_msec() + 140
	for i in _option_buttons.size():
		_option_buttons[i].modulate = Color(1.18, 1.15, 1.08) if i == index else Color(1, 1, 1, 0.42)
	# 当帧确认，下一帧交接。保留 _choosing 以防同帧按键和触摸重复提交。
	await get_tree().process_frame
	visible = false
	upgrade_chosen.emit(index)
