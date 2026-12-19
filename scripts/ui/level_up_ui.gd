extends Control

const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")
signal upgrade_chosen(index: int)

# Each upgrade changes one attribute. Use the same enum as AttributeSystem.
const ICONS := ["item_dog_bone", "item_bandage", "item_bloody_hand", "item_focus",
	"icon_fist", "icon_pistol", "icon_torch", "item_coffee", "icon_knife", "icon_wrench",
	"item_scope", "item_leather_vest", "item_little_frog", "item_running_shoes", "item_clover", "item_piggy_bank"]
const PERCENT := ["life_steal","damage","attack_speed","crit_chance","range","dodge","speed"]
var _option_buttons: Array[Button] = []
var _level_label: Label
var _choosing := false

func _ready() -> void:
	visible = false
	_build_ui()

func _build_ui() -> void:
	var veil := ColorRect.new()
	veil.color = Color("100d21f2")
	A.place(self,veil,Rect2(Vector2.ZERO,Vector2(1280,720)))
	_level_label = A.label(self,"",Rect2(0,110,1280,70),42,A.GOLD,HORIZONTAL_ALIGNMENT_CENTER,true)
	A.label(self,"选择一项强化",Rect2(0,186,1280,38),20,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 4:
		var btn := A.button(self,"",Rect2(88+281*i,274,261,292))
		_option_buttons.append(btn)
		btn.pressed.connect(_on_pick.bind(i))
		A.label(btn,"",Rect2(0,23,261,30),16,A.DIM,HORIZONTAL_ALIGNMENT_CENTER)
		A.icon(btn,null,Rect2(88,58,84,84))
		A.label(btn,"",Rect2(0,142,261,52),23,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
		A.label(btn,"",Rect2(0,211,261,42),19,A.MINT,HORIZONTAL_ALIGNMENT_CENTER)
	A.label(self,"按 1 – 4 或点击卡片选择",Rect2(0,604,1280,36),16,A.DIM,HORIZONTAL_ALIGNMENT_CENTER)

func show_options(level: int, options: Array, attrs: AttributeSystem) -> void:
	_choosing = false
	_level_label.text = "等级提升   /   LV. %02d" % level
	for i in _option_buttons.size():
		var btn := _option_buttons[i]
		var u: UpgradeData = options[i]
		var tint: Color = A.TIERS[u.tier]
		var key := u.id.rsplit("_t",true,1)[0]
		var attr: int = GameEnums.Attribute[key.to_upper()]
		var before := attrs.get_attribute(attr)
		var after := before + float(u.get(key + "_change"))
		after = minf(after,AttributeSystem.ATTRIBUTE_CAPS.get(attr,INF))
		var suffix := "%" if key in PERCENT else ""
		A.style(btn,tint)
		btn.get_child(0).text = "%02d     /     T%d" % [i+1,u.tier+1]
		btn.get_child(1).texture = SpriteGenerator.get_sprite(ICONS[attr])
		btn.get_child(2).text = u.display_name
		btn.get_child(3).text = "%d%s    →    %d%s" % [before,suffix,after,suffix] if after > before else "已达上限"
		UIEffects.fade_in(btn,0.12,0.03*i)
	visible = true

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode <= KEY_4:
		get_viewport().set_input_as_handled()
		_on_pick(event.keycode - KEY_1)

func _on_pick(index: int) -> void:
	if _choosing or not visible: return
	_choosing = true
	UIEffects.flash_white(_option_buttons[index],0.12)
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.14)
	tw.tween_callback(func():
		visible = false
		upgrade_chosen.emit(index))
