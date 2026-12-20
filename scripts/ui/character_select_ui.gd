extends Control

const Armory = preload("res://scripts/ui/weapon_select_ui.gd")
const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")

const Art := preload("res://scripts/utils/dog_portraits.gd")
const Motion := preload("res://scripts/utils/dog_motion.gd")
const PICK_HINT := "方向键选队员      回车选武器"
const ROLES := {
	"well_rounded":"均衡全能", "apprentice":"升级成长", "brawler":"近战重甲",
	"one_armed":"单武器速攻", "gladiator":"混搭提速", "ranger":"远程专精",
	"hunter":"超远射程", "mage":"元素专精", "engineer":"工程强化",
	"entrepreneur":"商店折扣", "chunky":"生命强化", "schnauzer":"嗅探暴击",
}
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
var _buttons_by_id := {}
var _selected_character: CharacterData
var _shown: CharacterData
var _leaving := false
var _confirm_button: Button
var _marker: Label
var _portrait: TextureRect
var _tiles := {}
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
	_character_system = CharacterSystem.new()
	_weapons = ItemDatabase.new()
	add_child(_character_system)
	add_child(_weapons)
	_roll.randomize()
	add_child(_roster)
	_roster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	add_child(_armory)
	_armory.back_pressed.connect(_close_armory)
	_armory.loadout_changed.connect(_equip)
	_armory.launch_pressed.connect(_on_confirm_pressed)
	var first := _character_system.get_unlocked_characters()[0]
	var last := GameManager.current_character
	if last and _buttons_by_id.has(last.id):
		first = _character_system.get_character_by_id(last.id)
		var weapon := _weapons.get_weapon_by_id(GameManager.starting_weapon_id)
		if first.allows_weapon(weapon):
			_starters[first.id] = weapon
	_buttons_by_id[first.id].grab_focus()
	UIEffects.fade_in(self,0.2)

func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]),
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
	btn.add_theme_stylebox_override("normal",normal)
	btn.add_theme_stylebox_override("hover",_box(bg.lightened(0.09),tint,2))
	btn.add_theme_stylebox_override("pressed",_box(bg.darkened(0.10),tint,3))
	btn.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,tint,2))


func _build_ui() -> void:
	A.label(_roster,"天台小队",Rect2(48,16,243,62),37,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	A.button(_roster,"主菜单   Esc",Rect2(1068,25,164,45)).pressed.connect(GameManager.go_to_main_menu)
	var list := _character_system.get_unlocked_characters()
	var shuffle := A.button(_roster,"随机队员   R",Rect2(880,25,164,45))
	shuffle.pressed.connect(_random_dog)
	for i in list.size():
		var r := Rect2(48 + (i%4)*191,112 + floori(i/4.0)*163,179,151)
		var c := list[i]
		var btn := A.button(_roster,"",r)
		var tint := Art.accent(c.id)
		_dress_tile(btn,tint,false)
		var badge := Control.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		A.place(btn,badge,Rect2(0,0,179,99))
		badge.draw.connect(_tile_light.bind(badge,tint))
		var dog := A.icon(btn,SpriteGenerator.get_sprite("dog_"+c.id),Rect2(45,5,89,89))
		dog.pivot_offset = dog.size / 2
		_tiles[c.id] = dog
		var breed := c.description.get_slice("，", 0)
		var name_x := (179 - 52 - 15 * breed.length()) * 0.5
		A.label(btn, c.display_name, Rect2(name_x,94,44,26), 20, A.PAPER, HORIZONTAL_ALIGNMENT_CENTER, true)
		A.label(btn, breed, Rect2(name_x + 52,96,15 * breed.length() + 2,24), 15, A.DIM)
		A.label(btn,ROLES[c.id],Rect2(0,120,179,24),16,tint,HORIZONTAL_ALIGNMENT_CENTER)
		_buttons_by_id[c.id] = btn
		btn.pressed.connect(_on_character_clicked.bind(c))
		btn.focus_entered.connect(_on_character_clicked.bind(c))
		btn.gui_input.connect(_on_character_input.bind(c))
		btn.mouse_exited.connect(_end_preview.bind(c))
	var last: Button = _buttons_by_id[list.back().id]
	last.focus_neighbor_right = last.get_path_to(shuffle)
	shuffle.focus_neighbor_left = shuffle.get_path_to(last)
	_marker = A.label(_roster,"已选",Rect2(0,0,36,23),14,A.INK,HORIZONTAL_ALIGNMENT_CENTER,true)
	_card = A.panel(_roster,Rect2(824,112,408,477))
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	A.place(_card,_stage,Rect2(0,0,408,198))
	_stage.draw.connect(_stage_light)
	_portrait = A.icon(_card,null,Rect2(20,12,180,180))
	_portrait.pivot_offset = _portrait.size / 2
	_breed = A.label(_card,"",Rect2(214,36,172,29),17,A.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	_name = A.label(_card,"",Rect2(214,63,172,60),40,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
	_role = A.label(_card,"",Rect2(230,133,140,34),18,A.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	_description = A.label(_card,"",Rect2(6,197,396,33),18,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	var divider := ColorRect.new()
	divider.color = Color("f3ebff33")
	A.place(_card,divider,Rect2(22,232,364,1))
	A.label(_card,"特长",Rect2(23,235,44,50),18,A.MINT,HORIZONTAL_ALIGNMENT_LEFT,true)
	_details = A.label(_card,"",Rect2(78,234,308,54),16)
	_details.add_theme_constant_override("line_spacing",0)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_limit = A.label(_card,"限制",Rect2(23,285,44,46),18,A.CORAL,HORIZONTAL_ALIGNMENT_LEFT,true)
	_cost = A.label(_card,"",Rect2(78,290,308,39),17)
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	A.place(_card,_keepsake,Rect2(30,330,340,56))
	var equipment := A.panel(_card,Rect2(20,390,368,72),A.INK,A.LINE)
	equipment.add_theme_stylebox_override("panel",_box(Color("19162d"),A.INK,0,14))
	_weapon_icon = A.icon(equipment,null,Rect2(16,10,52,52))
	_equipment_label = A.label(equipment,"",Rect2(86,7,264,24),15,A.GOLD)
	_loadout = A.label(equipment,"",Rect2(86,31,265,32),18)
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
	_warning = A.label(_roster,"",Rect2(379,628,432,52),16,A.DIM)
	_choose_weapon = A.button(_roster,"",Rect2(824,623,223,62),A.GOLD,true,22)
	_choose_weapon.pressed.connect(_open_armory)
	_confirm_button = A.button(_roster,"直接出战",Rect2(1063,623,169,62),A.LINE,false,20)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_validate_seed("")


func _tile_light(badge: Control, tint: Color) -> void:
	badge.draw_circle(Vector2(89.5,50),41,Color(tint,0.20),true,-1,true)
	badge.draw_set_transform(Vector2(89.5,89),0,Vector2(1,0.16))
	badge.draw_circle(Vector2.ZERO,34,Color("100c216b"),true,-1,true)
	badge.draw_set_transform(Vector2.ZERO)


func _stage_light() -> void:
	var id := _shown.id
	var tint := Art.accent(id)
	var center := Vector2(110,103)
	var t: float = _elapsed * TAU / Motion.TIMING[id].x
	_stage.draw_circle(center,90,Color(tint,0.16),true,-1,true)
	_stage.draw_circle(center,82,Color(tint,0.15),true,-1,true)
	_stage.draw_arc(center,94,t * 0.18, t * 0.18 + 1.48,64,Color(tint,0.52),1.8,true)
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
			"apprentice":
				for axis in 3:
					var ray := Vector2.from_angle(phase*0.3 + axis*PI/3.0)
					_stage.draw_line(-ray,ray,tint,0.26,true)
			"one_armed":
				_stage.draw_colored_polygon(PackedVector2Array([Vector2(-0.6,0.2),Vector2(0.6,-1.4),
					Vector2(0.25,-0.25),Vector2(0.8,-0.25),Vector2(-0.5,1.4),Vector2(0,-0.05)]),tint)
			"ranger","hunter":
				_stage.draw_arc(Vector2.ZERO,0.76,0,TAU,24,tint,0.2,true)
				_stage.draw_circle(Vector2.ZERO,0.23,tint,true,-1,true)
			"entrepreneur":
				_stage.draw_circle(Vector2(-0.4,-0.3),0.57,tint,true,-1,true)
				_stage.draw_circle(Vector2(0.4,-0.3),0.57,tint,true,-1,true)
				_stage.draw_colored_polygon(PackedVector2Array([Vector2(-0.85,0),Vector2(0,-0.44),
					Vector2(0.85,0),Vector2(0,0.97)]),tint)
			"chunky","brawler":
				_stage.draw_polyline(PackedVector2Array([Vector2(-1,0.5),Vector2(0,-0.4),Vector2(1,0.5)]),tint,0.4,true)
			"engineer":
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


func _update_pose() -> void:
	var id := _shown.id
	var pose := Motion.pose(id,_elapsed)
	var tile: TextureRect = _tiles[id]
	var frame := SpriteGenerator.dog_frame(id, _elapsed)
	for node: TextureRect in [_portrait,tile]:
		var large := node == _portrait
		var weight := 1.0 if large else 0.48
		node.position = (Vector2(20,12) if large else Vector2(45,5)) + pose.origin*node.size.x*weight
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
	_confirm_button.disabled = invalid
	_choose_weapon.disabled = invalid
	_warning.text = "填 1 到 9 位正整数，或留空" if invalid else PICK_HINT
	_warning.add_theme_color_override("font_color", A.CORAL if invalid else A.DIM)


func _random_dog() -> void:
	var choices := _buttons_by_id.keys()
	choices.erase(_selected_character.id)
	if not choices.is_empty():
		var id: String = choices[_roll.randi_range(0, choices.size() - 1)]
		_buttons_by_id[id].grab_focus()


func _on_character_clicked(c: CharacterData) -> void:
	if c == _selected_character:
		_end_preview(_shown)
		return
	if _selected_character:
		var prev := _selected_character.id
		_dress_tile(_buttons_by_id[prev],Art.accent(prev),false)
	_selected_character = c
	var tint := Art.accent(c.id)
	var btn: Button = _buttons_by_id[c.id]
	_dress_tile(btn,tint,true)
	_marker.position = btn.position + Vector2(6,8)
	_marker.add_theme_stylebox_override("normal",_box(tint,tint,0,8))
	A.style(_choose_weapon,tint,true)
	_choose_weapon.text = "给%s选武器" % c.display_name
	_equip(_starter(c))


func _starter(c: CharacterData) -> WeaponData:
	return _starters.get(c.id, _weapons.get_weapon_by_id(c.default_weapon_id()))


# 悬停只更新右侧预览，不改已选队员和出战武器。
func _show_dog(c: CharacterData) -> void:
	if _shown and _shown != c:
		var prev := _shown.id
		var tile: TextureRect = _tiles[prev]
		tile.texture = SpriteGenerator.get_sprite("dog_"+prev)
		tile.position = Vector2(45,5)
		tile.rotation = 0.0
		tile.scale = Vector2.ONE
	if _shown != c:
		_elapsed = 0.0
	_shown = c
	var tint := Art.accent(c.id)
	_card.add_theme_stylebox_override("panel",_box(Color("211d38").lerp(tint,0.095),Color(tint,0.44),1,21))
	_name.text = c.display_name
	_role.text = ROLES[c.id]
	_role.add_theme_color_override("font_color",tint)
	_breed.text = c.description.get_slice("，",0)
	_description.text = "“%s”" % LINES[c.id]
	_details.text = c.passive_description
	_cost.text = "无额外限制" if c.restriction_description.is_empty() else c.restriction_description
	_limit.visible = not c.restriction_description.is_empty()
	_cost.add_theme_color_override("font_color",A.DIM if c.restriction_description.is_empty() else A.PAPER)
	_keepsake.display(c.id, Keepsake.describe(c.id, [], 1, 1), true)
	var weapon := _starter(c)
	_equipment_label.text = "开场武器" if c == _selected_character else "%s的开场武器" % c.display_name
	if not _choose_weapon.disabled:
		_warning.text = PICK_HINT if c == _selected_character else "点击或按回车选%s" % c.display_name
	_loadout.text = "%s      最多带 %d 把" % [weapon.display_name, c.max_weapons]
	_weapon_icon.texture = SpriteGenerator.get_sprite("icon_" + weapon.id)
	_update_pose()


func _equip(weapon: WeaponData) -> void:
	_starters[_selected_character.id] = weapon
	_picked = weapon
	if _roster.visible:
		_show_dog(_selected_character)


func _on_character_input(event: InputEvent, c: CharacterData) -> void:
	if event is InputEventMouseMotion and _shown != c:
		_show_dog(c)
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_open_armory()


func _end_preview(c: CharacterData) -> void:
	if _shown == c and _shown != _selected_character:
		_show_dog(_selected_character)


func _input(event: InputEvent) -> void:
	if not _roster.visible or not event is InputEventKey or not event.pressed:
		return
	if event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_R]:
		get_viewport().set_input_as_handled()
		return
	if _shown != _selected_character:
		if event.is_action_pressed("ui_accept") and not _seed.has_focus():
			get_viewport().set_input_as_handled()
			_buttons_by_id[_shown.id].grab_focus()
			return
		_show_dog(_selected_character)
	if event.keycode == KEY_R and not _seed.has_focus() and not event.is_command_or_control_pressed():
		get_viewport().set_input_as_handled()
		Soundtrack.tap()
		_random_dog()


func _open_armory() -> void:
	if _choose_weapon.disabled or _armory.visible:
		return
	_roster.hide()
	_end_preview(_shown)
	_armory.open_for(_selected_character, _weapons.get_all_weapons(), _picked, _seed.text.to_int())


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
	_leaving = true
	character_selected.emit(_selected_character)
	GameManager.start_new_game(_selected_character,GameEnums.DangerLevel.D0,_seed.text.to_int(), _picked.id)
	GameManager.go_to_game()
