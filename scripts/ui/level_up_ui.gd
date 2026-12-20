extends Control

const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")
signal upgrade_chosen(index: int)
signal reroll_requested

# Each upgrade changes one attribute. Use the same enum as AttributeSystem.
const ICONS := ["item_dog_bone", "item_bandage", "item_bloody_hand", "item_focus",
	"icon_fist", "icon_pistol", "icon_torch", "item_coffee", "icon_knife", "icon_wrench",
	"item_scope", "item_leather_vest", "item_little_frog", "item_running_shoes", "item_clover", "item_piggy_bank"]
const PERCENT := ["life_steal","damage","attack_speed","crit_chance","range","dodge","speed"]
const FAMILIES := ["近战", "远程", "元素", "工程"]
const TIPS := {
	"max_hp": "提升生命上限",
	"hp_regen": "每 5 秒回复对应生命",
	"life_steal": "命中有概率回复 1 点生命",
	"damage": "提高所有武器的伤害",
	"attack_speed": "缩短所有武器的攻击间隔",
	"crit_chance": "提高所有武器的暴击率",
	"range": "扩大攻击距离",
	"armor": "减少每次受到的伤害",
	"dodge": "有概率完全避开伤害",
	"speed": "移速提升，更易躲避预警",
	"luck": "提高商店与升级的品质",
	"harvesting": "波末获得额外材料",
}
var _option_buttons: Array[Button] = []
var _level_label: Label
var _loadout: Label
var _reroll_button: Button
var _choosing := false

func _ready() -> void:
	visible = false
	_build_ui()

func _build_ui() -> void:
	var veil := ColorRect.new()
	veil.color = Color("100d21f2")
	A.place(self,veil,Rect2(Vector2.ZERO,Vector2(1280,720)))
	_level_label = A.label(self,"",Rect2(0,61,1280,70),42,A.GOLD,HORIZONTAL_ALIGNMENT_CENTER,true)
	_loadout = A.label(self,"",Rect2(0,139,1280,38),19,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 4:
		var btn := A.button(self,"",Rect2(64+293*i,207,273,318))
		_option_buttons.append(btn)
		btn.pressed.connect(_on_pick.bind(i))
		A.label(btn,str(i+1),Rect2(16,14,32,32),17,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
		A.icon(btn,null,Rect2(94,46,85,85))
		A.label(btn,"",Rect2(0,140,273,46),23,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
		A.label(btn,"",Rect2(0,188,273,38),20,A.MINT,HORIZONTAL_ALIGNMENT_CENTER)
		A.label(btn,"",Rect2(178,14,75,32),17,A.DIM,HORIZONTAL_ALIGNMENT_RIGHT)
		A.label(btn,"",Rect2(10,252,253,40),16,A.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	_reroll_button = A.button(self,"",Rect2(484,565,312,54),A.GOLD,true,19)
	_reroll_button.pressed.connect(_on_reroll)
	A.label(self,"按 1 – 4 或点击卡片选择    /    每级可换一次，保留各卡品质",Rect2(0,634,1280,36),16,A.DIM,HORIZONTAL_ALIGNMENT_CENTER)

func show_options(level: int, options: Array, attrs: AttributeSystem, weapons: WeaponManager = null,
		can_reroll: bool = false) -> void:
	_choosing = false
	_level_label.text = "等级提升   /   LV. %02d" % level
	_reroll_button.disabled = not can_reroll
	_reroll_button.text = "R    免费换一组" if can_reroll else "本级已换组"
	var counts := [0, 0, 0, 0]
	if weapons != null:
		for slot in weapons.weapons:
			counts[slot.data.damage_scaling] += 1
	var active := PackedStringArray()
	for i in counts.size():
		if counts[i] > 0:
			active.append("%s × %d" % [FAMILIES[i], counts[i]])
	_loadout.text = "选择一项强化" if active.is_empty() else "当前装备      " + "     ·     ".join(active)
	for i in _option_buttons.size():
		var btn := _option_buttons[i]
		var u: UpgradeData = options[i]
		var tint: Color = A.TIERS[u.tier]
		var key := u.id.rsplit("_t",true,1)[0]
		var attr: int = GameEnums.Attribute[key.to_upper()]
		var before := attrs.get_attribute(attr)
		var after := before + float(u.get(key + "_change"))
		var cap := LevelUpManager.cap_for(attr)
		after = minf(after,cap)
		var suffix := "%" if key in PERCENT else ""
		A.style(btn,tint)
		btn.get_child(0).add_theme_stylebox_override("normal",A.box(A.INK,A.LINE,1))
		btn.get_child(1).texture = SpriteGenerator.get_sprite(ICONS[attr])
		btn.get_child(2).text = u.display_name
		btn.get_child(3).text = "%d%s   →   %d%s" % [before,suffix,after,suffix]
		if after == cap:
			btn.get_child(3).text += "  上限"
		btn.get_child(4).text = "T%d" % [u.tier+1]
		btn.get_child(4).add_theme_color_override("font_color", tint)
		var tip: Label = btn.get_child(5)
		var family := LevelUpManager.SCALING_KEYS.find(key)
		var matches: bool = family >= 0 and counts[family] > 0
		if family >= 0:
			tip.text = "强化已装备的 %d 把武器" % counts[family] if matches else "尚未装备%s武器" % FAMILIES[family]
		else:
			tip.text = TIPS[key]
		tip.add_theme_color_override("font_color", A.MINT if matches else A.DIM)
		tip.add_theme_stylebox_override("normal",A.box(Color("203e47") if matches else A.INK, A.LINE, 0))
		UIEffects.fade_in(btn,0.12,0.03*i)
	visible = true

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.pressed or event.echo:
		return
	if event.keycode == KEY_R:
		get_viewport().set_input_as_handled()
		_on_reroll()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
		get_viewport().set_input_as_handled()
		_on_pick(event.keycode - KEY_1)

func _on_reroll() -> void:
	if _choosing or not visible or _reroll_button.disabled:
		return
	_reroll_button.disabled = true
	reroll_requested.emit()

func _on_pick(index: int) -> void:
	if _choosing or not visible: return
	_choosing = true
	_reroll_button.disabled = true
	UIEffects.flash_white(_option_buttons[index],0.12)
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.14)
	tw.tween_callback(func():
		visible = false
		upgrade_chosen.emit(index))
