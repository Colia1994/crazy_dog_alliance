class_name ItemDatabase
extends Node

# ItemDatabase - 内存中的武器/道具注册表。
# 在 _ready 时构建一套硬编码的默认数据，供 ShopManager 随机抽取。
# 也可通过 register_weapon/register_item 接口在外部追加。

var _weapons: Array[WeaponData] = []
var _items: Array[ItemData] = []
const Toys := preload("res://scripts/economy/toy_box.gd")
# 宝箱限定，不加入供货架和普通掉落抽取的 _items。重开同一箱复用同一件。
var _toys: Dictionary[String, ItemData] = {}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	if _weapons.is_empty():
		_build_default_weapons()
	if _items.is_empty():
		_build_default_items()


# ---------- 注册接口 ----------

func set_run_seed(value: int) -> void:
	_rng.seed = hash(["items", value])


func register_weapon(data: WeaponData) -> void:
	if data == null:
		return
	_weapons.append(data)


func register_item(data: ItemData) -> void:
	if data == null:
		return
	_items.append(data)


func get_all_weapons() -> Array[WeaponData]:
	return _weapons.duplicate()


func get_all_items() -> Array[ItemData]:
	return _items.duplicate()


# 根据武器ID查询。找不到返回 null。
func get_weapon_by_id(id: String) -> WeaponData:
	if id.is_empty():
		return null
	for w in _weapons:
		if w != null and w.id == id:
			return w
	return null


# 根据道具ID查询。找不到返回 null。
func get_item_by_id(id: String) -> ItemData:
	if id.is_empty():
		return null
	if id in Toys.IDS:
		if not _toys.has(id):
			_toys[id] = Toys.make(id)
		return _toys[id]
	for it in _items:
		if it != null and it.id == id:
			return it
	return null


# 随机选取一把武器。武器使用 tier 维度索引到 base_damage 数组。
func get_random_weapon(_tier: int = 0) -> WeaponData:
	var common := _weapons.filter(func(w): return w.owner_id.is_empty() and not w.legendary)
	if common.is_empty():
		return null
	return common[_rng.randi_range(0, common.size() - 1)]


# 随机选取指定 tier 的道具，若该 tier 没有则回退到任意 tier。
func get_random_item(tier: int = 0) -> ItemData:
	if _items.is_empty():
		return null
	var pool: Array[ItemData] = []
	for it in _items:
		if int(it.tier) == tier:
			pool.append(it)
	if pool.is_empty():
		return _items[_rng.randi_range(0, _items.size() - 1)]
	return pool[_rng.randi_range(0, pool.size() - 1)]


# ---------- 默认武器 ----------

func _build_default_weapons() -> void:
	# 近战
	_weapons.append(_make_weapon("fist", "爪击", "前爪快抓，击中前方一列敌人", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.THRUST, WeaponData.DamageScaling.MELEE_DMG,
		[8, 12, 18, 26], [0.36, 0.33, 0.30, 0.27], [50, 55, 60, 65]))
	_weapons.append(_make_weapon("knife", "匕首", "近战匕首，灵巧突刺", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.THRUST, WeaponData.DamageScaling.MELEE_DMG,
		[10, 15, 23, 34], [0.4, 0.36, 0.32, 0.28], [55, 60, 65, 70]))
	_weapons.append(_make_weapon("sword", "剑", "近战长剑，横扫多目标", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.SWEEP, WeaponData.DamageScaling.MELEE_DMG,
		[10, 15, 22, 32], [0.55, 0.5, 0.45, 0.4], [70, 75, 80, 85]))
	_weapons.append(_make_weapon("spear", "矛", "近战长矛，远距突刺", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.THRUST, WeaponData.DamageScaling.MELEE_DMG,
		[13, 19, 29, 42], [0.6, 0.55, 0.5, 0.45], [90, 95, 100, 110]))
	_weapons.append(_make_weapon("hammer", "骨头锤", "抡起大骨头，横扫并击退敌人", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.SWEEP, WeaponData.DamageScaling.MELEE_DMG,
		[18, 26, 39, 56], [0.85, 0.8, 0.75, 0.7], [60, 65, 70, 75]))
	_weapons.append(_make_weapon("circular_saw", "圆锯", "近战圆锯，横扫多目标", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.SWEEP, WeaponData.DamageScaling.MELEE_DMG,
		[9, 13, 19, 28], [0.4, 0.36, 0.32, 0.28], [55, 60, 65, 70]))

	_weapons.append(_make_weapon("twin_fang", "犬牙双刃", "前后同时突刺", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.THRUST, WeaponData.DamageScaling.MELEE_DMG,
		[8, 12, 18, 27], [0.39, 0.36, 0.32, 0.29], [61, 66, 71, 76]))
	var shield := _make_weapon("riot_shield", "护卫盾", "环形重击，强力击退", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.SWEEP, WeaponData.DamageScaling.MELEE_DMG,
		[12, 18, 27, 40], [0.77, 0.71, 0.64, 0.58], [63, 69, 75, 81])
	shield.knockback.fill(370.0)
	_weapons.append(shield)

	# 远程
	_weapons.append(_make_weapon("pistol", "网球枪", "连续发射网球，命中即停", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.RANGED_DMG,
		[7, 10, 15, 22], [0.35, 0.32, 0.28, 0.25], [180, 190, 200, 220]))
	_weapons.append(_make_weapon("revolver", "左轮", "远程左轮，单发高伤", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.RANGED_DMG,
		[13, 19, 27, 39], [0.7, 0.65, 0.6, 0.55], [200, 210, 220, 240]))
	_weapons.append(_make_weapon("smg", "冲锋枪", "远程冲锋枪，连射快攻", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.RANGED_DMG,
		[4, 6, 9, 13], [0.18, 0.16, 0.14, 0.12], [170, 180, 190, 210]))
	_weapons.append(_make_weapon("laser_gun", "激光枪", "远程激光，元素伤害", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.ELEMENTAL_DMG,
		[8, 12, 18, 26], [0.45, 0.4, 0.36, 0.32], [220, 230, 240, 260]))
	var rocket := _make_weapon("rocket_launcher", "火箭筒", "远程火箭，范围爆炸", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.AREA, WeaponData.DamageScaling.RANGED_DMG,
		[21, 32, 46, 66], [1.2, 1.1, 1.0, 0.9], [240, 250, 260, 280])
	rocket.pierce = 0
	_weapons.append(rocket)
	_weapons.append(_make_weapon("flamethrower", "火焰枪", "远程喷火，元素范围", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.AREA, WeaponData.DamageScaling.ELEMENTAL_DMG,
		[4, 6, 9, 14], [0.2, 0.18, 0.16, 0.14], [120, 130, 140, 150]))
	var crossbow := _make_weapon("crossbow", "弩", "远程弩，穿透高伤", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.RANGED_DMG,
		[15, 22, 32, 46], [0.9, 0.85, 0.8, 0.75], [260, 270, 280, 300])
	crossbow.pierce = 1
	_weapons.append(crossbow)

	var shotgun := _make_weapon("shotgun", "霰弹枪", "扇形三弹，贴身爆发", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.RANGED_DMG,
		[8, 12, 17, 25], [0.78, 0.72, 0.65, 0.58], [145, 155, 165, 180])
	# 每颗弹丸独立结算。三发全中时的属性收益接近同间隔单发武器。
	shotgun.damage_multiplier.fill(0.48)
	_weapons.append(shotgun)
	var ball := _make_weapon("rubber_ball", "弹力球", "最多弹跳两次，不重复命中", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.RANGED_DMG,
		[8, 12, 18, 26], [0.56, 0.51, 0.46, 0.41], [260, 280, 300, 320])
	ball.bounce = 2
	ball.damage_multiplier.fill(0.76)
	_weapons.append(ball)

	# 特殊
	_weapons.append(_make_weapon("wrench", "扳手", "工程武器，工程学加成", WeaponData.WeaponType.SPECIAL,
		WeaponData.AttackPattern.THRUST, WeaponData.DamageScaling.ENGINEERING,
		[9, 13, 23, 36], [0.5, 0.45, 0.4, 0.36], [70, 75, 80, 85]))
	_weapons.append(_make_weapon("torch", "火炬", "特殊火炬，元素范围", WeaponData.WeaponType.SPECIAL,
		WeaponData.AttackPattern.AREA, WeaponData.DamageScaling.ELEMENTAL_DMG,
		[8, 12, 18, 26], [0.55, 0.5, 0.45, 0.4], [80, 85, 90, 100]))
	_weapons.append(_make_weapon("frost_bell", "冰霜铃", "小怪减速30%，持续1.2秒", WeaponData.WeaponType.SPECIAL,
		WeaponData.AttackPattern.AREA, WeaponData.DamageScaling.ELEMENTAL_DMG,
		[9, 13, 19, 28], [0.79, 0.72, 0.65, 0.59], [88, 95, 102, 109]))
	_weapons.append(_make_weapon("tesla_coil", "电磁线圈", "电击近敌，最多四个目标", WeaponData.WeaponType.SPECIAL,
		WeaponData.AttackPattern.AREA, WeaponData.DamageScaling.ENGINEERING,
		[10, 15, 22, 32], [0.70, 0.64, 0.58, 0.52], [96, 102, 108, 114]))

	var rivet := _make_weapon("rivet_gun", "铆钉枪", "直线穿透，最多命中两只", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.ENGINEERING,
		[8, 12, 22, 34], [0.50, 0.46, 0.42, 0.38], [185, 195, 205, 220])
	rivet.pierce = 1
	# 保留前期穿透清怪节奏，升阶后补足单体工程学收益。
	rivet.damage_multiplier.assign([0.65, 0.65, 0.75, 0.85])
	_weapons.append(rivet)
	var drill := _make_weapon("impact_drill", "冲击钻", "近身连刺，暴击率高，击退弱", WeaponData.WeaponType.SPECIAL,
		WeaponData.AttackPattern.THRUST, WeaponData.DamageScaling.ENGINEERING,
		[5, 8, 11, 16], [0.29, 0.26, 0.24, 0.21], [54, 58, 62, 66])
	drill.damage_multiplier.fill(0.40)
	drill.crit_chance.fill(0.16)
	drill.knockback.fill(32.0)
	_weapons.append(drill)

	# 专属武器可在自己的商店继续合成，不改变其他队员的抽取范围。
	var claw := _make_weapon("snow_claw", "雪绒爪", "爪击使小怪减速30%，持续1.2秒", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.THRUST, WeaponData.DamageScaling.MELEE_DMG,
		[10, 15, 22, 32], [0.44, 0.40, 0.36, 0.32], [58, 63, 68, 73])
	claw.owner_id = "xiaoxue"
	_weapons.append(claw)

	var disc := _make_weapon("fetch_disc", "追风飞盘", "穿透一次，再弹向新目标", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.RANGED_DMG,
		[10, 15, 22, 32], [0.61, 0.56, 0.51, 0.46], [245, 265, 285, 305])
	disc.owner_id = "collie"
	disc.pierce = 1
	disc.bounce = 1
	# 飞盘穿弹救场，但面对单体不能重复命中。高阶补足远程属性收益。
	disc.damage_multiplier.assign([0.88, 0.94, 1.04, 1.12])
	_weapons.append(disc)

	var snow := _make_weapon("snowball", "奶油雪球", "雪球炸开，周围敌人受一半伤害", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.AREA, WeaponData.DamageScaling.ELEMENTAL_DMG,
		[10, 15, 22, 33], [0.63, 0.57, 0.51, 0.45], [176, 190, 205, 220])
	snow.owner_id = "samoyed"
	snow.damage_multiplier.fill(0.93)
	_weapons.append(snow)

	var bone := _make_weapon("spring_bone", "弹簧骨", "弹出骨头，击退直线上的小怪", WeaponData.WeaponType.SPECIAL,
		WeaponData.AttackPattern.THRUST, WeaponData.DamageScaling.ENGINEERING,
		[11, 16, 25, 39], [0.58, 0.53, 0.48, 0.43], [84, 89, 94, 99])
	bone.owner_id = "dachshund"
	bone.knockback.fill(220.0)
	_weapons.append(bone)

	# 天台装备。每个流派一件常规武器和一件只以 T4 出售的传说专武。
	var chain := _make_weapon("chain_leash", "甩链球", "慢速环扫，强力推开四周", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.SWEEP, WeaponData.DamageScaling.MELEE_DMG,
		[14, 22, 33, 49], [0.96, 0.88, 0.82, 0.76], [72, 77, 82, 87])
	chain.knockback.fill(240)
	_weapons.append(chain)
	var dart := _make_weapon("whistle_dart", "哨箭筒", "命中后转向另一只敌人", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.RANGED_DMG,
		[6, 9, 13, 20], [0.36, 0.33, 0.30, 0.27], [195, 210, 225, 240])
	dart.bounce = 1
	dart.damage_multiplier.fill(0.55)
	_weapons.append(dart)
	var kite := _make_weapon("ember_kite", "火尾鸢", "穿过两只敌人，沿途引爆", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.AREA, WeaponData.DamageScaling.ELEMENTAL_DMG,
		[10, 15, 22, 34], [0.74, 0.69, 0.64, 0.59], [210, 230, 250, 270])
	kite.pierce = 1
	kite.damage_multiplier.fill(0.96)
	_weapons.append(kite)
	var hook := _make_weapon("coil_hook", "磁力钩", "长距直刺，末端伤害更高", WeaponData.WeaponType.SPECIAL,
		WeaponData.AttackPattern.THRUST, WeaponData.DamageScaling.ENGINEERING,
		[10, 15, 23, 35], [0.56, 0.51, 0.47, 0.43], [98, 103, 108, 113])
	hook.knockback.fill(50)
	_weapons.append(hook)
	var moon := _make_weapon("moon_fang", "月牙刃", "环斩，半血以下增伤一半", WeaponData.WeaponType.MELEE,
		WeaponData.AttackPattern.SWEEP, WeaponData.DamageScaling.MELEE_DMG,
		[46, 46, 46, 46], [0.59, 0.59, 0.59, 0.59], [88, 88, 88, 88])
	moon.legendary = true
	moon.damage_multiplier.fill(1.20)
	_weapons.append(moon)
	var bow := _make_weapon("star_bow", "星轨弩", "穿透两次，再追击一只", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.PROJECTILE, WeaponData.DamageScaling.RANGED_DMG,
		[50, 50, 50, 50], [0.61, 0.61, 0.61, 0.61], [345, 345, 345, 345])
	bow.legendary = true
	bow.pierce = 2
	bow.bounce = 1
	bow.damage_multiplier.fill(1.42)
	_weapons.append(bow)
	var lamp := _make_weapon("storm_lantern", "雷云灯", "雷击最近六只并减速小怪", WeaponData.WeaponType.SPECIAL,
		WeaponData.AttackPattern.AREA, WeaponData.DamageScaling.ELEMENTAL_DMG,
		[42, 42, 42, 42], [0.53, 0.53, 0.53, 0.53], [127, 127, 127, 127])
	lamp.legendary = true
	lamp.damage_multiplier.fill(1.24)
	_weapons.append(lamp)
	var cannon := _make_weapon("gear_hound", "机关犬炮", "爆裂齿轮，弹跳再炸一次", WeaponData.WeaponType.RANGED,
		WeaponData.AttackPattern.AREA, WeaponData.DamageScaling.ENGINEERING,
		[46, 46, 46, 46], [0.57, 0.57, 0.57, 0.57], [288, 288, 288, 288])
	cannon.legendary = true
	cannon.bounce = 1
	cannon.damage_multiplier.fill(1.20)
	_weapons.append(cannon)

	# 按伤害属性区分枪械。保留基础伤害，收敛远程堆叠收益，包含霰弹与弹跳弹。
	for weapon in _weapons:
		if weapon.damage_scaling == WeaponData.DamageScaling.RANGED_DMG:
			for tier in weapon.damage_multiplier.size():
				weapon.damage_multiplier[tier] *= 0.90


func _make_weapon(id: String, display: String, desc: String,
		wtype: WeaponData.WeaponType, pattern: WeaponData.AttackPattern,
		scaling: WeaponData.DamageScaling, dmg: Array, cd: Array, rng: Array) -> WeaponData:
	var w := WeaponData.new()
	w.id = id
	w.display_name = display
	w.description = desc
	w.weapon_type = wtype
	w.attack_pattern = pattern
	w.damage_scaling = scaling
	var dmg_typed: Array[int] = []
	for v in dmg:
		dmg_typed.append(int(v))
	w.base_damage = dmg_typed
	var cd_typed: Array[float] = []
	for v in cd:
		cd_typed.append(float(v))
	w.attack_cooldown = cd_typed
	var rng_typed: Array[int] = []
	for v in rng:
		rng_typed.append(int(v))
	w.range_value = rng_typed
	# Fast weapons gain less flat damage per shot. Heavy hits get stronger knockback.
	var scale_factor := clampf(float(cd[0]) * 1.8, 0.35, 1.5)
	w.damage_multiplier.fill(scale_factor)
	if wtype != WeaponData.WeaponType.RANGED:
		w.knockback.fill(220.0 if id == "hammer" else 85.0)
	if id == "knife":
		w.crit_chance.fill(0.18)
	return w


# ---------- 默认道具 ----------

# 限制能互相放大收益的通用道具，给专精和混搭留出选择。
const STACK_LIMITS := {"coffee":4, "book":3, "scope":3, "leather_vest":3,
	"clover":3, "crown":2, "missile":3, "adrenaline":3,
	"wish_tag":3, "snack_tin":2, "pinwheel":3, "reel_leash":2, "paw_wax":2,
	"lucky_bell":2, "rain_cape":2, "roof_garden":2, "start_whistle":2, "spotlight":2,
	"swallow_kite":2, "rain_boots":2, "warm_snood":1, "turbo_fan":1,
	"moon_brooch":1, "rescue_harness":1}


func _build_default_items() -> void:
	# Tier 1 (6 种)
	_items.append(_make_item("fertilizer", "肥料", "收获+8，近战伤害-1", "经济",
		ItemData.ItemTier.TIER_1, 15, {"harvesting": 8, "melee_damage": -1}))
	_items.append(_make_item("coffee", "咖啡", "攻速+10%，伤害-2%", "输出",
		ItemData.ItemTier.TIER_1, 15, {"attack_speed": 10.0, "damage": -2.0}))
	_items.append(_make_item("book", "书籍", "工程学+2，元素伤害+1，幸运-1", "输出",
		ItemData.ItemTier.TIER_1, 18, {"engineering": 2, "elemental_damage": 1, "luck": -1.0}))
	_items.append(_make_item("coupon", "优惠券", "新报价 -5%，总折扣上限 50%", "经济",
		ItemData.ItemTier.TIER_1, 12, {}, ["price_reduction:5"]))
	_items.append(_make_item("bandage", "绷带", "生命恢复+1", "生存",
		ItemData.ItemTier.TIER_1, 14, {"hp_regen": 1.0}))
	_items.append(_make_item("running_shoes", "跑鞋", "移动速度+8%", "生存",
		ItemData.ItemTier.TIER_1, 16, {"speed": 8.0}))

	# Tier 2 (6 种)
	_items.append(_make_item("dangerous_bunny", "危险兔子", "每波1次免费重抽", "经济",
		ItemData.ItemTier.TIER_2, 35, {}, ["free_reroll:1"]))
	_items.append(_make_item("little_frog", "小青蛙", "收获+10，拾取范围+20", "经济",
		ItemData.ItemTier.TIER_2, 35, {"harvesting": 10}, ["pickup_radius:20"]))
	_items.append(_make_item("metal_detector", "金属探测器", "幸运+6，工程学+2，伤害-5%", "经济",
		ItemData.ItemTier.TIER_2, 38, {"luck": 6.0, "engineering": 2, "damage": -5.0}))
	_items.append(_make_item("piggy_bank", "存钱罐", "收获+15", "经济",
		ItemData.ItemTier.TIER_2, 40, {"harvesting": 15}))
	_items.append(_make_item("leather_vest", "皮甲", "护甲+2，移动速度+5%", "生存",
		ItemData.ItemTier.TIER_2, 36, {"armor": 2, "speed": 5.0}))
	_items.append(_make_item("scope", "瞄准镜", "射程+25%，暴击率+3%", "输出",
		ItemData.ItemTier.TIER_2, 36, {"range": 25, "crit_chance": 3.0}))

	# Tier 3 (4 种)
	_items.append(_make_item("adrenaline", "肾上腺素", "闪避+5%", "生存",
		ItemData.ItemTier.TIER_3, 60, {"dodge": 5.0}))
	_items.append(_make_item("clover", "三叶草", "幸运+20，闪避+6%", "经济",
		ItemData.ItemTier.TIER_3, 65, {"luck": 20.0, "dodge": 6.0}))
	_items.append(_make_item("crown", "皇冠", "幸运+30，暴击率+5%", "经济",
		ItemData.ItemTier.TIER_3, 70, {"luck": 30.0, "crit_chance": 5.0}))
	_items.append(_make_item("missile", "导弹", "工程学+3，攻速+15%", "输出",
		ItemData.ItemTier.TIER_3, 65, {"engineering": 3, "attack_speed": 15.0}))

	# Tier 4 (4 种)
	_items.append(_make_item("dog_bone", "狗骨头", "最大生命+3，恢复+2，伤害+5%，攻速+5%，速度+5%", "生存",
		ItemData.ItemTier.TIER_4, 110,
		{"max_hp": 3, "hp_regen": 2.0, "damage": 5.0, "attack_speed": 5.0, "speed": 5.0}))
	_items.append(_make_item("exoskeleton", "外骨骼", "护甲+3，暴击率+5%，工程学+5，速度+5%", "生存",
		ItemData.ItemTier.TIER_4, 110,
		{"armor": 3, "crit_chance": 5.0, "engineering": 5, "speed": 5.0}))
	_items.append(_make_item("focus", "专注", "伤害+30%", "输出",
		ItemData.ItemTier.TIER_4, 100, {"damage": 30.0}))
	_items.append(_make_item("bloody_hand", "血手", "生命窃取+10%，伤害+5%", "生存",
		ItemData.ItemTier.TIER_4, 100, {"life_steal": 10.0, "damage": 5.0}))

	# 同系武器配对加成取决于实时装备。
	_add_build_item("hand_wrap", "拳带", "近战伤害+1",
		WeaponData.DamageScaling.MELEE_DMG, ItemData.ItemTier.TIER_1, {"melee_damage": 1})
	_add_build_item("iron_bracer", "铁护腕", "近战+2，护甲+1，移速-3%",
		WeaponData.DamageScaling.MELEE_DMG, ItemData.ItemTier.TIER_2,
		{"melee_damage": 2, "armor": 1, "speed": -3})
	_add_build_item("wolf_medal", "狼牙勋章", "最大生命+1，吸血+2%",
		WeaponData.DamageScaling.MELEE_DMG, ItemData.ItemTier.TIER_3,
		{"max_hp": 1, "life_steal": 2}, {GameEnums.Attribute.ATTACK_SPEED: 8.0})

	_add_build_item("tracer_round", "曳光弹", "远程伤害+1",
		WeaponData.DamageScaling.RANGED_DMG, ItemData.ItemTier.TIER_1, {"ranged_damage": 1})
	_add_build_item("drum_mag", "快装弹鼓", "远程+2，攻速+5%，射程-10%",
		WeaponData.DamageScaling.RANGED_DMG, ItemData.ItemTier.TIER_2,
		{"ranged_damage": 2, "attack_speed": 5, "range": -10})
	_add_build_item("hawk_lens", "鹰眼镜片", "射程+10%，暴击+5%",
		WeaponData.DamageScaling.RANGED_DMG, ItemData.ItemTier.TIER_3,
		{"range": 10, "crit_chance": 5}, {GameEnums.Attribute.RANGED_DAMAGE: 3.0})

	_add_build_item("ember_flask", "火种瓶", "元素伤害+1",
		WeaponData.DamageScaling.ELEMENTAL_DMG, ItemData.ItemTier.TIER_1, {"elemental_damage": 1})
	_add_build_item("frost_prism", "冰棱晶", "元素+2，射程+10%，幸运-4",
		WeaponData.DamageScaling.ELEMENTAL_DMG, ItemData.ItemTier.TIER_2,
		{"elemental_damage": 2, "range": 10, "luck": -4})
	_add_build_item("aurora_lamp", "极光灯", "元素+2，移速+6%",
		WeaponData.DamageScaling.ELEMENTAL_DMG, ItemData.ItemTier.TIER_3,
		{"elemental_damage": 2, "speed": 6}, {GameEnums.Attribute.DODGE: 6.0})

	_add_build_item("brass_gear", "黄铜齿轮", "工程学+1",
		WeaponData.DamageScaling.ENGINEERING, ItemData.ItemTier.TIER_1, {"engineering": 1})
	_add_build_item("pocket_dynamo", "手摇电机", "工程+2，回复+1，移速-2%",
		WeaponData.DamageScaling.ENGINEERING, ItemData.ItemTier.TIER_2,
		{"engineering": 2, "hp_regen": 1, "speed": -2})
	_add_build_item("flux_core", "磁通核心", "工程+3，射程+5%",
		WeaponData.DamageScaling.ENGINEERING, ItemData.ItemTier.TIER_3,
		{"engineering": 3, "range": 5}, {GameEnums.Attribute.ARMOR: 2.0})

	_add_rooftop_items()


func _add_rooftop_items() -> void:
	# 前期可以逐步攒幸运。更快凑到门槛的路线会牺牲移速或收获。
	_items.append(_make_item("wish_tag", "祈愿牌", "幸运+7，移速-2%", "经济",
		ItemData.ItemTier.TIER_1, 15, {"luck":7, "speed":-2}))
	_items.append(_make_item("snack_tin", "肉干罐", "生命+2，移速-2%", "生存",
		ItemData.ItemTier.TIER_1, 17, {"max_hp":2, "speed":-2}))
	_items.append(_make_item("pinwheel", "纸风车", "攻速+7%，射程-5%", "输出",
		ItemData.ItemTier.TIER_1, 14, {"attack_speed":7, "range":-5}))
	_items.append(_make_item("reel_leash", "伸缩绳", "幸运+5，拾取范围+12", "经济",
		ItemData.ItemTier.TIER_1, 18, {"luck":5}, ["pickup_radius:12"]))
	_items.append(_make_item("paw_wax", "防滑爪蜡", "闪避+2%，移速+2%", "生存",
		ItemData.ItemTier.TIER_1, 18, {"dodge":2, "speed":2}))

	_items.append(_make_item("lucky_bell", "招福铃", "幸运+13，收获-3", "经济",
		ItemData.ItemTier.TIER_2, 32, {"luck":13, "harvesting":-3}))
	_items.append(_make_item("rain_cape", "巡夜雨披", "护甲+2，攻速-4%", "生存",
		ItemData.ItemTier.TIER_2, 28, {"armor":2, "attack_speed":-4}))
	_items.append(_make_item("roof_garden", "菜苗箱", "收获+10，回复+1", "经济",
		ItemData.ItemTier.TIER_2, 39, {"harvesting":10, "hp_regen":1}))
	_items.append(_make_item("start_whistle", "发令哨", "伤害+9%，幸运-5", "输出",
		ItemData.ItemTier.TIER_2, 35, {"damage":9, "luck":-5}))
	_items.append(_make_item("spotlight", "探照灯", "射程+15%，暴击+4%，移速-3%", "输出",
		ItemData.ItemTier.TIER_2, 34, {"range":15, "crit_chance":4, "speed":-3}))

	_items.append(_make_item("swallow_kite", "燕子风筝", "幸运+20，移速+5%，护甲-1", "经济",
		ItemData.ItemTier.TIER_3, 56, {"luck":20, "speed":5, "armor":-1}))
	_items.append(_make_item("rain_boots", "踏水靴", "闪避+5%，移速+8%，攻速-4%", "生存",
		ItemData.ItemTier.TIER_3, 61, {"dodge":5, "speed":8, "attack_speed":-4}))
	_items.append(_make_item("warm_snood", "暖风围脖", "生命+4，回复+2，移速-3%", "生存",
		ItemData.ItemTier.TIER_3, 64, {"max_hp":4, "hp_regen":2, "speed":-3}))
	_items.append(_make_item("turbo_fan", "涡轮风扇", "攻速+20%，护甲-1", "输出",
		ItemData.ItemTier.TIER_3, 62, {"attack_speed":20, "armor":-1}))

	_items.append(_make_item("moon_brooch", "月牙胸针", "幸运+25，伤害+14%，暴击+5%", "输出",
		ItemData.ItemTier.TIER_4, 109, {"luck":25, "damage":14, "crit_chance":5}))
	_items.append(_make_item("rescue_harness", "救援背带", "生命+6，护甲+2，回复+2", "生存",
		ItemData.ItemTier.TIER_4, 110, {"max_hp":6, "armor":2, "hp_regen":2}))

	# 每系一件有代价的低阶装备，一件两把同系武器能激活的稀有装备。
	_add_build_item("tug_ring", "拔河绳结", "近战+1，移速+3%，射程-5%",
		WeaponData.DamageScaling.MELEE_DMG, ItemData.ItemTier.TIER_1,
		{"melee_damage":1, "speed":3, "range":-5})
	_add_build_item("paw_spikes", "爪钉", "近战+1，护甲+1",
		WeaponData.DamageScaling.MELEE_DMG, ItemData.ItemTier.TIER_2,
		{"melee_damage":1, "armor":1}, {GameEnums.Attribute.MELEE_DAMAGE:1.0})
	_add_build_item("pigeon_feather", "信鸽飞羽", "远程+1，幸运+4，攻速-4%",
		WeaponData.DamageScaling.RANGED_DMG, ItemData.ItemTier.TIER_1,
		{"ranged_damage":1, "luck":4, "attack_speed":-4})
	_add_build_item("wind_sock", "测风袋", "攻速+5%，暴击+2%",
		WeaponData.DamageScaling.RANGED_DMG, ItemData.ItemTier.TIER_2,
		{"attack_speed":5, "crit_chance":2}, {GameEnums.Attribute.RANGE:12.0})
	_add_build_item("dew_drop", "晨露珠", "元素+1，幸运+4，移速-2%",
		WeaponData.DamageScaling.ELEMENTAL_DMG, ItemData.ItemTier.TIER_1,
		{"elemental_damage":1, "luck":4, "speed":-2})
	_add_build_item("static_pin", "闪电发卡", "元素+1，幸运+8",
		WeaponData.DamageScaling.ELEMENTAL_DMG, ItemData.ItemTier.TIER_2,
		{"elemental_damage":1, "luck":8}, {GameEnums.Attribute.ATTACK_SPEED:6.0})
	_add_build_item("copper_wire", "铜线圈", "工程+1，射程+5%，伤害-2%",
		WeaponData.DamageScaling.ENGINEERING, ItemData.ItemTier.TIER_1,
		{"engineering":1, "range":5, "damage":-2})
	_add_build_item("roof_solar", "太阳能板", "收获+5，工程+1",
		WeaponData.DamageScaling.ENGINEERING, ItemData.ItemTier.TIER_2,
		{"harvesting":5, "engineering":1}, {GameEnums.Attribute.ENGINEERING:1.0})


func _add_build_item(id: String, display: String, desc: String,
		affinity: WeaponData.DamageScaling, tier: ItemData.ItemTier,
		bonuses: Dictionary, pair_bonus: Dictionary = {}) -> void:
	var it := _make_item(id, display, desc, BuildRules.NAMES[affinity], tier, [16, 36, 65][tier], bonuses)
	it.affinity = affinity
	# 通用描述用于背包和宝箱，触发间隔由商店根据当前搭配补充。
	if id == ItemData.STRIKERS[affinity]:
		it.description += "，连击" + ItemData.STRIKE_NAMES[affinity]
	elif id == ItemData.ASSISTS[affinity]:
		it.description += "，" + it.strike_hint()
	it.pair_bonus = pair_bonus
	it.max_stack = 1 if not pair_bonus.is_empty() else 2
	_items.append(it)


func _make_item(id: String, display: String, desc: String, category: String,
		tier: ItemData.ItemTier, price: int,
		bonuses: Dictionary, item_tags: Array = []) -> ItemData:
	var it := ItemData.new()
	it.id = id
	it.display_name = display
	it.description = desc
	it.category = category
	it.tier = tier
	it.base_price = price
	it.max_stack = STACK_LIMITS.get(id, -1)
	it.max_hp_bonus = int(bonuses.get("max_hp", 0))
	it.hp_regen_bonus = float(bonuses.get("hp_regen", 0.0))
	it.life_steal_bonus = float(bonuses.get("life_steal", 0.0))
	it.damage_bonus = float(bonuses.get("damage", 0.0))
	it.melee_damage_bonus = int(bonuses.get("melee_damage", 0))
	it.ranged_damage_bonus = int(bonuses.get("ranged_damage", 0))
	it.elemental_damage_bonus = int(bonuses.get("elemental_damage", 0))
	it.attack_speed_bonus = float(bonuses.get("attack_speed", 0.0))
	it.crit_chance_bonus = float(bonuses.get("crit_chance", 0.0))
	it.engineering_bonus = int(bonuses.get("engineering", 0))
	it.range_bonus = int(bonuses.get("range", 0))
	it.armor_bonus = int(bonuses.get("armor", 0))
	it.dodge_bonus = float(bonuses.get("dodge", 0.0))
	it.speed_bonus = float(bonuses.get("speed", 0.0))
	it.luck_bonus = float(bonuses.get("luck", 0.0))
	it.harvesting_bonus = int(bonuses.get("harvesting", 0))
	var tag_arr: Array[String] = []
	for t in item_tags:
		tag_arr.append(String(t))
	it.tags = tag_arr
	return it
