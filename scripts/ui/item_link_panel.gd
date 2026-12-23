extends ColorRect

# 货架预览买入一份，背包与暂停页对照当前持有的最后一份。
const A = preload("res://scripts/ui/arcade.gd")
const Links = preload("res://scripts/core/item_links.gd")

var _icon: TextureRect
var _title: Label
var _mode: Label
var _base: Label
var _weapon: Label
var _item: Label
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _footnote: Label
var _back: Button
var _previous: Control


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("09071bd9")


func _build_ui() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	center.add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size.x = 740
	var style := A.box(Color("251f3d"), A.LINE, 2, 10)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	panel.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	header.add_theme_constant_override("separation", 14)
	_icon = A.icon(header, null, Rect2())
	_icon.custom_minimum_size = Vector2(58, 58)
	_title = A.label(header, "", Rect2(), 27, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode = A.label(header, "", Rect2(), 17, A.GOLD)
	_base = A.label(stack, "", Rect2(), 17, A.PAPER)
	_base.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sections := HBoxContainer.new()
	sections.add_theme_constant_override("separation", 12)
	stack.add_child(sections)
	_weapon = _section(sections, "当前武器", A.MINT)
	_item = _section(sections, "持有道具", A.GOLD)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y = 252
	stack.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 5)
	_scroll.add_child(_rows)
	_footnote = A.label(stack, "按单发命中估算，不含多弹、弹跳、穿透、溅射和多目标。", Rect2(), 15, A.DIM)
	_back = A.button(stack, "返回    Esc", Rect2(), A.LINE)
	_back.custom_minimum_size.y = 44
	_back.pressed.connect(close)
	for prop in ["focus_next", "focus_previous", "focus_neighbor_left", "focus_neighbor_right",
			"focus_neighbor_top", "focus_neighbor_bottom"]:
		_back.set(prop, NodePath("."))


func _section(parent: Control, caption: String, tint: Color) -> Label:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := A.box(A.INK, tint.darkened(0.5), 0)
	style.set_content_margin_all(12)
	box.add_theme_stylebox_override("panel", style)
	parent.add_child(box)
	var lines := VBoxContainer.new()
	box.add_child(lines)
	A.label(lines, caption, Rect2(), 15, A.DIM)
	return A.label(lines, "", Rect2(), 18, tint)


func open(item: ItemData, links: Dictionary, condition: String, owned: bool) -> void:
	if not _back:
		_build_ui()
	_previous = get_viewport().gui_get_focus_owner()
	_icon.texture = SpriteGenerator.get_sprite("item_" + item.id)
	_title.text = item.display_name
	for key in ["font_color","font_outline_color"]:
		_title.add_theme_color_override(key, A.TIERS[item.tier])
	_mode.text = "少一件  →  当前" if owned else "现在  →  买下后"
	if not owned and links.item == "已达持有上限":
		_mode.text = "已达持有上限"
	_base.text = item.description
	if condition and item.pair_bonus.is_empty():
		_base.text += "     " + condition
	_weapon.text = links.weapon
	_weapon.add_theme_color_override("font_color", A.MINT if links.benefit else A.PAPER)
	_item.text = links.item
	_item.add_theme_color_override("font_color", A.GOLD if links.stack else A.DIM)
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_footnote.visible = not links.weapons.is_empty()
	if _footnote.visible:
		var headings := _row()
		_cell(headings, "已装备武器", A.DIM)
		_cell(headings, "理论秒伤", A.DIM)
		_cell(headings, "攻击距离", A.DIM)
		for entry in links.weapons:
			var line := _row()
			_cell(line, "%s   T%d" % [entry.name, entry.tier], A.PAPER)
			_compare(line, entry.dps)
			_compare(line, entry.reach)
		if links.details.any(func(detail): return detail != links.item):
			_rows.add_child(HSeparator.new())
	for detail in links.details:
		if detail == links.item:
			continue
		var label := A.label(_rows, detail, Rect2(), 17, A.PAPER)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.y = 29
	if links.details.is_empty() and links.weapons.is_empty():
		A.label(_rows, "当前搭配没有额外联动。", Rect2(), 17, A.DIM)
	_scroll.scroll_vertical = 0
	show()
	_back.grab_focus()


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	_rows.add_child(row)
	row.custom_minimum_size.y = 30
	return row


func _cell(row: HBoxContainer, text: String, tint: Color) -> void:
	var cell := A.label(row, text, Rect2(), 17, tint)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _compare(row: HBoxContainer, values: Vector2) -> void:
	if is_equal_approx(values.x, values.y):
		_cell(row, "不变", A.DIM)
	else:
		_cell(row, "%.1f  →  %.1f" % [values.x, values.y], A.MINT if values.y > values.x else A.CORAL)


func close() -> void:
	hide()
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():
		_previous.grab_focus()
	_previous = null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		get_viewport().set_input_as_handled()
		close()
		return
	if not event is InputEventKey or not event.pressed:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close()
	elif event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		_scroll.scroll_vertical += 48 if event.is_action_pressed("ui_down", true) else -48
	else:
		return
	get_viewport().set_input_as_handled()
