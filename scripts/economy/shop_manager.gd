class_name ShopManager
extends Node

# ShopManager - 管理 4 个商店槽位的内容生成、品质抽取、价格、reroll 与锁定。
# 依赖:
#  - ItemDatabase 提供武器/道具池(由外部注入或子节点)
#  - AttributeSystem 提供 Luck 值(由外部注入)

signal shop_generated()
signal item_purchased(slot_index: int)
signal shop_rerolled()


# ---------- 内嵌槽位结构 ----------

class ShopSlot:
	var item_data: Resource = null  # WeaponData 或 ItemData
	var item_tier: int = 0  # 武器 tier(0-3)；道具直接使用 ItemData.tier
	var price: int = 0
	var is_locked: bool = false
	var is_weapon: bool = false


const SLOT_COUNT: int = 4

@export var item_database: ItemDatabase = null
@export var attribute_system: AttributeSystem = null

var _slots: Array[ShopSlot] = []
var _reroll_count: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in SLOT_COUNT:
		_slots.append(ShopSlot.new())


# ---------- 公共接口 ----------

# 生成新一波商店内容(进入商店时调用)。会清空锁定状态并重置 reroll 计数。
func generate_shop(wave: int, luck: float, price_multiplier: float = 1.0) -> void:
	_reroll_count = 0
	for s in _slots:
		s.is_locked = false
	_fill_slots(wave, luck, price_multiplier, false)
	shop_generated.emit()


# 重新抽取(保留锁定槽位)。返回此次 reroll 实际花费的材料数。
# 调用方负责检查 EconomyManager 余额并扣费——本方法只返回应付价格。
func reroll(wave: int, luck: float, price_multiplier: float = 1.0) -> int:
	var cost: int = get_reroll_cost(wave)
	_fill_slots(wave, luck, price_multiplier, true)
	_reroll_count += 1
	shop_rerolled.emit()
	return cost


# 翻转指定槽位的锁定状态。
func lock_slot(index: int) -> void:
	if index < 0 or index >= _slots.size():
		return
	_slots[index].is_locked = not _slots[index].is_locked


# 购买物品。返回字典: { success, item, is_weapon, tier, price }。
# 购买后清空该槽位(置 null)，但不影响其它槽位与 reroll 计数。
func purchase_slot(index: int) -> Dictionary:
	var result := {
		"success": false,
		"item": null,
		"is_weapon": false,
		"tier": 0,
		"price": 0,
	}
	if index < 0 or index >= _slots.size():
		return result
	var slot: ShopSlot = _slots[index]
	if slot.item_data == null:
		return result
	result.success = true
	result.item = slot.item_data
	result.is_weapon = slot.is_weapon
	result.tier = slot.item_tier
	result.price = slot.price
	# 清空槽位
	slot.item_data = null
	slot.is_locked = false
	slot.price = 0
	slot.is_weapon = false
	slot.item_tier = 0
	item_purchased.emit(index)
	return result


# 当前 reroll 价格。设计公式:
# floor(wave*0.75) + floor(wave*0.4) + reroll_count * floor(wave*0.4)，最小 1。
func get_reroll_cost(wave: int) -> int:
	var w: int = max(1, wave)
	var base: int = int(floor(w * 0.75)) + int(floor(w * 0.4))
	var add: int = _reroll_count * int(floor(w * 0.4))
	return max(1, base + add)


func get_slots() -> Array:
	return _slots.duplicate()


func get_slot(index: int) -> ShopSlot:
	if index < 0 or index >= _slots.size():
		return null
	return _slots[index]


func get_reroll_count() -> int:
	return _reroll_count


# 卖出价格 = 武器基础价格 × 50%（取整）。基础价格按 Tier: T1=15, T2=30, T3=50, T4=80。
func get_sell_price(weapon_data: WeaponData, tier: int) -> int:
	if weapon_data == null:
		return 0
	var base_prices: Array[int] = [15, 30, 50, 80]
	var t: int = clampi(tier, 0, 3)
	return int(floor(float(base_prices[t]) * 0.5))


# 评估购买武器的可行性与是否触发自动合成。
# 返回 { can_buy: bool, will_merge: bool, merge_target_index: int, reason: String }。
func can_purchase_weapon(weapon_data: WeaponData, tier: int, weapon_manager: WeaponManager) -> Dictionary:
	var result := {
		"can_buy": true,
		"will_merge": false,
		"merge_target_index": -1,
		"reason": "",
	}
	if weapon_data == null or weapon_manager == null:
		result.can_buy = false
		result.reason = "无效武器"
		return result
	# 优先尝试合成: 同 ID + 同 Tier 且 Tier < 3。
	for i in range(weapon_manager.weapons.size()):
		var slot = weapon_manager.weapons[i]
		if slot == null or slot.data == null:
			continue
		if slot.data.id == weapon_data.id and int(slot.tier) == int(tier) and int(tier) < 3:
			result.will_merge = true
			result.merge_target_index = i
			return result
	# 无法合成时检查武器槽。
	if weapon_manager.get_weapon_count() >= weapon_manager.max_weapons:
		result.can_buy = false
		result.reason = "武器槽已满"
	return result


# ---------- 内部实现 ----------

# 填充槽位。respect_lock=true 时锁定槽位保留原内容。
func _fill_slots(wave: int, luck: float, price_multiplier: float, respect_lock: bool) -> void:
	# 收集已有物品 id，避免重复(锁定槽位的物品也算"已有")。
	var used_ids: Dictionary = {}
	if respect_lock:
		for s in _slots:
			if s.is_locked and s.item_data != null:
				used_ids[_item_uid(s)] = true

	# 决定 4 个槽位中哪些是武器/道具。
	var slot_kinds: Array[bool] = _decide_slot_kinds(wave)  # true=武器

	for i in SLOT_COUNT:
		var slot: ShopSlot = _slots[i]
		if respect_lock and slot.is_locked and slot.item_data != null:
			continue
		var is_weapon: bool = slot_kinds[i]
		var entry: Dictionary = _pick_entry(is_weapon, wave, luck, used_ids)
		if entry.is_empty():
			# 池子耗尽——保留空槽
			slot.item_data = null
			slot.is_weapon = false
			slot.item_tier = 0
			slot.price = 0
			continue
		slot.item_data = entry.data
		slot.is_weapon = entry.is_weapon
		slot.item_tier = entry.tier
		slot.price = _calc_price(entry.base_price, wave, price_multiplier)
		used_ids[_entry_uid(entry)] = true


# 根据当前波次决定每个槽位的种类(武器 vs 道具)。
func _decide_slot_kinds(wave: int) -> Array[bool]:
	var kinds: Array[bool] = [false, false, false, false]
	if wave <= 2:
		# 2 武器 + 2 道具
		kinds[0] = true
		kinds[1] = true
	elif wave <= 5:
		# 1 武器 + 3 随机(65% 道具 / 35% 武器)
		kinds[0] = true
		for i in range(1, SLOT_COUNT):
			kinds[i] = _rng.randf() < 0.35
	else:
		# 4 随机(65% 道具 / 35% 武器)
		for i in SLOT_COUNT:
			kinds[i] = _rng.randf() < 0.35
	return kinds


# 抽取一个商店条目。返回 {data, is_weapon, tier, base_price} 或空字典。
func _pick_entry(is_weapon: bool, wave: int, luck: float, used_ids: Dictionary) -> Dictionary:
	if item_database == null:
		return {}
	var tier: int = _roll_tier(wave, luck)
	# 最多尝试若干次以避免重复。
	for _attempt in 12:
		var data: Resource = null
		if is_weapon:
			data = item_database.get_random_weapon(tier)
		else:
			data = item_database.get_random_item(tier)
		if data == null:
			break
		var uid: String = _data_uid(data, is_weapon, tier)
		if used_ids.has(uid):
			continue
		var base_price: int = 0
		if is_weapon:
			# 武器价格随 tier 递增
			base_price = 15 + tier * 25
		else:
			var it: ItemData = data
			base_price = it.base_price
			tier = int(it.tier)
		return {
			"data": data,
			"is_weapon": is_weapon,
			"tier": tier,
			"base_price": base_price,
		}
	return {}


# 抽取 tier(0..3)。概率公式参考设计文档。
func _roll_tier(wave: int, luck: float) -> int:
	var t2: float = clamp((wave - 1) * 6.0 + luck * 0.5, 0.0, 60.0)
	var t3: float = 0.0
	if wave >= 4:
		t3 = clamp((wave - 3) * 3.0 + luck * 0.3, 0.0, 25.0)
	var t4: float = 0.0
	if wave >= 8:
		t4 = clamp((wave - 7) * 1.0 + luck * 0.1, 0.0, 8.0)
	# 归一化以避免总和 > 100。
	var sum_high: float = t2 + t3 + t4
	if sum_high > 100.0:
		var k: float = 100.0 / sum_high
		t2 *= k
		t3 *= k
		t4 *= k
		sum_high = 100.0
	var roll: float = _rng.randf() * 100.0
	# 从高到低判断。
	if roll < t4:
		return 3
	roll -= t4
	if roll < t3:
		return 2
	roll -= t3
	if roll < t2:
		return 1
	return 0


# 价格计算: floor((base + wave + base*0.1*wave) * price_multiplier)。
func _calc_price(base_price: int, wave: int, price_multiplier: float) -> int:
	var w: int = max(1, wave)
	var raw: float = (float(base_price) + float(w) + float(base_price) * 0.1 * float(w))
	return int(floor(raw * price_multiplier))


# 生成 entry 唯一 id 用于去重。
func _entry_uid(entry: Dictionary) -> String:
	if entry.is_weapon:
		var w: WeaponData = entry.data
		return "w:%s:%d" % [w.id, entry.tier]
	var it: ItemData = entry.data
	return "i:%s" % it.id


func _data_uid(data: Resource, is_weapon: bool, tier: int) -> String:
	if is_weapon:
		var w: WeaponData = data
		return "w:%s:%d" % [w.id, tier]
	var it: ItemData = data
	return "i:%s" % it.id


func _item_uid(slot: ShopSlot) -> String:
	if slot.item_data == null:
		return ""
	if slot.is_weapon:
		var w: WeaponData = slot.item_data
		return "w:%s:%d" % [w.id, slot.item_tier]
	var it: ItemData = slot.item_data
	return "i:%s" % it.id
