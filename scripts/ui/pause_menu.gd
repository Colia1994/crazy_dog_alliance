extends CanvasLayer

signal resume_pressed()
signal new_run_requested(reselect: bool)

var _footer: HBoxContainer
var _confirm: HBoxContainer
var _question: Label
var _cancel: Button
var _reselect := false

const A = preload("res://scripts/ui/arcade.gd")
const Page := preload("res://scripts/ui/screen_page.gd")
const AttributePanel = preload("res://scripts/ui/attribute_panel.gd")
const LinkPanel = preload("res://scripts/ui/item_link_panel.gd")
const Guide = preload("res://scripts/ui/item_guide.gd")
const ITEM_HEIGHT := 108
const ITEM_GAP := 8

var _center_panel: PanelContainer
var _portrait: TextureRect
var _dog_id: String
var _idle := 0.0
var _dog_name: Label
var _wave: Label
var _signature_slot: Control
var _keepsake := preload("res://scripts/ui/keepsake_view.gd").new()
var _life: Label
var _wallet: Label
var _balance: MarginContainer
var _capsule := Vector2(INF, 0)
var _stats_label: Label
var _crew_status: Label
var _weapons_scroll: ScrollContainer
var _weapons_container: HBoxContainer
var _items_scroll: ScrollContainer
var _items_container: GridContainer
var _items_hint: Label
var _weapons_title: Label
var _items_title: Label
var _resume_button: Button
var _attribute_button: Button
var _sound_button: Button
var _frame_summary := ""
var _sound_panel := preload("res://scripts/ui/sound_panel.gd").new()
var _attribute_panel := AttributePanel.new()
var _link_panel := LinkPanel.new()
var _attributes: AttributeSystem
var _weapon_slots: Array
var _owned_items: Array
var _base_discount := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	visible = false
	_build_ui()
	add_child(_attribute_panel)
	add_child(_link_panel)
	add_child(_sound_panel)
	get_viewport().size_changed.connect(_measure_capsule)


func _process(delta: float) -> void:
	if not visible or _attribute_panel.visible or _link_panel.visible or _sound_panel.visible:
		return
	_idle += delta
	var pose := DogMotion.pose(_dog_id, _idle)
	_portrait.texture = SpriteGenerator.dog_frame(_dog_id, _idle)
	_portrait.position = pose.origin * _portrait.size
	_portrait.rotation = pose.get_rotation()
	_portrait.scale = pose.get_scale()


func _input(event: InputEvent) -> void:
	if not visible or _attribute_panel.visible or _link_panel.visible or _sound_panel.visible:
		return
	if not (_resume_button.has_focus() or _attribute_button.has_focus()):
		return
	# 翻页时回车仍可继续。按 Tab 则从眼前这行开始查看道具。
	if event.is_action_pressed("ui_focus_next") and not _owned_items.is_empty() and _resume_button.has_focus():
		var row := ceili(float(_items_scroll.scroll_vertical) / (ITEM_HEIGHT + ITEM_GAP))
		var card := _items_container.get_child(row * _items_container.columns)
		card.get_node("Inspect").grab_focus()
		get_viewport().set_input_as_handled()
	elif _items_scroll.get_v_scroll_bar().visible:
		var down := event.is_action_pressed("ui_down", true)
		if down or event.is_action_pressed("ui_up", true):
			_items_scroll.scroll_vertical += (1 if down else -1) * (ITEM_HEIGHT + ITEM_GAP)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _attribute_panel.visible or _link_panel.visible or _sound_panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _confirm.visible:
			_cancel_restart()
		else:
			resume_pressed.emit()


func show_pause(data: Dictionary) -> void:
	_populate(data)
	visible = true
	_measure_capsule()
	_resume_button.grab_focus()


func _measure_capsule() -> void:
	if not visible or not OS.has_feature("web"):
		return
	var bridge = JavaScriptBridge.get_interface("godotMiniGameBridgeV1")
	if bridge:
		var info = JSON.parse_string(bridge.getWindowInfo())
		var button = JSON.parse_string(bridge.getMenuButtonRect())
		if info is Dictionary and button is Dictionary:
			_fit_phone(info, button)
			return
	_fit_phone({}, {})


func _fit_phone(info: Dictionary, button: Dictionary) -> void:
	var view := get_viewport().get_visible_rect().size
	var height := float(info.get("windowHeight", 0))
	var top := float(button.get("top", -1))
	var bottom := top + float(button.get("height", 0))
	_capsule = Vector2(INF, 0)
	# 转屏时可能短暂读到空矩形或旧窗口坐标。仅处理屏幕顶部的有效胶囊。
	if top >= 0 and bottom > top and bottom < height * 0.25:
		_capsule = Vector2(view.x - Page.margins(view, info, button).y, view.y * (bottom + 5) / height)
	_clear_capsule()


func _clear_capsule() -> void:
	# 只给右上角的生命、材料让位。上下边距相抵，避免撑大面板或改变下方按钮的命中区。
	var bounds := _balance.get_global_rect()
	var top := bounds.position.y + floorf((bounds.size.y - _balance.get_combined_minimum_size().y) / 2)
	var shift := maxi(0, ceili(_capsule.y - top)) if bounds.end.x > _capsule.x else 0
	if _balance.get_theme_constant("margin_top") != shift:
		_balance.add_theme_constant_override("margin_top", shift)
		_balance.add_theme_constant_override("margin_bottom", -shift)


func _populate(data: Dictionary) -> void:
	_frame_summary = data.get("frame_summary", "")
	_attributes = data.get("attributes")
	_weapon_slots = data.get("weapon_slots", [])
	_base_discount = data.get("base_discount", 0)
	_owned_items = data.get("owned_items", [])
	_attribute_button.disabled = _attributes == null
	var dog := GameManager.current_character
	_dog_id = dog.id if dog else "well_rounded"
	_idle = 0.0
	_portrait.texture = SpriteGenerator.get_sprite("dog_" + _dog_id)
	_dog_name.text = dog.display_name if dog else "大黄"
	_keepsake.display(_dog_id, data.get("keepsake", {}))
	_wave.text = "第 %d 波    已暂停" % data.get("wave", 0)
	if data.get("wave", 0) > WaveData.CAMPAIGN_WAVES:
		_wave.text = "无尽 %d 波  ·  暂停" % data.wave
	_life.text = "生命  %d / %d" % [ceili(data.get("hp", 0)), data.get("max_hp", 0)]
	_wallet.text = str(data.get("materials", 0))
	_crew_status.text = data.get("crew_status", "")
	_crew_status.visible = not _crew_status.text.is_empty()
	_stats_label.text = "本局种子   %d" % GameManager.run_seed

	_clear_container(_weapons_container)
	var weapons: Array = data.get("weapons", [])
	var items: Array = data.get("items", [])
	_center_panel.custom_minimum_size.x = 742 if weapons.size() <= 4 and items.size() <= 2 else 1080
	_weapons_title.text = "武器    %d 把" % weapons.size()
	_weapons_title.visible = weapons.size() > 1
	_weapons_scroll.custom_minimum_size.y = 104 if _weapons_title.visible else 54
	if weapons.is_empty():
		A.label(_weapons_container, "还没装备武器", Rect2(), 16, A.DIM)
	else:
		for w in weapons:
			_weapons_container.add_child(_make_weapon_card(w, weapons.size() == 1))

	_clear_container(_items_container)
	_items_scroll.scroll_vertical = 0
	_items_title.text = "持有道具    %d 种" % items.size() if items else "持有道具"
	_items_hint.text = "单件效果"
	_items_hint.visible = not items.is_empty()
	if items.size() > _items_container.columns * 2:
		_items_hint.text += "       上下滑动查看更多"
	if items.is_empty():
		_items_scroll.custom_minimum_size.y = 34
		A.label(_items_container, "尚未购买道具", Rect2(), 16, A.DIM)
	else:
		_items_scroll.custom_minimum_size.y = ITEM_HEIGHT
		if items.size() > _items_container.columns:
			_items_scroll.custom_minimum_size.y += ITEM_HEIGHT + ITEM_GAP
		for it in items:
			_items_container.add_child(_make_item_card(it))


func _make_weapon_card(info: Dictionary, single: bool) -> Control:
	var tint := Guide.color(info.category)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 164
	var sb := A.box(A.INK, Color.TRANSPARENT, 0)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	var content := BoxContainer.new()
	content.vertical = not single
	content.add_theme_constant_override("separation", 18 if single else 2)
	panel.add_child(content)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	content.add_child(row)
	var icon := A.icon(row, SpriteGenerator.get_sprite("icon_" + info.id), Rect2())
	icon.custom_minimum_size = Vector2(34, 34)
	A.label(row, info.name, Rect2(), 17, A.TIERS[info.tier])
	A.label(row, "T%d" % (info.tier + 1), Rect2(), 14, A.TIERS[info.tier])
	A.label(content, info.category + "武器", Rect2(), 15 if single else 14, tint, HORIZONTAL_ALIGNMENT_CENTER)
	var description := A.label(content, info.description, Rect2(), 16 if single else 14, A.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if not single:
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return panel


func _make_item_card(info: Dictionary) -> Control:
	var tint := Guide.color(info.category)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.y = ITEM_HEIGHT
	panel.add_theme_stylebox_override("panel", A.box(A.INK, Color.TRANSPARENT, 0))

	var inset := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 8)
	panel.add_child(inset)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	inset.add_child(vbox)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	vbox.add_child(row)
	var icon := A.icon(row, SpriteGenerator.get_sprite("item_" + info.id), Rect2())
	icon.custom_minimum_size = Vector2(34, 34)
	var title := A.label(row, info.name, Rect2(), 17, A.TIERS[info.tier])
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	A.label(row, info.category, Rect2(), 15, tint)
	A.label(row, "T%d" % (info.tier + 1), Rect2(), 14, A.TIERS[info.tier])
	var cap := "/%d" % info.max_stack if info.max_stack > 0 else ""
	A.label(row, "×%d%s" % [info.count, cap], Rect2(), 15, A.PAPER)
	A.label(row, "搭配 ›", Rect2(), 15, A.GOLD)
	var effect := A.label(vbox, info.base_description, Rect2(), 15, A.PAPER)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not info.pair_hint.is_empty():
		var hint := A.label(vbox, info.pair_hint, Rect2(), 15, A.MINT if info.pair_active else A.GOLD)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# 整张卡片一起获得焦点，滚动时也能完整看到最下面的搭配条件。
	var links := A.button(panel, "", Rect2())
	links.name = "Inspect"
	links.accessibility_name = "%s的搭配" % info.name
	links.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	links.add_theme_stylebox_override("focus", A.box(Color.TRANSPARENT, A.GOLD))
	links.add_theme_stylebox_override("hover", A.box(Color(tint, 0.1), tint, 1))
	links.add_theme_stylebox_override("pressed", A.box(Color(tint, 0.2), tint))
	# 同一帧内多次按方向键时，等容器排好再对齐最后一张。
	links.focus_entered.connect(func():
		if links.has_focus():
			_items_scroll.ensure_control_visible(panel), CONNECT_DEFERRED)
	links.pressed.connect(func():
		var report := LinkPanel.Links.describe(info.data, _attributes, _weapon_slots, _owned_items, true, _base_discount)
		_link_panel.open(info.data, report, "", true))
	return panel


func _clear_container(c: Container) -> void:
	for child in c.get_children():
		c.remove_child(child)
		child.queue_free()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("09071ac7")
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	add_child(bg)

	var root := CenterContainer.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	add_child(root)

	_center_panel = PanelContainer.new()
	_center_panel.custom_minimum_size.x = 1080
	var panel_sb := A.box(Color("241e39"), A.LINE, 1, 8)
	panel_sb.set_content_margin_all(26)
	_center_panel.add_theme_stylebox_override("panel", panel_sb)
	root.add_child(_center_panel)

	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 12)
	_center_panel.add_child(main)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	main.add_child(header)
	var portrait_slot := Control.new()
	portrait_slot.custom_minimum_size = Vector2(80, 80)
	header.add_child(portrait_slot)
	_portrait = A.icon(portrait_slot, null, Rect2(0, 0, 80, 80))
	_portrait.pivot_offset = _portrait.size * 0.5
	var who := VBoxContainer.new()
	who.custom_minimum_size.x = 116
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(who)
	_dog_name = A.label(who, "", Rect2(), 28, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	_wave = A.label(who, "", Rect2(), 17, A.DIM)
	_signature_slot = Control.new()
	_signature_slot.custom_minimum_size = Vector2(312, 68)
	_signature_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_signature_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_signature_slot)
	A.place(_signature_slot,_keepsake,Rect2(20,6,280,56))
	_balance = MarginContainer.new()
	header.add_child(_balance)
	_center_panel.item_rect_changed.connect(_clear_capsule)
	_balance.item_rect_changed.connect(_clear_capsule)
	var amounts := HBoxContainer.new()
	amounts.add_theme_constant_override("separation", 12)
	_balance.add_child(amounts)
	_life = A.label(amounts, "", Rect2(), 20, A.PAPER)
	var coin := A.icon(amounts, SpriteGenerator.get_sprite("ui_material"), Rect2())
	coin.custom_minimum_size = Vector2(30, 30)
	_wallet = A.label(amounts, "", Rect2(), 22, A.GOLD)

	_weapons_title = A.label(main, "", Rect2(), 18, A.PAPER)
	_weapons_scroll = ScrollContainer.new()
	_weapons_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(_weapons_scroll)
	_weapons_container = HBoxContainer.new()
	_weapons_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapons_container.add_theme_constant_override("separation", ITEM_GAP)
	_weapons_scroll.add_child(_weapons_container)

	var inventory := HBoxContainer.new()
	main.add_child(inventory)
	_items_title = A.label(inventory, "", Rect2(), 18, A.PAPER)
	_items_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_hint = A.label(inventory, "", Rect2(), 15, A.DIM)
	_items_scroll = ScrollContainer.new()
	_items_scroll.follow_focus = true
	_items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(_items_scroll)

	_items_container = GridContainer.new()
	_items_container.columns = 3
	_items_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_container.add_theme_constant_override("h_separation", ITEM_GAP)
	_items_container.add_theme_constant_override("v_separation", ITEM_GAP)
	_items_scroll.add_child(_items_container)

	_footer = HBoxContainer.new()
	var footer := _footer
	footer.add_theme_constant_override("separation", 12)
	main.add_child(footer)
	var run_info := VBoxContainer.new()
	run_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	run_info.alignment = BoxContainer.ALIGNMENT_CENTER
	run_info.add_theme_constant_override("separation", 0)
	footer.add_child(run_info)
	_crew_status = A.label(run_info, "", Rect2(), 16, A.MINT)
	_stats_label = A.label(run_info, "", Rect2(), 15, A.DIM)
	_sound_button = A.button(footer, "设置", Rect2(), A.MINT, false, 20)
	_sound_button.custom_minimum_size = Vector2(92, 56)
	_sound_button.pressed.connect(func(): _sound_panel.open(_frame_summary))
	for title in ["重新开局", "重选队员"]:
		var action := A.button(footer, title, Rect2())
		action.custom_minimum_size = Vector2(100, 50)
		action.pressed.connect(_ask_restart.bind(title == "重选队员"))
	_attribute_button = A.button(footer, "属性详情", Rect2())
	_attribute_button.custom_minimum_size = Vector2(104, 50)
	_attribute_button.pressed.connect(func(): _attribute_panel.open(_attributes, _weapon_slots))
	_resume_button = A.button(footer, "继续游戏", Rect2(), A.GOLD, true, 20)
	_resume_button.custom_minimum_size = Vector2(132, 50)
	_resume_button.pressed.connect(func(): resume_pressed.emit())

	_confirm = HBoxContainer.new()
	_confirm.add_theme_constant_override("separation", 16)
	main.add_child(_confirm)
	_confirm.hide()
	_question = A.label(_confirm, "", Rect2(), 18, A.PAPER)
	_question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel = A.button(_confirm, "取消", Rect2())
	_cancel.custom_minimum_size = Vector2(114, 50)
	_cancel.pressed.connect(_cancel_restart)
	var leave := A.button(_confirm, "放弃本局", Rect2(), A.CORAL, true)
	leave.custom_minimum_size = Vector2(140, 50)
	leave.pressed.connect(func():
		if _confirm.visible:
			_confirm.hide()
			new_run_requested.emit(_reselect))


func _ask_restart(reselect: bool) -> void:
	_reselect = reselect
	_question.text = "放弃当前进度，回到队员选择？" if reselect else "放弃当前进度，用原队员和起始武器从第 1 波开始？"
	if GameManager.last_run_victory:
		_question.text = "保留通关纪录，结束无尽并重新选角？" if reselect else "保留通关纪录，结束无尽并从第 1 波重开？"
	_footer.hide()
	_confirm.show()
	_cancel.grab_focus()


func _cancel_restart() -> void:
	_confirm.hide()
	_footer.show()
	_resume_button.grab_focus()
