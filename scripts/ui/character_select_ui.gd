extends Control

const Armory = preload("res://scripts/ui/weapon_select_ui.gd")
const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")

const Art := preload("res://scripts/utils/dog_portraits.gd")
const Motion := preload("res://scripts/utils/dog_motion.gd")
const ROLES := {
	"well_rounded":"均衡全能", "apprentice":"升级成长", "brawler":"近战重甲",
	"one_armed":"单武器速攻", "gladiator":"混搭提速", "ranger":"远程专精",
	"hunter":"超远射程", "mage":"元素专精", "engineer":"工程强化",
	"entrepreneur":"商店折扣", "chunky":"生命强化", "schnauzer":"嗅探暴击",
}

signal character_selected(character: CharacterData)

var _roster := Control.new()
var _armory := Armory.new()
var _choose_weapon: Button
var _weapon_icon: TextureRect
var _picked: WeaponData
var _character_system: CharacterSystem
var _weapons: ItemDatabase
var _buttons_by_id := {}
var _selected_character: CharacterData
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
var _cost: Label
var _loadout: Label
var _seed: LineEdit
var _warning: Label

func _ready() -> void:
	_character_system = CharacterSystem.new()
	_weapons = ItemDatabase.new()
	add_child(_character_system)
	add_child(_weapons)
	add_child(_roster)
	_roster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	add_child(_armory)
	_armory.back_pressed.connect(_close_armory)
	_armory.loadout_changed.connect(_equip)
	_armory.launch_pressed.connect(_on_confirm_pressed)
	_on_character_clicked(_character_system.get_unlocked_characters()[0])
	_buttons_by_id[_selected_character.id].grab_focus()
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
	var bg := surface.lerp(tint,0.27 if selected else 0.11)
	var edge := tint if selected else surface.lerp(tint,0.38)
	var normal := _box(bg,edge,3 if selected else 1)
	if selected:
		normal.shadow_color = Color(tint,0.20)
		normal.shadow_size = 9
	btn.add_theme_stylebox_override("normal",normal)
	btn.add_theme_stylebox_override("hover",_box(bg.lightened(0.09),tint,2))
	btn.add_theme_stylebox_override("pressed",_box(bg.darkened(0.10),tint,3))
	btn.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,tint,2))


func _build_ui() -> void:
	A.label(_roster,"选择队员",Rect2(48,16,220,62),37,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	A.label(_roster,"01   /   组建战队",Rect2(233,28,262,44),17,A.GOLD)
	A.button(_roster,"返回主菜单",Rect2(1068,25,164,45)).pressed.connect(GameManager.go_to_main_menu)
	var list := _character_system.get_unlocked_characters()
	var shuffle := A.button(_roster,"随机队员",Rect2(880,25,164,45), A.GOLD)
	shuffle.pressed.connect(func(): _on_character_clicked(list.pick_random()))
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
		btn.gui_input.connect(_on_character_key)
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
	A.place(_card,divider,Rect2(22,242,364,1))
	A.label(_card,"优势",Rect2(23,250,44,64),18,A.MINT,HORIZONTAL_ALIGNMENT_LEFT,true)
	_details = A.label(_card,"",Rect2(78,250,308,64),17)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	A.label(_card,"限制",Rect2(23,314,44,64),18,A.CORAL,HORIZONTAL_ALIGNMENT_LEFT,true)
	_cost = A.label(_card,"",Rect2(78,314,308,64),17)
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var equipment := A.panel(_card,Rect2(20,385,368,72),A.INK,A.LINE)
	equipment.add_theme_stylebox_override("panel",_box(Color("19162d"),Color("514464"),1,14))
	_weapon_icon = A.icon(equipment,null,Rect2(16,10,52,52))
	A.label(equipment,"起始武器",Rect2(86,7,200,24),15,A.GOLD)
	_loadout = A.label(equipment,"",Rect2(86,31,265,32),18)
	A.label(_roster,"本局种子",Rect2(49,628,105,52),18,A.PAPER)
	_seed = LineEdit.new()
	_seed.placeholder_text = "留空随机"
	_seed.max_length = 9
	_seed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_seed.add_theme_stylebox_override("normal", A.box(A.INK,A.LINE))
	_seed.add_theme_stylebox_override("focus", A.box(Color.TRANSPARENT,A.GOLD))
	_seed.add_theme_font_size_override("font_size",20)
	_seed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	A.place(_roster,_seed,Rect2(150,629,204,50))
	_seed.text_changed.connect(_validate_seed)
	_seed.text_submitted.connect(func(_text): _open_armory())
	_warning = A.label(_roster,"同一队员、武器和种子可复现开局",Rect2(379,628,432,52),16,A.DIM)
	_choose_weapon = A.button(_roster,"选择武器   →",Rect2(824,623,223,62),A.GOLD,true,22)
	_choose_weapon.pressed.connect(_open_armory)
	_confirm_button = A.button(_roster,"直接出战",Rect2(1063,623,169,62),A.LINE,false,20)
	_confirm_button.pressed.connect(_on_confirm_pressed)


func _tile_light(badge: Control, tint: Color) -> void:
	badge.draw_circle(Vector2(89.5,50),41,Color(tint,0.20),true,-1,true)
	badge.draw_set_transform(Vector2(89.5,89),0,Vector2(1,0.16))
	badge.draw_circle(Vector2.ZERO,34,Color("100c216b"),true,-1,true)
	badge.draw_set_transform(Vector2.ZERO)


func _stage_light() -> void:
	var id := _selected_character.id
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
	if not _roster.visible or not _selected_character:
		return
	_elapsed += delta
	_update_pose()


func _update_pose() -> void:
	var id := _selected_character.id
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
	_warning.text = "请输入 1 至 9 位正整数" if invalid else "同一队员、武器和种子可复现开局"
	_warning.add_theme_color_override("font_color", A.CORAL if invalid else A.DIM)

func _on_character_clicked(c: CharacterData) -> void:
	if c == _selected_character:
		return
	if _selected_character:
		var prev := _selected_character.id
		_dress_tile(_buttons_by_id[prev],Art.accent(prev),false)
		var tile: TextureRect = _tiles[prev]
		tile.texture = SpriteGenerator.get_sprite("dog_"+prev)
		tile.position = Vector2(45,5)
		tile.rotation = 0.0
		tile.scale = Vector2.ONE
	_selected_character = c
	_elapsed = 0.0
	var btn: Button = _buttons_by_id[c.id]
	var tint := Art.accent(c.id)
	_dress_tile(btn,tint,true)
	_marker.position = btn.position + Vector2(6,8)
	_marker.add_theme_stylebox_override("normal",_box(tint,tint,0,8))
	_card.add_theme_stylebox_override("panel",_box(Color("211d38").lerp(tint,0.095),Color(tint,0.64),2,21))
	A.style(_choose_weapon,tint,true)
	_name.text = c.display_name
	_role.text = ROLES[c.id]
	_role.add_theme_color_override("font_color",tint)
	_role.add_theme_stylebox_override("normal",_box(A.INK.lerp(tint,0.10),Color(tint,0.58),1,17))
	_breed.text = c.description.get_slice("，",0)
	_description.text = c.description.trim_prefix(_breed.text + "，")
	_details.text = c.passive_description
	_cost.text = "无额外限制" if c.restriction_description.is_empty() else c.restriction_description
	_cost.add_theme_color_override("font_color",A.DIM if c.restriction_description.is_empty() else A.PAPER)
	_equip(_weapons.get_weapon_by_id(c.default_weapon_id()))
	_update_pose()


func _equip(weapon: WeaponData) -> void:
	_picked = weapon
	_loadout.text = "%s     /     %d 个武器槽" % [weapon.display_name, _selected_character.max_weapons]
	_weapon_icon.texture = SpriteGenerator.get_sprite("icon_" + weapon.id)


func _on_character_key(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_open_armory()


func _open_armory() -> void:
	if _choose_weapon.disabled or _armory.visible:
		return
	_roster.hide()
	_armory.open_for(_selected_character, _weapons.get_all_weapons(), _picked, _seed.text.to_int())


func _close_armory() -> void:
	_armory.hide()
	_roster.show()
	_choose_weapon.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _roster.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		GameManager.go_to_main_menu()

func _on_confirm_pressed() -> void:
	if _selected_character == null or _confirm_button.disabled:
		return
	character_selected.emit(_selected_character)
	GameManager.start_new_game(_selected_character,GameEnums.DangerLevel.D0,_seed.text.to_int(), _picked.id)
	GameManager.go_to_game()
