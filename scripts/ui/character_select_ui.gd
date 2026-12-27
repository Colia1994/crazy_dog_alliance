extends "res://scripts/ui/screen_page.gd"

const Armory = preload("res://scripts/ui/weapon_select_ui.gd")
const DogRunner = preload("res://scripts/ui/dog_runner.gd")
const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")

const Art := preload("res://scripts/utils/dog_portraits.gd")
const Motion := preload("res://scripts/utils/dog_motion.gd")
const TILE_PORTRAIT := Rect2(4, 5, 71, 71)
const LINES := {
	"well_rounded":"我守门口。开饭了喊我。",
	"apprentice":"楼下那张沙发？我没见过。",
	"brawler":"往后站，我皮厚。",
	"one_armed":"再拿一把？耽误我跑。",
	"gladiator":"那把也给我，叼得住！",
	"ranger":"你扔远点，我接得住。",
	"hunter":"对面楼顶那只，归我。",
	"mage":"腿短怎么了？火又不靠腿跑。",
	"engineer":"扳手呢？刚还在嘴里。",
	"entrepreneur":"先别付，让我去摇个尾巴。",
	"chunky":"你歇会儿。今晚我值班。",
	"schnauzer":"闻到了，栏杆底下还有一枚。",
	"xiaoxue":"胡椒，快看我的爪印！",
	"collie":"飞盘转个弯，还能再接一次。",
	"samoyed":"这团雪？刚从我背上抖下来的。",
	"dachshund":"再退两步，弹簧要松了。",
}

signal character_selected(character: CharacterData)

var _roster := Control.new()
var _armory := Armory.new()
var _choose_weapon: Button
var _weapon_icon: TextureRect
const Keepsake := preload("res://scripts/core/keepsake.gd")
var _keepsake := preload("res://scripts/ui/keepsake_view.gd").new()
var _equipment_label: Label
var _picked: WeaponData
var _starters := {}
var _roll := RandomNumberGenerator.new()
var _character_system: CharacterSystem
var _weapons: ItemDatabase
var _catalog: Array[WeaponData]
var _next_tile := 0
var _buttons_by_id := {}
var _selected_character: CharacterData
var _needs_parts := false
var _pointer_down := false
var _previous_focus: Control
# 锁定队员可停留查看，不覆盖实际的出战人选和武器。
var _inspecting: CharacterData
var _shown: CharacterData
var _leaving := false
var _confirm_button: Button
var _marker: Label
var _portrait: TextureRect
var _trial := preload("res://scripts/ui/canine_preview.gd").new()
var _tiles := {}
var _gear_icons := {}
var _card: Panel
var _stage: Control
var _breed: Label
var _elapsed := 0.0
var _name: Label
var _role: Label
var _description: Label
var _details: Label
var _limit: Label
var _cost: Label
var _loadout: Label
var _seed: LineEdit
var _warning: Label

func _ready() -> void:
	GameManager.prepare_match()
	_fit_screen()
	prepare_roster()
	var first := _character_system.get_unlocked_characters()[0]
	var last := _character_system.get_character_by_id(GameManager.current_character.id) if GameManager.current_character else null
	if last and GameManager.is_unlocked(last):
		first = last
		var weapon := _weapons.get_weapon_by_id(GameManager.starting_weapon_id)
		if first.allows_weapon(weapon) and not weapon.legendary:
			_starters[first.id] = weapon
	_buttons_by_id[first.id].grab_focus()
	UIEffects.fade_in(self, 0.08)

func prepare_roster() -> void:
	if _character_system:
		return
	_character_system = CharacterSystem.new()
	_weapons = ItemDatabase.new()
	if not is_inside_tree():
		_character_system._build_default_characters()
		_weapons._build_default_weapons()
	add_child(_character_system)
	add_child(_weapons)
	_catalog = _weapons.get_all_weapons().filter(func(w): return not w.legendary)
	_roll.randomize()
	add_child(_roster)
	_roster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	add_child(_armory)
	_armory.back_pressed.connect(_close_armory)
	_armory.loadout_changed.connect(_equip)
	_armory.launch_pressed.connect(_on_confirm_pressed)

func _draw() -> void:
	var a := _screen_rect.position
	var b := _screen_rect.end
	draw_polygon(PackedVector2Array([a, Vector2(b.x,a.y), b, Vector2(a.x,b.y)]),
			PackedColorArray([Color("2d2244"),Color("241f41"),Color("17152d"),Color("14132a")]))
	draw_line(Vector2(48,92), Vector2(1232,92), Color("dcd0ff27"),1.0,true)
	draw_line(Vector2(48,607), Vector2(1232,607), Color("dcd0ff27"),1.0,true)


func _box(bg: Color, line: Color, stroke := 1, radius := 17) -> StyleBoxFlat:
	var style := A.box(bg,line,stroke)
	style.set_corner_radius_all(radius)
	return style


func _dress_tile(btn: Button, tint: Color, selected: bool) -> void:
	var surface := Color("251f3c")
	var bg := surface.lerp(tint,0.22 if selected else 0.045)
	var normal := _box(bg,tint,3 if selected else 0)
	if selected:
		normal.shadow_color = Color(tint,0.20)
		normal.shadow_size = 9
	# 上一页的松手位置可能留在另一格上。只给已选队员整圈描边和发光。
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.18)
	var focus := _box(Color.TRANSPARENT,A.PAPER,0)
	focus.border_width_bottom = 2
	btn.begin_bulk_theme_override()
	btn.add_theme_stylebox_override("normal",normal)
	btn.add_theme_stylebox_override("hover",normal)
	btn.add_theme_stylebox_override("pressed",pressed)
	btn.add_theme_stylebox_override("hover_pressed",pressed)
	btn.add_theme_stylebox_override("focus",focus)
	btn.end_bulk_theme_override()


func _build_ui() -> void:
	A.label(_roster,"天台小队",Rect2(48,16,243,62),37,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	A.button(_roster,"主菜单",Rect2(1068,25,164,45)).pressed.connect(GameManager.go_to_main_menu)
	var list := _character_system.get_all_characters()
	A.label(_roster, "%d / %d 已加入" % [list.filter(GameManager.is_unlocked).size(), list.size()],
			Rect2(224, 27, 203, 45), 20, A.DIM)
	var shuffle := A.button(_roster,"随机队员",Rect2(880,25,164,45))
	shuffle.pressed.connect(_random_dog)
	for i in list.size():
		var r := Rect2(48 + (i%4)*191,109 + floori(i/4.0)*123,179,116)
		var c := list[i]
		var locked := not GameManager.is_unlocked(c)
		var btn := A.button(_roster,"",r)
		var tint := Art.accent(c.id)
		if locked:
			tint = tint.lerp(A.DIM, 0.4)
		_dress_tile(btn,tint,false)
		var badge := Control.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		A.place(btn,badge,Rect2(0,0,179,116))
		_gear_icons[c.id] = A.icon(badge, SpriteGenerator.get_sprite("icon_" + c.default_weapon_id()), Rect2(11,81,30,30))
		badge.draw.connect(_tile_light.bind(badge,tint,locked))
		var dog := A.icon(btn,SpriteGenerator.get_sprite("dog_"+c.id),TILE_PORTRAIT)
		dog.pivot_offset = dog.size / 2
		if locked:
			dog.modulate = Color("d4cde8d0")
		_tiles[c.id] = dog
		var breed := c.description.get_slice("，", 0)
		A.label(btn, c.display_name, Rect2(79,8,93,38), 25, A.PAPER, HORIZONTAL_ALIGNMENT_CENTER, true)
		A.label(btn, c.unlock_condition if locked else breed, Rect2(78,45,95,27),
				17, A.GOLD if locked else A.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		A.label(btn, c.role, Rect2(43,82,82,28), 19, tint, HORIZONTAL_ALIGNMENT_CENTER, true)
		_buttons_by_id[c.id] = btn
		btn.pressed.connect(_on_character_clicked.bind(c))
		btn.focus_entered.connect(_focus_character.bind(c))
		btn.gui_input.connect(_on_character_input.bind(c))
		btn.mouse_exited.connect(_end_preview.bind(c))
	var last: Button = _buttons_by_id[list.back().id]
	last.focus_neighbor_right = last.get_path_to(shuffle)
	shuffle.focus_neighbor_left = shuffle.get_path_to(last)
	_marker = A.label(_roster,"已选",Rect2(0,0,43,28),17,A.INK,HORIZONTAL_ALIGNMENT_CENTER,true)
	_card = A.panel(_roster,Rect2(824,112,408,477))
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	A.place(_card,_stage,Rect2(0,0,408,198))
	_stage.draw.connect(_stage_light)
	_portrait = A.icon(_card,null,Rect2(20,12,180,180))
	_portrait.pivot_offset = _portrait.size / 2
	A.place(_card, _trial, Rect2(8, 8, 204, 188))
	_breed = A.label(_card,"",Rect2(208,34,184,29),18,A.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	_name = A.label(_card,"",Rect2(214,63,172,60),40,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
	_role = A.label(_card,"",Rect2(230,133,140,34),20,A.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	_description = A.label(_card,"",Rect2(6,197,396,33),20,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	var divider := ColorRect.new()
	divider.color = Color("f3ebff33")
	A.place(_card,divider,Rect2(22,232,364,1))
	A.label(_card,"特长",Rect2(23,235,44,50),18,A.MINT,HORIZONTAL_ALIGNMENT_LEFT,true)
	_details = A.label(_card,"",Rect2(78,234,308,54),18)
	_details.add_theme_constant_override("line_spacing",0)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_limit = A.label(_card,"限制",Rect2(23,285,44,46),18,A.CORAL,HORIZONTAL_ALIGNMENT_LEFT,true)
	_cost = A.label(_card,"",Rect2(78,290,308,39),18)
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	A.place(_card,_keepsake,Rect2(30,330,340,56))
	var equipment := A.panel(_card,Rect2(20,390,368,72),A.INK,A.LINE)
	equipment.add_theme_stylebox_override("panel",_box(Color("19162d"),A.INK,0,14))
	_weapon_icon = A.icon(equipment,null,Rect2(16,10,52,52))
	_equipment_label = A.label(equipment,"",Rect2(86,5,272,27),18,A.GOLD)
	_loadout = A.label(equipment,"",Rect2(86,32,272,32),19)
	A.label(_roster,"本局种子",Rect2(49,628,105,52),18,A.PAPER)
	_seed = LineEdit.new()
	_seed.placeholder_text = "留空随机"
	_seed.max_length = 9
	_seed.clear_button_enabled = true
	_seed.tooltip_text = "同一个种子，选同样的队员和武器，就能重玩这个开局。"
	_seed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_seed.add_theme_stylebox_override("normal", A.box(A.INK,A.LINE))
	_seed.add_theme_stylebox_override("focus", A.box(Color.TRANSPARENT,A.GOLD))
	_seed.add_theme_font_size_override("font_size",20)
	_seed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	A.place(_roster,_seed,Rect2(150,629,204,50))
	_seed.text_changed.connect(_validate_seed)
	_seed.text_submitted.connect(func(_text): _open_armory())
	_warning = A.label(_roster,"",Rect2(379,628,432,52),18,A.DIM)
	_choose_weapon = A.button(_roster,"",Rect2(824,623,223,62),A.GOLD,true,22)
	_choose_weapon.pressed.connect(_open_armory)
	_confirm_button = A.button(_roster,"直接出战",Rect2(1063,623,169,62),A.LINE,false,20)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_validate_seed("")


func _tile_light(badge: Control, tint: Color, locked: bool) -> void:
	badge.draw_circle(TILE_PORTRAIT.get_center(), 34, Color(tint,0.09 if locked else 0.20), true,-1,true)
	badge.draw_line(Vector2(13,79),Vector2(166,79),Color(tint,0.24),1.0)
	if locked:
		badge.draw_arc(Vector2(150,94), 5, PI, TAU, 16, A.GOLD, 2.5, true)
		badge.draw_rect(Rect2(142,94,16,11), A.GOLD)
		badge.draw_circle(Vector2(150,99), 2, A.INK, true, -1, true)
	badge.draw_set_transform(Vector2(42,73),0,Vector2(1,0.16))
	badge.draw_circle(Vector2.ZERO,26,Color("100c216b"),true,-1,true)
	badge.draw_set_transform(Vector2.ZERO)


func _stage_light() -> void:
	var id := _shown.id
	var tint := Art.accent(id)
	var center := Vector2(110,103)
	var t: float = _elapsed * TAU / Motion.TIMING[id].x
	_stage.draw_circle(center,90,Color(tint,0.16),true,-1,true)
	_stage.draw_circle(center,82,Color(tint,0.15),true,-1,true)
	_stage.draw_arc(center,94,t * 0.18, t * 0.18 + 1.48,64,Color(tint,0.52),1.8,true)
	if not _portrait.visible:
		return
	_stage.draw_set_transform(Vector2(110,184),0,Vector2(1,0.17))
	_stage.draw_circle(Vector2.ZERO,55 + _portrait.position.y*0.27,Color("17102e80"),true,-1,true)
	_stage.draw_set_transform(Vector2.ZERO)
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := center + Vector2(side * 85, -47 if i < 2 else 46)
		var phase := t + 1.6*i
		var r := 6.4 + 2.4 * sin(phase)
		p += Vector2(2*side,5) * sin(phase)
		_stage.draw_set_transform(p,0,Vector2.ONE*r)
		match id:
			"schnauzer":
				# 鼻尖两侧升起薄荷色的气味线。
				_stage.draw_arc(Vector2(-side * 0.6,0),0.9, -1.1 if side > 0 else 2.04, 1.1 if side > 0 else 4.24, 16, tint, 0.28, true)
				_stage.draw_circle(Vector2(side*0.93,0),0.23,tint,true,-1,true)
			"apprentice","xiaoxue":
				for axis in 3:
					var ray := Vector2.from_angle(phase*0.3 + axis*PI/3.0)
					_stage.draw_line(-ray,ray,tint,0.26,true)
			"one_armed":
				_stage.draw_colored_polygon(PackedVector2Array([Vector2(-0.6,0.2),Vector2(0.6,-1.4),
					Vector2(0.25,-0.25),Vector2(0.8,-0.25),Vector2(-0.5,1.4),Vector2(0,-0.05)]),tint)
			"ranger","hunter","collie":
				_stage.draw_arc(Vector2.ZERO,0.76,0,TAU,24,tint,0.2,true)
				_stage.draw_circle(Vector2.ZERO,0.23,tint,true,-1,true)
			"entrepreneur":
				_stage.draw_circle(Vector2(-0.4,-0.3),0.57,tint,true,-1,true)
				_stage.draw_circle(Vector2(0.4,-0.3),0.57,tint,true,-1,true)
				_stage.draw_colored_polygon(PackedVector2Array([Vector2(-0.85,0),Vector2(0,-0.44),
					Vector2(0.85,0),Vector2(0,0.97)]),tint)
			"chunky","brawler":
				_stage.draw_polyline(PackedVector2Array([Vector2(-1,0.5),Vector2(0,-0.4),Vector2(1,0.5)]),tint,0.4,true)
			"engineer","dachshund":
				_stage.draw_set_transform(p,phase*0.5,Vector2.ONE*r)
				_stage.draw_arc(Vector2.ZERO,0.65,0,TAU,12,tint,0.36,true)
				for j in 6:
					var ray := Vector2.from_angle(j*TAU/6)
					_stage.draw_line(ray*0.69,ray*1.1,tint,0.36,true)
			_:
				_stage.draw_colored_polygon(PackedVector2Array([Vector2(0,-1),Vector2(0.25,-0.25),
					Vector2.RIGHT,Vector2(0.25,0.25),Vector2.DOWN,Vector2(-0.25,0.25),
					Vector2.LEFT,Vector2(-0.25,-0.25)]),tint)
	_stage.draw_set_transform(Vector2.ZERO)


func _process(delta: float) -> void:
	if not _roster.visible or not _shown:
		return
	_elapsed += delta
	_update_pose()
	if _trial.waiting:
		_trial.prepare_step()
		return
	if _shown != _selected_character or _elapsed < 0.1:
		return
	# 先准备直接出战需要的狗狗，再每帧最多准备一个当前角色能用的武器格。
	if _needs_parts:
		_needs_parts = not DogRunner.prepare(_shown.id)
	elif _next_tile < _catalog.size():
		var weapon := _catalog[_next_tile]
		if _shown.allows_weapon(weapon):
			_armory.tile_for(weapon)
		_next_tile += 1


func _update_pose() -> void:
	var id := _shown.id
	var pose := Motion.pose(id,_elapsed)
	var tile: TextureRect = _tiles[id]
	var frame := SpriteGenerator.dog_frame(id, _elapsed)
	for node: TextureRect in [_portrait,tile]:
		var large := node == _portrait
		var weight := 1.0 if large else 0.48
		node.position = (Vector2(20,12) if large else TILE_PORTRAIT.position) + pose.origin*node.size.x*weight
		node.rotation = pose.get_rotation() * weight
		node.scale = Vector2.ONE.lerp(pose.get_scale(),weight)
		if large:
			node.scale *= 1.0 - 0.12 * (1.0 - smoothstep(0,0.20,_elapsed))
		node.texture = frame
	_stage.queue_redraw()


func set_run_seed(value: int) -> void:
	_seed.text = str(value) if value > 0 else ""
	_validate_seed(_seed.text)

func _validate_seed(value: String) -> void:
	var invalid := value != "" and (not value.is_valid_int() or value.to_int() < 1 or not value[0] in "0123456789")
	var locked := _shown if _shown and not GameManager.is_unlocked(_shown) else _inspecting
	_confirm_button.disabled = invalid or locked != null
	_choose_weapon.disabled = _confirm_button.disabled
	if _selected_character:
		_choose_weapon.text = "尚未解锁" if locked else "给%s选武器" % _selected_character.display_name
	if invalid:
		_warning.text = "填 1 到 9 位正整数，或留空"
	elif _shown and _shown != _selected_character and GameManager.is_unlocked(_shown):
		_warning.text = "点选%s" % _shown.display_name
	elif locked:
		_warning.text = "%s，解锁%s" % [locked.unlock_condition, locked.display_name]
		if _inspecting:
			_warning.text += "    点选其他队员"
	else:
		_warning.text = "“%s”" % LINES[_selected_character.id] if _selected_character else ""
	_warning.add_theme_color_override("font_color", A.CORAL if invalid else (A.GOLD if locked else A.DIM))


func _random_dog() -> void:
	var choices := _character_system.get_unlocked_characters()
	choices.erase(_selected_character)
	if not choices.is_empty():
		var id := choices[_roll.randi_range(0, choices.size() - 1)].id
		_buttons_by_id[id].grab_focus()


func _focus_character(c: CharacterData) -> void:
	# 鼠标和模拟触摸在按下时就获取焦点，等按钮松开再确认，允许滑出取消。
	if not _pointer_down:
		_on_character_clicked(c)


func _on_character_clicked(c: CharacterData) -> void:
	if not GameManager.is_unlocked(c):
		_inspecting = c
		_show_dog(c)
		return
	_inspecting = null
	if c == _selected_character:
		_show_dog(c)
		return
	if _selected_character:
		var prev := _selected_character.id
		_dress_tile(_buttons_by_id[prev],Art.accent(prev),false)
	_selected_character = c
	_needs_parts = true
	_next_tile = 0
	var tint := Art.accent(c.id)
	var btn: Button = _buttons_by_id[c.id]
	_dress_tile(btn,tint,true)
	_marker.position = btn.position + Vector2(128,82)
	_marker.add_theme_stylebox_override("normal",_box(tint,tint,0,8))
	A.style(_choose_weapon,tint,true)
	_equip(_starter(c))


func _starter(c: CharacterData) -> WeaponData:
	return _starters.get(c.id, _weapons.get_weapon_by_id(c.default_weapon_id()))


# 悬停只更新右侧预览，不改已选队员和出战武器。
func _show_dog(c: CharacterData) -> void:
	if _shown and _shown != c:
		var prev := _shown.id
		var tile: TextureRect = _tiles[prev]
		tile.texture = SpriteGenerator.get_sprite("dog_"+prev)
		tile.position = TILE_PORTRAIT.position
		tile.rotation = 0.0
		tile.scale = Vector2.ONE
	if _shown != c:
		_elapsed = 0.0
	_shown = c
	var tint := Art.accent(c.id)
	_trial.show_dog(c, _portrait, tint)
	_card.add_theme_stylebox_override("panel",_box(Color("211d38").lerp(tint,0.095),Color(tint,0.44),1,21))
	_name.text = c.display_name
	_role.text = c.role
	_role.add_theme_color_override("font_color",tint)
	_breed.text = c.description.get_slice("，",0)
	if c != _selected_character:
		_breed.text += " · 预览" if GameManager.is_unlocked(c) else " · 未解锁"
	_details.text = c.passive_description
	_cost.text = "无额外限制" if c.restriction_description.is_empty() else c.restriction_description
	_limit.visible = not c.restriction_description.is_empty()
	_cost.add_theme_color_override("font_color",A.DIM if c.restriction_description.is_empty() else A.PAPER)
	_keepsake.display(c.id, Keepsake.describe(c.id, [], 1, 1), true)
	var weapon := _starter(c)
	var recommended := weapon.id == c.default_weapon_id()
	_description.text = c.opener_hint(weapon)
	_equipment_label.text = "推荐起手" if recommended else "自选武器"
	_loadout.text = "%s      最多带 %d 把" % [weapon.display_name, c.max_weapons]
	if weapon.owner_id == c.id:
		_equipment_label.text = weapon.description
		_loadout.text = "%s  ·  专属     最多带 %d 把" % [weapon.display_name, c.max_weapons]
	_weapon_icon.texture = SpriteGenerator.get_sprite("icon_" + weapon.id)
	_validate_seed(_seed.text)
	_update_pose()


func _equip(weapon: WeaponData) -> void:
	_starters[_selected_character.id] = weapon
	_gear_icons[_selected_character.id].texture = SpriteGenerator.get_sprite("icon_" + weapon.id)
	_picked = weapon
	if _roster.visible:
		_show_dog(_selected_character)


func _on_character_input(event: InputEvent, c: CharacterData) -> void:
	if event is InputEventMouseMotion and _shown != c and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_mask == 0 and not event.relative.is_zero_approx():
		_show_dog(c)
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_open_armory()


func _end_preview(c: CharacterData) -> void:
	var previous := _inspecting if _inspecting else _selected_character
	if _shown == c and _shown != previous:
		_show_dog(previous)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_down = event.pressed
		var focus := get_viewport().gui_get_focus_owner()
		if event.pressed:
			# 试跑不接管键盘。按住头像时切换了队员，松手不能把焦点改回去。
			var trial := _trial.is_visible_in_tree() and _trial.get_global_rect().has_point(event.position)
			_previous_focus = null if trial else focus
		elif _previous_focus and _previous_focus.is_visible_in_tree() and focus != _previous_focus:
			# 滑出取消后，键盘继续从原来的位置操作。
			var tile := focus is Armory.GearTile or focus in _buttons_by_id.values()
			if tile and not focus.get_global_rect().has_point(event.position):
				_previous_focus.grab_focus()
	if not _roster.visible or not (event is InputEventKey or event is InputEventJoypadButton) or not event.pressed:
		return
	_pointer_down = false
	if event is InputEventKey and event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_R]:
		get_viewport().set_input_as_handled()
		return
	if _inspecting and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_buttons_by_id[_selected_character.id].grab_focus()
		return
	if _shown != (_inspecting if _inspecting else _selected_character):
		if event.is_action_pressed("ui_accept") and not _seed.has_focus():
			get_viewport().set_input_as_handled()
			_buttons_by_id[_shown.id].grab_focus()
			return
		_end_preview(_shown)
	if event is InputEventKey and event.keycode == KEY_R and not _seed.has_focus() and not event.is_command_or_control_pressed():
		get_viewport().set_input_as_handled()
		Soundtrack.tap()
		_random_dog()


func _open_armory() -> void:
	if _choose_weapon.disabled or _armory.visible or not GameManager.is_unlocked(_selected_character):
		return
	_roster.hide()
	_end_preview(_shown)
	_armory.open_for(_selected_character, _catalog, _picked, _seed.text.to_int())


func _close_armory() -> void:
	_armory.hide()
	_roster.show()
	_show_dog(_selected_character)
	_choose_weapon.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _roster.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		GameManager.go_to_main_menu()

func _on_confirm_pressed() -> void:
	if _leaving or _selected_character == null or _confirm_button.disabled:
		return
	if not GameManager.start_new_game(_selected_character,GameEnums.DangerLevel.D0,_seed.text.to_int(), _picked.id):
		return
	_leaving = true
	_trial.stop()
	if not GameManager.is_arena_ready():
		var launch: Button = _armory._launch if _armory.visible else _confirm_button
		launch.text = "出战中…"
		launch.disabled = true
		process_mode = Node.PROCESS_MODE_DISABLED
	character_selected.emit(_selected_character)
	GameManager.go_to_game()
