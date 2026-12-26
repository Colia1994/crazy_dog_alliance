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


const Legend := preload("res://scripts/economy/legend_rules.gd")
const ToyBox := preload("res://scripts/economy/toy_box.gd")
const SLOT_COUNT: int = 4
const WEAPON_PRICES := [15, 30, 50, 80]
const EARLY_WAVES := 3
# 无尽的每波刷怪与收入有上限，物价和首刷费用也不再无限上涨。
const PRICE_WAVE_LIMIT := 40

@export var item_database: ItemDatabase = null
@export var attribute_system: AttributeSystem = null

var owned_items: Array[ItemData] = []
var mix_target: int = -1
var _slots: Array[ShopSlot] = []
var _reroll_count: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _character: CharacterData
var _weapons: WeaponManager


func _ready() -> void:
	for i in SLOT_COUNT:
		_slots.append(ShopSlot.new())


# ---------- 公共接口 ----------

func set_run_seed(value: int) -> void:
	_rng.seed = hash(["shop", value])


func configure_loadout(character: CharacterData, weapons: WeaponManager) -> void:
	mix_target = -1
	_character = character
	if is_instance_valid(_weapons):
		_weapons.weapon_added.disconnect(_sync_mix_target)
		_weapons.weapon_removed.disconnect(_sync_mix_target)
	_weapons = weapons
	if _weapons != null:
		_weapons.weapon_added.connect(_sync_mix_target)
		_weapons.weapon_removed.connect(_sync_mix_target)


# 单系已有一对且还能装备另一对时，可选择下一批首件武器偏向的副系。
func mix_options() -> Array[int]:
	var options: Array[int] = []
	if _weapons != null and item_database != null:
		var n := _weapons.get_weapon_count()
		if n >= 2 and n + 2 <= _weapons.max_weapons:
			var primary: int = _weapons.weapons[0].data.damage_scaling
			if BuildRules.count_slots(_weapons.weapons)[primary] == n:
				for weapon in item_database.get_all_weapons():
					var family := weapon.damage_scaling
					if family != primary and family not in options and _allowed(weapon):
						options.append(family)
				options.sort()
	if mix_target not in options:
		mix_target = -1
	return options


func set_mix_target(family: int) -> void:
	mix_target = family if family in mix_options() else -1


# 买入第一把外系武器时立即清除偏好，随后卖出也不会自动恢复。
func _sync_mix_target(_change: Variant = null) -> void:
	if mix_target >= 0:
		mix_options()


# 跨波保留锁定商品及报价，重置重抽次数。
func generate_shop(wave: int, luck: float, price_multiplier: float = 1.0) -> void:
	_reroll_count = 0
	_fill_slots(wave, luck, price_multiplier)
	shop_generated.emit()


# 重新抽取(保留锁定槽位)。返回此次 reroll 实际花费的材料数。
# 调用方负责检查 EconomyManager 余额并扣费——本方法只返回应付价格。
func reroll(wave: int, luck: float, price_multiplier: float = 1.0) -> int:
	var cost: int = get_reroll_cost(wave)
	_fill_slots(wave, luck, price_multiplier)
	_reroll_count += 1
	shop_rerolled.emit()
	return cost


# 翻转指定槽位的锁定状态。
func lock_slot(index: int) -> void:
	if index < 0 or index >= _slots.size() or _slots[index].item_data == null:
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
	if slot.is_weapon:
		if _weapons != null and not can_purchase_weapon(slot.item_data, slot.item_tier, _weapons).can_buy:
			return result
	else:
		if not can_purchase_item(slot.item_data):
			return result
		owned_items.append(slot.item_data)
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


func can_purchase_item(item: ItemData) -> bool:
	if item == null:
		return false
	if item.id in ToyBox.IDS and ToyBox.carrying(owned_items):
		return false
	if item.max_stack >= 0 and BuildRules.owned_count(owned_items, item.id) >= item.max_stack:
		return false
	var fixed := BuildRules.fixed_family(_weapons)
	if fixed >= 0 and item.affinity >= 0 and (item.affinity != fixed or not item.pair_bonus.is_empty()):
		return false
	if _character != null:
		if item.affinity == WeaponData.DamageScaling.MELEE_DMG and "MELEE" in _character.banned_weapon_types:
			return false
		if item.affinity == WeaponData.DamageScaling.RANGED_DMG and "RANGED" in _character.banned_weapon_types:
			return false
	return true


# 首波从 2 起步，每次至少多 2，避免前两波无限低价筛选。
func get_reroll_cost(wave: int) -> int:
	var w := mini(wave, PRICE_WAVE_LIMIT)
	return maxi(2, w + 1) + _reroll_count * maxi(2, floori(w * 0.4))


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
	var t: int = clampi(tier, 0, 3)
	return int(floor(float(WEAPON_PRICES[t]) * 0.5))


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
	if not _allowed(weapon_data):
		result.can_buy = false
		result.reason = "角色禁用"
		return result
	# 锁定只保留报价，卖出武器或买入负属性道具后仍需满足门槛。
	if weapon_data.legendary:
		var missing := Legend.requirement(weapon_data.damage_scaling, attribute_system)
		if tier != 3 or not missing.is_empty():
			result.can_buy = false
			result.reason = missing if not missing.is_empty() else "仅限 T4"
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

func _allowed(weapon: WeaponData) -> bool:
	return _character.allows_weapon(weapon) if _character else weapon.owner_id.is_empty()


func _fill_slots(wave: int, luck: float, price_multiplier: float) -> void:
	_sync_mix_target()
	if item_database == null:
		return
	var used := {}
	var weapon_count := 0
	var basic_offered := false
	var first_item := true
	var tried_merge := false
	for slot in _slots:
		if slot.is_locked and slot.item_data != null:
			used[slot.item_data.id] = true
			if slot.is_weapon:
				weapon_count += 1
				basic_offered = basic_offered or slot.item_tier == 0

	# 前三波有空位时优先两件武器，至少一件 T1。满槽时普通武器只出能合成的同阶。
	var early := wave <= EARLY_WAVES
	var full := _weapons != null and _weapons.get_weapon_count() >= _weapons.max_weapons
	for slot in _slots:
		if slot.is_locked:
			continue
		var offer_weapon := weapon_count < 2
		if not early:
			offer_weapon = (wave <= 5 and weapon_count == 0) or _rng.randf() < 0.35
		var tier := _roll_tier(wave, luck)
		slot.item_data = null
		if offer_weapon and (not full or (weapon_count == 0 and not tried_merge)):
			tried_merge = true
			var weapon_tier := 0 if early and not basic_offered else tier
			_pick_weapon(slot, weapon_tier, used, full, weapon_count == 0)
		if slot.item_data == null:
			_pick_item(slot, tier, used, first_item)
			first_item = false
		if slot.item_data == null:
			slot.price = 0
			slot.item_tier = 0
			slot.is_weapon = false
			continue
		used[slot.item_data.id] = true
		var base_price: int
		if slot.is_weapon:
			weapon_count += 1
			basic_offered = basic_offered or slot.item_tier == 0
			base_price = WEAPON_PRICES[slot.item_tier]
		else:
			base_price = slot.item_data.base_price
		slot.price = _calc_price(base_price, wave, price_multiplier)


func _pick_weapon(slot: ShopSlot, tier: int, used: Dictionary, full: bool, prefer_build: bool) -> void:
	# 同武器有不同等级时优先匹配本次抽中的品质。最高阶不可继续合成。
	# T4 直售留给传说专武。满槽时可先锁定，整理武器后再买，不自动吞掉旧武器。
	if tier == 3:
		var legends: Array[WeaponData] = []
		if not full or _weapons.max_weapons > 1:
			for weapon in item_database.get_all_weapons():
				if weapon.legendary and _allowed(weapon) and not used.has(weapon.id) \
						and Legend.requirement(weapon.damage_scaling, attribute_system).is_empty():
					legends.append(weapon)
		if not legends.is_empty():
			slot.item_data = legends[_rng.randi_range(0, legends.size() - 1)]
			slot.item_tier = 3
			slot.is_weapon = true
			return
		tier = 2
	var merge_tiers := {}
	var counts := {}
	var pairs := 0
	if _weapons != null:
		for owned in _weapons.weapons:
			var family: int = owned.data.damage_scaling
			counts[family] = counts.get(family, 0) + 1
			if counts[family] == 2:
				pairs += 1
			if owned.tier < 3 and (not merge_tiers.has(owned.data.id) or owned.tier == tier):
				merge_tiers[owned.data.id] = owned.tier

	var pool: Array[WeaponData] = []
	var related: Array[WeaponData] = []
	var merges: Array[WeaponData] = []
	var pair_options: Array[WeaponData] = []
	var forming_mix := prefer_build and not full and counts.size() >= 2 and pairs < 2
	for weapon in item_database.get_all_weapons():
		if weapon.legendary or used.has(weapon.id) or not _allowed(weapon):
			continue
		if full:
			if not merge_tiers.has(weapon.id):
				continue
			# 满槽后也要抽到足够的品质，避免拿 T1 报价机会无限刷高阶合成。
			if _weapons.max_weapons > 1 and merge_tiers[weapon.id] > tier:
				continue
		pool.append(weapon)
		if merge_tiers.get(weapon.id, -1) == tier:
			merges.append(weapon)
		elif counts.has(weapon.damage_scaling):
			related.append(weapon)
			if forming_mix and counts[weapon.damage_scaling] == 1:
				pair_options.append(weapon)
		elif prefer_build and weapon.damage_scaling == mix_target:
			pair_options.append(weapon)
	if pool.is_empty():
		return
	# 混搭成型前，首件优先补单件系。合成不增加件数，保留原有随机探索区间。
	var roll := _rng.randf()
	if roll < 0.68 and not pair_options.is_empty():
		pool = pair_options
	elif not merges.is_empty() and (full or (prefer_build and roll < 0.25)):
		pool = merges
	elif prefer_build and roll < 0.68 and not related.is_empty():
		pool = related
	slot.item_data = pool[_rng.randi_range(0, pool.size() - 1)]
	slot.item_tier = merge_tiers[slot.item_data.id] if full else tier
	slot.is_weapon = true


func _pick_item(slot: ShopSlot, tier: int, used: Dictionary, first: bool) -> void:
	var pool: Array[ItemData] = []
	var related: Array[ItemData] = []
	var focus := first and _weapons != null and _rng.randf() < 0.40
	for item in item_database.get_all_items():
		if item.tier != tier or used.has(item.id) or not can_purchase_item(item):
			continue
		pool.append(item)
		if focus and item.affinity >= 0:
			for equipped in _weapons.weapons:
				if item.affinity == equipped.data.damage_scaling:
					related.append(item)
					break
	if not related.is_empty():
		pool = related
	if pool.is_empty() and tier > 0:
		# 限量道具买完后，从下一档补位，仍然避开锁定商品。
		_pick_item(slot, tier - 1, used, false)
	elif not pool.is_empty():
		slot.item_data = pool[_rng.randi_range(0, pool.size() - 1)]
		slot.item_tier = tier
		slot.is_weapon = false


# 抽取 tier(0..3)。概率公式参考设计文档。
func _roll_tier(wave: int, luck: float) -> int:
	var t2: float = clamp((wave - 1) * 6.0 + luck * 0.5, 0.0, 60.0)
	var t3: float = 0.0
	if wave >= 4:
		t3 = clamp((wave - 3) * 3.0 + luck * 0.3, 0.0, 25.0)
	var t4: float = 0.0
	if wave >= Legend.FIRST_WAVE:
		t4 = clamp((wave - 7) * 1.0 + luck * 0.1, 0.0, 8.0)
	# 三档概率总和最多 93%，始终保留普通品质。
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
	var w := clampi(wave, 1, PRICE_WAVE_LIMIT)
	var raw: float = (float(base_price) + float(w) + float(base_price) * 0.1 * float(w))
	return maxi(1, floori(raw * price_multiplier))
