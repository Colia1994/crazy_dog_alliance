extends Control

const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")

signal character_selected(character: CharacterData)

var _character_system: CharacterSystem
var _weapons: ItemDatabase
var _buttons_by_id := {}
var _selected_character: CharacterData
var _confirm_button: Button
var _portrait: TextureRect
var _name: Label
var _description: Label
var _details: Label
var _loadout: Label
var _seed: LineEdit
var _warning: Label

func _ready() -> void:
	_character_system = CharacterSystem.new()
	_weapons = ItemDatabase.new()
	add_child(_character_system)
	add_child(_weapons)
	_build_ui()
	_on_character_clicked(_character_system.get_unlocked_characters()[0])
	UIEffects.fade_in(self,0.2)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), A.INK)
	for x in 24:
		draw_line(Vector2(72*x-160,720),Vector2(72*x+200,0),Color("211a35"),28)
	draw_rect(Rect2(52,106,1176,2), A.LINE)

func _build_ui() -> void:
	A.label(self,"选择队员",Rect2(54,23,300,62),38,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	A.label(self,"01   /   组建战队",Rect2(265,34,240,42),17,A.GOLD)
	A.button(self,"返回主菜单",Rect2(1056,32,168,45)).pressed.connect(GameManager.go_to_main_menu)
	var list := _character_system.get_unlocked_characters()
	for i in list.size() + 1:
		var r := Rect2(54 + (i%4)*192,133 + floori(i/4.0)*152,178,138)
		if i == list.size():
			var shuffle := A.button(self,"?\n随机队员",r,A.LINE,false,22)
			shuffle.pressed.connect(func(): _on_character_clicked(list.pick_random()))
			continue
		var c := list[i]
		var btn := A.button(self,"",r)
		A.icon(btn,SpriteGenerator.get_sprite("dog_"+c.id),Rect2(49,9,80,80))
		A.label(btn,c.display_name,Rect2(0,91,178,32),20,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
		_buttons_by_id[c.id] = btn
		btn.pressed.connect(_on_character_clicked.bind(c))
	var card := A.panel(self,Rect2(844,133,380,442),A.CARD,A.GOLD)
	_portrait = A.icon(card,null,Rect2(110,19,160,160))
	_name = A.label(card,"",Rect2(10,183,360,50),32,A.GOLD,HORIZONTAL_ALIGNMENT_CENTER,true)
	_description = A.label(card,"",Rect2(8,235,364,32),17,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	_loadout = A.label(card,"",Rect2(8,280,364,40),18,A.MINT,HORIZONTAL_ALIGNMENT_CENTER)
	_details = A.label(card,"",Rect2(30,321,320,104),18,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	A.label(self,"本局种子",Rect2(56,609,120,52),19,A.GOLD)
	_seed = LineEdit.new()
	_seed.placeholder_text = "留空随机"
	_seed.max_length = 9
	_seed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_seed.add_theme_stylebox_override("normal", A.box(A.INK,A.LINE))
	_seed.add_theme_font_size_override("font_size",20)
	_seed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	A.place(self,_seed,Rect2(165,610,204,50))
	_seed.text_changed.connect(_validate_seed)
	_warning = A.label(self,"同一种子可复现同一开局",Rect2(396,609,430,52),16,A.DIM)
	_confirm_button = A.button(self,"进入战场   →",Rect2(844,602,380,66),A.GOLD,true,24)
	_confirm_button.pressed.connect(_on_confirm_pressed)

func set_run_seed(value: int) -> void:
	_seed.text = str(value) if value > 0 else ""
	_validate_seed(_seed.text)

func _validate_seed(value: String) -> void:
	var invalid := value != "" and (not value.is_valid_int() or value.to_int() < 1 or not value[0] in "0123456789")
	_confirm_button.disabled = invalid
	_warning.text = "请输入 1 至 9 位正整数" if invalid else "同一种子可复现同一开局"
	_warning.add_theme_color_override("font_color", A.CORAL if invalid else A.DIM)

func _on_character_clicked(c: CharacterData) -> void:
	_selected_character = c
	for id in _buttons_by_id:
		A.style(_buttons_by_id[id], A.GOLD if id == c.id else A.LINE)
	_portrait.texture = SpriteGenerator.get_sprite("dog_"+c.id)
	_name.text = c.display_name
	_description.text = c.description
	_details.text = c.passive_description
	var weapon := _weapons.get_weapon_by_id(c.starting_weapons[0] if c.starting_weapons else "fist")
	_loadout.text = "初始 · %s      武器槽 × %d" % [weapon.display_name,c.max_weapons]
	UIEffects.scale_bounce(_portrait,0.25)

func _on_confirm_pressed() -> void:
	if _selected_character == null or _confirm_button.disabled:
		return
	character_selected.emit(_selected_character)
	GameManager.start_new_game(_selected_character,GameEnums.DangerLevel.D0,_seed.text.to_int())
	GameManager.go_to_game()
