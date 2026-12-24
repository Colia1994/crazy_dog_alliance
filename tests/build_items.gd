extends SceneTree

# godot --headless --script res://tests/build_items.gd
const SETS := [
	["hand_wrap", "iron_bracer", "wolf_medal"],
	["tracer_round", "drum_mag", "hawk_lens"],
	["ember_flask", "frost_prism", "aurora_lamp"],
	["brass_gear", "pocket_dynamo", "flux_core"],
]
const PRIMARY := [GameEnums.Attribute.MELEE_DAMAGE, GameEnums.Attribute.RANGED_DAMAGE,
	GameEnums.Attribute.ELEMENTAL_DAMAGE, GameEnums.Attribute.ENGINEERING]
const PAIRS := [
	{GameEnums.Attribute.ATTACK_SPEED: 8.0}, {GameEnums.Attribute.RANGED_DAMAGE: 3.0},
	{GameEnums.Attribute.DODGE: 6.0}, {GameEnums.Attribute.ARMOR: 2.0},
]
const PAIR_LABELS := ["攻速+8%", "远程+3", "闪避+6%", "护甲+2"]
const RARE_PAIRS := ["近战+1", "射程+12%", "攻速+6%", "工程+1"]
const COMMON := {
	"输出":["coffee", "book", "scope", "missile", "focus",
			"pinwheel", "start_whistle", "spotlight", "turbo_fan", "moon_brooch"],
	"生存":["bandage", "running_shoes", "leather_vest", "adrenaline", "dog_bone", "exoskeleton", "bloody_hand",
			"snack_tin", "paw_wax", "rain_cape", "rain_boots", "warm_snood", "rescue_harness"],
	"经济":["fertilizer", "coupon", "dangerous_bunny", "little_frog", "metal_detector", "piggy_bank", "clover", "crown",
			"wish_tag", "reel_leash", "lucky_bell", "roof_garden", "swallow_kite"],
}
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)


func _run() -> void:
	var db := ItemDatabase.new()
	var attrs := AttributeSystem.new()
	root.add_child(db)
	root.add_child(attrs)
	var sprites = root.get_node("SpriteGenerator")
	var ids := {}
	var icons := {}
	var generic := 0
	for item in db.get_all_items():
		_check(not ids.has(item.id), "duplicate ID " + item.id)
		ids[item.id] = true
		if item.affinity == -1:
			generic += 1
			_check(item.id in COMMON.get(item.category, []), "wrong generic category " + item.id)
			_check(item.pair_bonus.is_empty() and item.max_stack == ItemDatabase.STACK_LIMITS.get(item.id, -1), "generic item cap " + item.id)
	_check(generic == 36 and ids.size() == 56, "36 generic and 20 build items")
	_check_inventory(db)
	for family in SETS.size():
		for tier in SETS[family].size():
			var id: String = SETS[family][tier]
			var item := db.get_item_by_id(id)
			_check(item != null, "missing item " + id)
			if item == null:
				continue
			_check(item.affinity == family and item.tier == tier, "wrong family or tier " + id)
			_check(item.category == BuildRules.NAMES[family], "wrong build category " + id)
			_check(item.max_stack == [2, 2, 1][tier], "stack cap " + id)
			_check(item.base_price == [16, 36, 65][tier], "base price " + id)
			attrs.reset()
			attrs.apply_item_bonuses(item)
			if tier < 2:
				_check(item.pair_bonus.is_empty(), "unexpected pair effect " + id)
				_check(attrs.get_attribute(PRIMARY[family]) == tier + 1, "primary bonus " + id)
			else:
				_check(item.pair_bonus == PAIRS[family], "pair effect " + id)
				_check(attrs.snapshot() != AttributeSystem.BASE_VALUES, "missing permanent bonus " + id)
				for key in item.pair_bonus:
					_check(attrs.get_attribute(key) == AttributeSystem.BASE_VALUES[key], "pair applied early " + id)
			var texture: ImageTexture = sprites.get_sprite("item_" + id)
			_check(texture != null, "missing sprite " + id)
			if texture != null:
				var image := texture.get_image()
				var key := hash(image.get_data())
				_check(not icons.has(key) and image.get_used_rect().has_area(), "blank or duplicate sprite " + id)
				icons[key] = true
	print("Build item checks failed: ", errors)
	quit(1 if errors else 0)


func _check_inventory(db: ItemDatabase) -> void:
	var items := db.get_all_items()
	items.append(db.get_item_by_id("coffee"))
	var counts: Array[int] = [0, 1, 2, 3]
	for _step in counts.size():
		var bag := BuildRules.inventory(items, counts)
		_check(bag.size() == 56, "duplicate items share an inventory entry")
		for row in bag:
			var item := db.get_item_by_id(row.id)
			_check(row.category == item.category and row.max_stack == item.max_stack and row.affinity == item.affinity,
					"inventory category, cap and affinity " + row.id)
			_check(row.count == (2 if row.id == "coffee" else 1), "inventory quantity " + row.id)
			var hint := ""
			if not item.pair_bonus.is_empty():
				var n := counts[item.affinity]
				var labels := RARE_PAIRS if item.tier == ItemData.ItemTier.TIER_2 else PAIR_LABELS
				hint = "%s%d/2 · %s %s" % [item.category, mini(n, 2), labels[item.affinity],
						"已激活" if n >= 2 else "待激活"]
			_check(row.pair_hint == hint and row.base_description == item.description, "separate hints " + row.id)
			_check(row.pair_active == ("已激活" in hint), "pair highlight follows activation " + row.id)
			_check(row.description == item.description + ("  /  " + hint if hint else ""), "full description " + row.id)
		counts.append(counts.pop_front())
