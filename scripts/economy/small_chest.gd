extends RefCounted

const ELITE := "精英"
const TREE := "主人空投"
const TREE_CHANCE := 0.08
const Toys := preload("res://scripts/economy/toy_box.gd")


static func from_tree(run_seed: int, wave: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["tree_chest", run_seed, wave])
	return rng.randf() < TREE_CHANCE


# 小宝箱只能取一件。精英保底两张稀有候选，后半程有机会将其中一张升为史诗。
# 按来源和波次单独抽取，不重排商店，不动战斗或下一份空投的随机序列。
static func roll(run_seed: int, wave: int, source: String, shop: ShopManager, wm: WeaponManager,
		toys_seen := 0) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["small_chest", run_seed, wave, source])
	var counts := BuildRules.count_slots(wm.weapons)
	var pools := [[], [], []]
	for item in shop.item_database.get_all_items():
		if item.tier >= pools.size() or not shop.can_purchase_item(item):
			continue
		if item.affinity >= 0 and counts[item.affinity] < (2 if not item.pair_bonus.is_empty() else 1):
			continue
		pools[item.tier].append(item)
	var tiers := [0, 0, 0]
	if source == ELITE:
		tiers = [2 if wave >= 14 and rng.randf() < 0.20 else 1, 1, 0]
	elif rng.randf() < 0.20:
		tiers[0] = 1
	var offers: Array[Dictionary] = []
	var categories := {}
	for tier in tiers:
		while tier > 0 and pools[tier].is_empty():
			tier -= 1
		var pool: Array = pools[tier]
		if pool.is_empty():
			continue
		# 同等品质优先给不同用途，避免三个选项都是经济道具。
		var fresh := pool.filter(func(it): return not categories.has(it.category))
		var choices := pool if fresh.is_empty() else fresh
		var item: ItemData = choices[rng.randi_range(0, choices.size() - 1)]
		categories[item.category] = true
		pool.erase(item)
		var owned := BuildRules.owned_count(shop.owned_items, item.id)
		var hint := "%s · %s" % [item.category, "已有 %d 件" % owned if owned else "立即生效"]
		if not item.pair_bonus.is_empty():
			hint = "%s成对 · %s" % [item.category, BuildRules._text(item.pair_bonus)]
		offers.append({"data":item, "tier":tier, "hint":hint})
	# 首波保留教学。只替换最后一个普通候选，精英的两个高品质位不动。
	if wave > 1 and offers.size() == 3 and not Toys.carrying(shop.owned_items):
		var toy := shop.item_database.get_item_by_id(Toys.pick_id(run_seed, toys_seen))
		offers[2] = {"data":toy, "tier":int(toy.tier), "hint":Toys.tip(toy.id, wave + 1)}
	return offers
