extends Control

const A = preload("res://scripts/ui/arcade.gd")
const Demo = preload("res://scripts/ui/weapon_demo.gd")
const Art = preload("res://scripts/utils/dog_portraits.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")
const GROUPS := ["全部", "近战", "远程", "特殊"]
const SCALING := ["近战伤害", "远程伤害", "元素伤害", "工程学"]
const NEW_GEAR := ["rivet_gun", "impact_drill"]

signal back_pressed()
signal launch_pressed()
signal loadout_changed(weapon: WeaponData)

var _attrs := AttributeSystem.new()
var _character: CharacterData
var _selected: WeaponData
var _shown: WeaponData
var _available: Array[WeaponData] = []
var _tiles := {}
# 角色切换只更新可用列表和数值，每种武器在本页最多创建一个按钮。
var _pool := {}
var _pointer_down := false
var _gear_style: StyleBoxFlat
var _chosen_style: StyleBoxFlat
var _focus_style: StyleBoxFlat
var _tabs: Array[Button] = []
var _grid: GridContainer
var _demo
var _stats: Array[Label] = []
var _icon: TextureRect
var _title: Label
var _scaling: Label
var _effect: Label
var _heading: Label
var _dog: TextureRect
var _state: Label
var _hint: Label
var _team: Label
var _tint := A.GOLD
var _card: Panel
var _launch: Button
var _shuffle: Button
var _back: Button
var _roll := RandomNumberGenerator.new()


# The all-weapons view uses compact icons. Filtered views have space for comparisons.
class GearTile extends Button:
	var art: TextureRect
	var title: Label
	var summary: Label
	var effect: Label
	var marker: Label
	var layout := Vector3i.ZERO

	func configure(w: WeaponData) -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		art = A.icon(self, SpriteGenerator.get_sprite("icon_" + w.id), Rect2())
		title = A.label(self, w.display_name, Rect2(), 19, A.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		summary = A.label(self, "", Rect2(), 17, A.MINT)
		effect = A.label(self, w.description, Rect2(12, 120, 354, 38), 18, A.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		marker = A.label(self, "", Rect2(8, 2, 39, 27), 17, A.DIM)

	func fit(columns: int, width: int, tall: bool, compact: bool) -> void:
		var next := Vector3i(columns, width, int(tall) - int(compact))
		if layout == next:
			return
		layout = next
		marker.size.x = 34 if compact else 39
		marker.position = Vector2(4, 2) if compact else Vector2(7, 2)
		marker.add_theme_font_size_override("font_size", 16 if compact else 17)
		var wide := columns <= 3
		var large := columns == 2
		custom_minimum_size = Vector2(width, 84 if compact else (180 if tall else 116))
		summary.visible = wide or tall
		summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
		summary.add_theme_font_size_override("font_size", 18 if wide else 17)
		effect.visible = tall and wide
		effect.size.x = width - 24
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 22 if wide else 19)
		# 复用卡片时先让旧字号的最小宽度失效，避免从大卡切回八列时挤出边框。
		title.update_minimum_size()
		summary.update_minimum_size()
		if wide:
			var left := 148 if large else 88
			art.position = Vector2(50, 19) if large else Vector2(6, 30)
			art.size = Vector2.ONE * (98 if large else 74)
			title.position = Vector2(left, 34 if tall else 21)
			title.size = Vector2(146, 40)
			summary.position = Vector2(left, 75 if tall else 60)
			summary.size = Vector2(width - left - 4, 32)
		else:
			var side := 46 if compact else (68 if tall else 50)
			art.position = Vector2(floori((width - side) * 0.5), 5 if compact else 30)
			art.size = Vector2.ONE * side
			_align_badge()
			title.position = Vector2(0, 51 if compact else (98 if tall else 80))
			title.size = Vector2(width, 30)
			summary.position = Vector2(0, 130)
			summary.size = Vector2(width, 32)


	func _align_badge() -> void:
		if layout.z < 0:
			# 八列时给左上角两个字留独立的横向空间。
			art.position.x = floori((layout.y - art.size.x) * 0.5) if marker.text.is_empty() else layout.y - art.size.x - 3


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_attrs)
	_build_ui()


func _build_ui() -> void:
	_dog = A.icon(self, null, Rect2(47, 12, 70, 70))
	_heading = A.label(self, "", Rect2(128, 14, 340, 62), 37, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	_team = A.label(self, "", Rect2(480, 26, 536, 42), 20, A.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_back = A.button(self, "换队员", Rect2(1056, 25, 168, 45))
	_back.pressed.connect(back_pressed.emit)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	A.place(self, row, Rect2(52, 133, 768, 48))
	for i in GROUPS.size():
		var tab := A.button(row, "", Rect2(), A.LINE, false, 20)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_filter.bind(i))
		_tabs.append(tab)
	_grid = GridContainer.new()
	_grid.columns = 8
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 12)
	A.place(self, _grid, Rect2(52, 198, 768, 372))
	_shuffle = A.button(self, "随机一把", Rect2(52, 623, 178, 58))
	_shuffle.pressed.connect(_random_weapon)
	_hint = A.label(self, "", Rect2(254, 628, 565, 48), 19, A.DIM)
	_card = A.panel(self, Rect2(844, 133, 380, 442), A.CARD, A.GOLD)
	_icon = A.icon(_card, null, Rect2(15, 10, 76, 76))
	_title = A.label(_card, "", Rect2(102, 9, 163, 42), 28, A.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_state = A.label(_card, "", Rect2(271, 9, 84, 42), 19, A.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_scaling = A.label(_card, "", Rect2(103, 52, 264, 34), 18, A.DIM)
	_demo = Demo.new()
	A.place(_card, _demo, Rect2(16, 94, 348, 140))
	_effect = A.label(_card, "", Rect2(8, 240, 364, 46), 21, A.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 4:
		var col := i % 2
		var y := 305 + floori(i / 2.0) * 58
		A.label(_card, ["伤害", "间隔", "距离", "暴击"][i], Rect2(23 + 174*col, y, 42, 42), 19, A.DIM)
		_stats.append(A.label(_card, "", Rect2(68 + 174*col, y, 105, 42), 21, A.MINT, HORIZONTAL_ALIGNMENT_RIGHT))
	_launch = A.button(self, "", Rect2(844, 623, 380, 62), A.GOLD, true, 23)
	_launch.pressed.connect(launch_pressed.emit)
	for button in _tabs + [_launch, _shuffle, _back]:
		button.focus_entered.connect(_show_hint)


func open_for(character: CharacterData, weapons: Array[WeaponData], selected: WeaponData, run_seed: int) -> void:
	if run_seed > 0:
		_roll.seed = hash(["armory", character.id, run_seed])
	else:
		_roll.randomize()
	_team.text = "最多带 %d 把" % character.max_weapons
	if run_seed > 0:
		_team.text += "      种子 %d" % run_seed
	if _character != character:
		_prepare_gear(character, weapons)
	elif _selected != selected:
		_mark(_selected, false)
	_selected = selected if selected in _available else _available[0]
	_mark(_selected, true)
	_launch.text = "带%s出战" % _selected.display_name
	show()
	_filter(0)
	_tiles[_selected.id].grab_focus()
	UIEffects.fade_in(self, 0.08)


func _prepare_gear(character: CharacterData, weapons: Array[WeaponData]) -> void:
	_character = character
	_tint = Art.accent(character.id)
	_gear_style = A.box(A.CARD, _tint, 0)
	_chosen_style = A.box(A.CARD.lerp(_tint, 0.19), _tint, 2)
	_focus_style = A.box(Color.TRANSPARENT, _tint)
	_dog.texture = SpriteGenerator.get_sprite("dog_" + character.id)
	_heading.text = "给%s选武器" % character.display_name
	_title.add_theme_color_override("font_color",_tint)
	_card.add_theme_stylebox_override("panel", A.box(A.CARD.lerp(_tint,0.055), Color(_tint,0.42), 1))
	A.style(_launch,_tint,true)
	_attrs.reset()
	_attrs.apply_character_bonuses(character)
	if character.id == "gladiator":
		_attrs.add_modifier("first_weapon", GameEnums.Attribute.ATTACK_SPEED, CharacterSystem.UNIQUE_WEAPON_SPEED)
	_available.clear()
	for tile in _tiles.values():
		tile.hide()
	_tiles.clear()
	# 将角色的默认装备和本次新增的武器提到第一排。
	for id in [character.default_weapon_id()] + NEW_GEAR:
		for w in weapons:
			if w.id == id:
				_add_tile(w)
	for w in weapons:
		_add_tile(w)
	_shown = null
	for i in _tabs.size():
		var count := 0
		for w in _available:
			if i == 0 or w.weapon_type == i - 1:
				count += 1
		_tabs[i].text = "%s   %d" % [GROUPS[i], count] if count else "%s   禁用" % GROUPS[i]
		_tabs[i].disabled = count == 0


func _add_tile(w: WeaponData) -> void:
	if w.legendary or not _character.allows_weapon(w) or _tiles.has(w.id):
		return
	var tile := tile_for(w)
	_tiles[w.id] = tile
	_grid.move_child(tile, _available.size())
	tile.summary.text = "%s/%.2f秒" % [_damage_label(w).replace(" × ", "×"), DamageCalculator.cooldown(w, 0, _attrs)]
	tile.begin_bulk_theme_override()
	tile.add_theme_stylebox_override("focus", _focus_style)
	_mark(w, false)
	tile.end_bulk_theme_override()
	_available.append(w)


func _mark(w: WeaponData, chosen: bool) -> void:
	var tile: GearTile = _tiles[w.id]
	var unique := not w.owner_id.is_empty()
	var badge := "专属" if unique else ("默认" if w.id == _character.default_weapon_id() else "")
	tile.marker.text = "已选" if chosen else badge
	tile._align_badge()
	tile.marker.add_theme_color_override("font_color", _tint if chosen or unique else A.DIM)
	tile.add_theme_stylebox_override("normal", _chosen_style if chosen else _gear_style)


func tile_for(w: WeaponData) -> GearTile:
	if _pool.has(w):
		return _pool[w]
	var tile := GearTile.new()
	tile.hide()
	A.style(tile, A.LINE)
	tile.configure(w)
	tile.button_down.connect(Soundtrack.tap)
	tile.pressed.connect(_select.bind(w))
	tile.focus_entered.connect(_focus_weapon.bind(w))
	tile.gui_input.connect(_preview_input.bind(w))
	tile.mouse_exited.connect(_end_preview.bind(w))
	_grid.add_child(tile)
	_pool[w] = tile
	return tile


func _filter(index: int) -> void:
	if _tabs[index].disabled:
		return
	for i in _tabs.size():
		A.style(_tabs[i], _tint if i == index else A.LINE, i == index)
	var count := 0
	for w in _available:
		var matches := index == 0 or w.weapon_type == index - 1
		_tiles[w.id].visible = matches
		if matches:
			count += 1
	_grid.columns = 2 if count <= 4 else (3 if count <= 9 else (5 if count <= 10 else (6 if count <= 15 else 8)))
	var gaps := _grid.get_theme_constant("h_separation") * (_grid.columns - 1)
	var width := floori((_grid.size.x - gaps) / _grid.columns)
	for tile in _tiles.values():
		if tile.visible:
			tile.fit(_grid.columns, width, count <= _grid.columns * 2, count > 24)
	# 切分类不换武器，只有选中另一把才会覆盖搭配。
	_shuffle.disabled = count == 1 and _tiles[_selected.id].visible
	_show_weapon(_selected)


func _random_weapon() -> void:
	var choices := _available.filter(func(w): return _tiles[w.id].visible and w != _selected)
	if choices.is_empty():
		return
	var next: WeaponData = choices[_roll.randi_range(0, choices.size() - 1)]
	_tiles[next.id].grab_focus()


func _damage_label(w: WeaponData) -> String:
	var damage := DamageCalculator.calculate_damage(w, 0, _attrs)
	return "%.1f × 3" % damage if w.id == "shotgun" else "%.1f" % damage


func _focus_weapon(w: WeaponData) -> void:
	if not _pointer_down:
		_select(w)


func _select(w: WeaponData) -> void:
	if not visible or not _tiles.has(w.id) or not _tiles[w.id].visible:
		return
	var changed := _selected != w
	if changed:
		_mark(_selected, false)
		_selected = w
		_mark(w, true)
		_launch.text = "带%s出战" % w.display_name
	_show_weapon(w)
	if changed:
		Soundtrack.play_attack(w.id, true)
		loadout_changed.emit(w)


func _preview_input(event: InputEvent, w: WeaponData) -> void:
	if event is InputEventMouseMotion and _shown != w:
		_show_weapon(w)


func _end_preview(w: WeaponData) -> void:
	if _shown == w and _shown != _selected:
		_show_weapon(_selected)


func _show_hint() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if _shown != _selected:
		_hint.text = "点选%s" % _shown.display_name
	elif focus in _tabs:
		_hint.text = "点选分类查看武器"
	elif focus is GearTile:
		_hint.text = "点选武器查看招式"
	else:
		_hint.text = ""


func _show_weapon(w: WeaponData) -> void:
	var changed := _shown != w
	_shown = w
	_state.text = "已选" if _selected == w else "试用"
	_state.add_theme_color_override("font_color", _tint if _selected == w else A.GOLD)
	_show_hint()
	if not changed:
		return
	_icon.texture = SpriteGenerator.get_sprite("icon_" + w.id)
	_title.text = w.display_name
	var kind := "%s专属" % _character.display_name if not w.owner_id.is_empty() else "%s武器" % GROUPS[w.weapon_type + 1]
	_scaling.text = "T1    %s    %s加成" % [kind, SCALING[w.damage_scaling]]
	_effect.text = w.description
	_stats[0].text = _damage_label(w)
	_stats[1].text = "%.2f 秒" % DamageCalculator.cooldown(w, 0, _attrs)
	_stats[2].text = "%d px" % roundi(DamageCalculator.reach(w, 0, _attrs))
	_stats[3].text = "%d%%" % roundi(clampf(100 * w.crit_chance[0] + _attrs.get_attribute(GameEnums.Attribute.CRIT_CHANCE), 0, 100))
	_demo.preview(_character.id, w)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_down = event.pressed
	if not is_visible_in_tree():
		return
	if event is InputEventKey or event is InputEventJoypadButton:
		_pointer_down = false
	if event is InputEventKey and event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_R]:
		get_viewport().set_input_as_handled()
		return
	if _shown != _selected and event is InputEventKey and event.pressed:
		if event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_tiles[_shown.id].grab_focus()
			return
		_show_weapon(_selected)
	if (event is InputEventKey and event.pressed and not event.echo
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and get_viewport().gui_get_focus_owner() is GearTile):
		get_viewport().set_input_as_handled()
		launch_pressed.emit()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R and not event.is_command_or_control_pressed():
		get_viewport().set_input_as_handled()
		Soundtrack.tap()
		_random_weapon()
