extends RefCounted

# 宝箱只生成候选，不消费商店、掉落和战斗的随机数。每次开同一层的箱子得到同一组。
const LEGENDARY := ItemData.ItemTier.TIER_4
const CHOICES := 3


static func roll(run_seed: int, wave: int, shop: ShopManager, wm: WeaponManager) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["boss_chest", run_seed, wave])
	var counts := BuildRules.count_slots(wm.weapons)
	var offers: Array[Dictionary] = []
	var weapon := _weapon(rng, shop, wm, counts)
	if not weapon.is_empty():
		offers.append(weapon)

	# 保底一件传说道具，其次优先补齐已有套装。满级满槽时，第三个位置也给道具。
	var pool: Array[ItemData] = []
	var legendary: Array[ItemData] = []
	var pairs: Array[ItemData] = []
	for item in shop.item_database.get_all_items():
		if item.tier < ItemData.ItemTier.TIER_3 or not shop.can_purchase_item(item):
			continue
		if not item.pair_bonus.is_empty():
			if counts[item.affinity] < 2:
				continue
			pairs.append(item)
		if item.tier == LEGENDARY:
			legendary.append(item)
		pool.append(item)
	while offers.size() < CHOICES and not pool.is_empty():
		var choices := pool
		if not legendary.is_empty():
			choices = legendary
		elif not pairs.is_empty():
			choices = pairs
		var item := choices[rng.randi_range(0, choices.size() - 1)]
		legendary.clear()
		pool.erase(item)
		pairs.erase(item)
		var owned := BuildRules.owned_count(shop.owned_items, item.id)
		var hint := "%s道具 · %s" % [item.category, "已有 %d 件" % owned if owned else "立即生效"]
		if not item.pair_bonus.is_empty():
			hint = "%s成对 · %s" % [item.category, BuildRules._text(item.pair_bonus)]
		offers.append({"data":item, "tier":int(item.tier), "upgrade_index":-1, "hint":hint})
	return offers


static func _weapon(rng: RandomNumberGenerator, shop: ShopManager, wm: WeaponManager,
		counts: Array[int]) -> Dictionary:
	var equipped := {}
	var upgrades: Array[int] = []
	for i in wm.weapons.size():
		var slot := wm.weapons[i]
		equipped[slot.data.id] = true
		if slot.tier < LEGENDARY and shop.can_purchase_weapon(slot.data, slot.tier, wm).will_merge:
			upgrades.append(i)
	if wm.get_weapon_count() >= wm.max_weapons:
		if upgrades.is_empty():
			return {}
		var index := upgrades[rng.randi_range(0, upgrades.size() - 1)]
		var slot := wm.weapons[index]
		return {"data":slot.data, "tier":LEGENDARY, "upgrade_index":index,
				"hint":"%s T%d → T4" % [slot.data.display_name, slot.tier + 1]}

	var pool: Array[WeaponData] = []
	var related: Array[WeaponData] = []
	for weapon in shop.item_database.get_all_weapons():
		if weapon.legendary or equipped.has(weapon.id) or not shop.can_purchase_weapon(weapon, LEGENDARY, wm).can_buy:
			continue
		pool.append(weapon)
		if counts[weapon.damage_scaling] > 0:
			related.append(weapon)
	if pool.is_empty():
		return {}
	# 沿用商店首件偏好，保留跨系探索机会。
	if not related.is_empty() and rng.randf() < 0.68:
		pool = related
	var weapon := pool[rng.randi_range(0, pool.size() - 1)]
	var family := weapon.damage_scaling
	return {"data":weapon, "tier":LEGENDARY, "upgrade_index":-1,
			"hint":"新增%s · 第 %d 把" % [BuildRules.NAMES[family], counts[family] + 1]}
