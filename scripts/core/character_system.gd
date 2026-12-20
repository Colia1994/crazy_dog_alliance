class_name CharacterSystem
extends Node

# CharacterSystem - 狗狗角色注册表与被动管理。
# - 在 _ready 中创建狗狗角色(纯代码硬编码，不依赖 .tres)
# - 提供查询接口供菜单 / game_scene 使用
# - 角色独有的"动态被动"(每持不同武器加速等) 由 game_scene 在
#   运行时根据这里暴露的标签/字段执行，CharacterSystem 自身只持有静态数据。

const UNIQUE_WEAPON_SPEED := 20.0
const SOURCE_PREFIX: String = "character_passive:"

# 毛毛的 -25% 价格折扣由 game_scene 通过此常量识别。
const PRICE_DISCOUNT_TAG: String = "price_discount_25"

var _characters: Array[CharacterData] = []
var _by_id: Dictionary = {}


func _ready() -> void:
	if _characters.is_empty():
		_build_default_characters()


# ---------- 公共接口 ----------

func get_all_characters() -> Array[CharacterData]:
	return _characters.duplicate()


func get_unlocked_characters() -> Array[CharacterData]:
	var result: Array[CharacterData] = []
	var manager := get_node("/root/GameManager")
	for c in _characters:
		if manager.is_unlocked(c):
			result.append(c)
	return result


func get_character_by_id(id: String) -> CharacterData:
	return _by_id.get(id, null)


# ---------- 默认角色构建 ----------

func _build_default_characters() -> void:
	_register(_make_dahuang())
	_register(_make_chaichai())
	_register(_make_tanke())
	_register(_make_shandian())
	_register(_make_doudou())
	_register(_make_ajin())
	_register(_make_juanjuan())
	_register(_make_wangcai())
	_register(_make_tiechui())
	_register(_make_maomao())
	_register(_make_heifeng())
	_register(_make_schnauzer())
	_register(_make_xiaoxue())
	_register(_make_collie())
	_register(_make_samoyed())
	_register(_make_dachshund())


func _register(c: CharacterData) -> void:
	if c == null:
		return
	if not c.unlock_after.is_empty():
		c.unlock_condition = "用%s通关" % _by_id[c.unlock_after].display_name
	_characters.append(c)
	_by_id[c.id] = c


# ---------- 单个角色配置 ----------

func _make_dahuang() -> CharacterData:
	var c := CharacterData.new()
	c.id = "well_rounded"
	c.display_name = "大黄"
	c.description = "中华田园犬，均衡型万金油"
	c.max_hp_bonus = 5
	c.speed_bonus = 5.0
	c.harvesting_bonus = 8
	c.unlocked_by_default = true
	c.passive_description = "+5 最大生命，+5% 移动速度，+8 收获"
	return c


func _make_chaichai() -> CharacterData:
	var c := CharacterData.new()
	c.id = "apprentice"
	c.display_name = "拆拆"
	c.description = "哈士奇，近战狂战，升级成长更强"
	c.unlocked_by_default = true
	# 标签由 game_scene 监听 LevelUpManager.upgrade_selected 处理。
	c.passive_description = "每级近战 +1，偶数级额外获得\n远程和元素各 +1"
	c.restriction_description = "偶数级最大生命 -1（最低 6）"
	return c


func _make_tanke() -> CharacterData:
	var c := CharacterData.new()
	c.id = "brawler"
	c.display_name = "坦克"
	c.description = "斗牛犬，近战肉盾，禁用远程"
	c.attack_speed_bonus = 35.0
	c.armor_bonus = 3
	c.range_bonus = -15
	c.ranged_damage_bonus = -50
	c.starting_weapons = ["fist"] as Array[String]
	c.banned_weapon_types = ["RANGED"] as Array[String]
	c.unlocked_by_default = true
	c.passive_description = "+35% 攻速，+3 护甲"
	c.restriction_description = "-15% 射程，禁用远程"
	return c


func _make_shandian() -> CharacterData:
	var c := CharacterData.new()
	c.id = "one_armed"
	c.display_name = "闪电"
	c.description = "灵缇犬，极速独狼，只带一把武器"
	c.attack_speed_bonus = 160.0
	c.damage_bonus = 80.0
	c.max_weapons = 1
	c.unlocked_by_default = true
	c.passive_description = "+160% 攻击速度，+80% 伤害"
	c.restriction_description = "最多 1 把武器"
	return c


func _make_doudou() -> CharacterData:
	var c := CharacterData.new()
	c.id = "gladiator"
	c.display_name = "豆豆"
	c.description = "吉娃娃，持不同武器越多越快，禁用远程"
	c.attack_speed_bonus = -25.0
	c.banned_weapon_types = ["RANGED"] as Array[String]
	c.unlocked_by_default = true
	c.passive_description = "每种不同武器 +20% 攻速"
	c.restriction_description = "-25% 基础攻速，禁用远程"
	return c


func _make_ajin() -> CharacterData:
	var c := CharacterData.new()
	c.id = "ranger"
	c.display_name = "阿金"
	c.description = "金毛，远程专精暖男，禁用近战"
	c.range_bonus = 50
	c.damage_bonus = 10.0
	c.max_hp_bonus = -4
	c.starting_weapons = ["pistol"] as Array[String]
	c.banned_weapon_types = ["MELEE"] as Array[String]
	c.unlocked_by_default = true
	c.passive_description = "+50% 射程，+10% 伤害"
	c.restriction_description = "-4 最大生命，禁用近战"
	return c


func _make_juanjuan() -> CharacterData:
	var c := CharacterData.new()
	c.id = "hunter"
	c.display_name = "卷卷"
	c.description = "贵宾犬，超远射程法师，收获低"
	c.starting_weapons = ["laser_gun"] as Array[String]
	c.range_bonus = 80
	c.harvesting_bonus = -100
	c.unlocked_by_default = true
	c.passive_description = "+80% 射程"
	c.restriction_description = "-100 收获"
	return c


func _make_wangcai() -> CharacterData:
	var c := CharacterData.new()
	c.id = "mage"
	c.display_name = "旺财"
	c.description = "柯基，元素专精，擅长范围战斗"
	c.starting_weapons = ["torch"] as Array[String]
	c.elemental_damage_bonus = 6
	c.melee_damage_bonus = -5
	c.ranged_damage_bonus = -5
	c.unlocked_by_default = true
	c.passive_description = "+6 元素伤害"
	c.restriction_description = "近战和远程伤害各 -5"
	return c


func _make_tiechui() -> CharacterData:
	var c := CharacterData.new()
	c.id = "engineer"
	c.display_name = "铁锤"
	c.description = "罗威纳，擅长工程武器"
	c.engineering_bonus = 5
	c.starting_weapons = ["wrench"] as Array[String]
	c.unlocked_by_default = true
	c.passive_description = "+5 工程学"
	return c


func _make_maomao() -> CharacterData:
	var c := CharacterData.new()
	c.id = "entrepreneur"
	c.display_name = "毛毛"
	c.description = "萨摩耶，幸运星，商店打折+收获高"
	c.harvesting_bonus = 15
	c.banned_weapon_types = [PRICE_DISCOUNT_TAG] as Array[String]  # 复用字段做标签
	c.unlocked_by_default = true
	c.passive_description = "-25% 商店价格，+15 收获"
	return c


func _make_heifeng() -> CharacterData:
	var c := CharacterData.new()
	c.id = "chunky"
	c.display_name = "黑风"
	c.description = "德牧，全能精英犬，血厚但无法吸血"
	c.max_hp_bonus = 8
	c.life_steal_bonus = -100.0
	c.unlocked_by_default = true
	c.passive_description = "+8 最大生命"
	c.restriction_description = "-100% 生命窃取"
	return c


func _make_schnauzer() -> CharacterData:
	var c := CharacterData.new()
	c.id = "schnauzer"
	c.display_name = "胡椒"
	c.description = "雪纳瑞，靠鼻子搜材料，靠左轮打暴击"
	c.starting_weapons = ["revolver"] as Array[String]
	c.crit_chance_bonus = 12.0
	c.pickup_radius_bonus = 60
	c.max_hp_bonus = -2
	c.unlocked_by_default = true
	c.passive_description = "拾取半径 +60，暴击率 +12%"
	c.restriction_description = "最大生命 -2"
	return c


func _make_xiaoxue() -> CharacterData:
	var c := CharacterData.new()
	c.id = "xiaoxue"
	c.display_name = "小雪"
	c.description = "雪纳瑞，踩着碎冰贴身追击"
	c.unlock_after = "schnauzer"
	c.starting_weapons = ["snow_claw"]
	c.pickup_radius_bonus = 30
	c.melee_damage_bonus = 3
	c.crit_chance_bonus = 6
	c.max_hp_bonus = -1
	c.passive_description = "近战 +3，暴击率 +6%，拾取半径 +30"
	c.restriction_description = "最大生命 -1"
	return c


func _make_collie() -> CharacterData:
	var c := CharacterData.new()
	c.id = "collie"
	c.display_name = "追风"
	c.description = "边境牧羊犬，边跑边追飞盘"
	c.unlock_after = "ranger"
	c.starting_weapons = ["fetch_disc"]
	c.range_bonus = 25
	c.speed_bonus = 8
	c.ranged_damage_bonus = 3
	c.max_hp_bonus = -2
	c.passive_description = "远程 +3，射程 +25%，移速 +8%"
	c.restriction_description = "最大生命 -2"
	return c


func _make_samoyed() -> CharacterData:
	var c := CharacterData.new()
	c.id = "samoyed"
	c.display_name = "奶糖"
	c.description = "萨摩耶，用雪球打散成群的小怪"
	c.unlock_after = "mage"
	c.starting_weapons = ["snowball"]
	c.elemental_damage_bonus = 4
	c.max_hp_bonus = 3
	c.speed_bonus = -5
	c.passive_description = "元素伤害 +4，最大生命 +3"
	c.restriction_description = "移速 -5%"
	return c


func _make_dachshund() -> CharacterData:
	var c := CharacterData.new()
	c.id = "dachshund"
	c.display_name = "豆卷"
	c.description = "腊肠犬，靠弹簧骨击退靠近的小怪"
	c.unlock_after = "engineer"
	c.starting_weapons = ["spring_bone"]
	c.engineering_bonus = 3
	c.armor_bonus = 2
	c.speed_bonus = -4
	c.passive_description = "工程学 +3，护甲 +2"
	c.restriction_description = "移速 -4%"
	return c
