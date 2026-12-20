extends Control

const Armory = preload("res://scripts/ui/weapon_select_ui.gd")
const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")

# 选角卡片与详情共用同一组打法和主题色。
const PROFILES := {
	"well_rounded": ["均衡全能", A.GOLD],
	"apprentice": ["升级成长", Color("74d6ff")],
	"brawler": ["近战重甲", A.MINT],
	"one_armed": ["单武器速攻", A.CORAL],
	"gladiator": ["混搭提速", Color("df9bff")],
	"ranger": ["远程专精", Color("79acff")],
	"hunter": ["超远射程", Color("b7ed82")],
	"mage": ["元素专精", Color("b7a1ff")],
	"engineer": ["工程强化", Color("ffb45e")],
	"entrepreneur": ["商店折扣", Color("ff9fd1")],
	"chunky": ["生命强化", Color("ff9479")],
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
	draw_rect(Rect2(Vector2.ZERO, size), A.INK)
	for x in 24:
		draw_line(Vector2(72*x-160,720),Vector2(72*x+200,0),Color("211a35"),28)
	draw_rect(Rect2(52,106,1176,2), A.LINE)

func _build_ui() -> void:
	A.label(_roster,"选择队员",Rect2(54,23,300,62),38,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	A.label(_roster,"01   /   组建战队",Rect2(265,34,240,42),17,A.GOLD)
	A.button(_roster,"返回主菜单",Rect2(1056,32,168,45)).pressed.connect(GameManager.go_to_main_menu)
	var list := _character_system.get_unlocked_characters()
	for i in list.size() + 1:
		var r := Rect2(54 + (i%4)*192,133 + floori(i/4.0)*152,178,138)
		if i == list.size():
			var shuffle := A.button(_roster,"?\n随机队员",r,A.LINE,false,22)
			shuffle.pressed.connect(func(): _on_character_clicked(list.pick_random()))
			continue
		var c := list[i]
		var btn := A.button(_roster,"",r)
		var tint: Color = PROFILES[c.id][1]
		btn.add_theme_stylebox_override("normal", A.box(A.CARD.lerp(tint,0.045),A.LINE.lerp(tint,0.22),2,4))
		A.icon(btn,SpriteGenerator.get_sprite("dog_"+c.id),Rect2(47,4,84,84))
		A.label(btn,c.display_name,Rect2(0,84,178,26),19,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
		A.label(btn,PROFILES[c.id][0],Rect2(0,108,178,24),16,tint,HORIZONTAL_ALIGNMENT_CENTER)
		_buttons_by_id[c.id] = btn
		btn.pressed.connect(_on_character_clicked.bind(c))
		btn.focus_entered.connect(_on_character_clicked.bind(c))
		btn.gui_input.connect(_on_character_key)
	_marker = A.label(_roster,"已选",Rect2(0,0,36,23),14,A.INK,HORIZONTAL_ALIGNMENT_CENTER,true)
	_marker.add_theme_stylebox_override("normal", A.box(A.GOLD,A.GOLD,0))
	var card := A.panel(_roster,Rect2(844,133,380,442),A.CARD,A.GOLD)
	_portrait = A.icon(card,null,Rect2(30,15,136,136))
	_name = A.label(card,"",Rect2(177,32,170,48),34,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
	_role = A.label(card,"",Rect2(189,91,146,32),18,A.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	_description = A.label(card,"",Rect2(8,154,364,32),17,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	var divider := ColorRect.new()
	divider.color = A.LINE
	A.place(card,divider,Rect2(20,198,340,2))
	A.label(card,"优势",Rect2(20,206,44,64),18,A.MINT,HORIZONTAL_ALIGNMENT_LEFT,true)
	_details = A.label(card,"",Rect2(70,206,296,64),17)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	A.label(card,"限制",Rect2(20,270,44,64),18,A.CORAL,HORIZONTAL_ALIGNMENT_LEFT,true)
	_cost = A.label(card,"",Rect2(70,270,296,64),17)
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var equipment := A.panel(card,Rect2(18,351,344,72),A.INK,A.LINE)
	_weapon_icon = A.icon(equipment,null,Rect2(12,8,56,56))
	A.label(equipment,"起始武器",Rect2(81,7,200,24),15,A.GOLD)
	_loadout = A.label(equipment,"",Rect2(81,31,250,32),18)
	A.label(_roster,"本局种子",Rect2(56,609,120,52),19,A.GOLD)
	_seed = LineEdit.new()
	_seed.placeholder_text = "留空随机"
	_seed.max_length = 9
	_seed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_seed.add_theme_stylebox_override("normal", A.box(A.INK,A.LINE))
	_seed.add_theme_font_size_override("font_size",20)
	_seed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	A.place(_roster,_seed,Rect2(165,610,204,50))
	_seed.text_changed.connect(_validate_seed)
	_seed.text_submitted.connect(func(_text): _open_armory())
	_warning = A.label(_roster,"同一队员、武器和种子可复现开局",Rect2(396,609,430,52),16,A.DIM)
	_choose_weapon = A.button(_roster, "选择武器   →", Rect2(844,602,212,66), A.GOLD,true,22)
	_choose_weapon.pressed.connect(_open_armory)
	_confirm_button = A.button(_roster,"直接出战",Rect2(1070,602,154,66),A.LINE,false,20)
	_confirm_button.pressed.connect(_on_confirm_pressed)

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
	_selected_character = c
	var btn: Button = _buttons_by_id[c.id]
	_marker.position = btn.position + Vector2(6,7)
	var tint: Color = PROFILES[c.id][1]
	_portrait.texture = SpriteGenerator.get_sprite("dog_"+c.id)
	_name.text = c.display_name
	_role.text = PROFILES[c.id][0]
	_role.add_theme_color_override("font_color",tint)
	_role.add_theme_stylebox_override("normal",A.box(A.INK.lerp(tint,0.12),tint.darkened(0.35),1))
	_description.text = c.description
	# 多数角色把限制写在末行，卷卷和黑风则用逗号隔开。
	var separator := "，" if c.id in ["hunter","chunky"] else "\n"
	var parts := c.passive_description.rsplit(separator,true,1)
	_details.text = parts[0]
	_cost.text = parts[1] if parts.size() > 1 else "无额外限制"
	_cost.add_theme_color_override("font_color",A.PAPER if parts.size() > 1 else A.DIM)
	if c.id == "apprentice":
		_cost.text = "偶数级" + _cost.text
	_equip(_weapons.get_weapon_by_id(c.default_weapon_id()))
	UIEffects.scale_bounce(_portrait,0.25)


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
