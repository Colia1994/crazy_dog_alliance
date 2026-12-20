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
			_check(item.pair_bonus.is_empty() and item.max_stack == ItemDatabase.STACK_LIMITS.get(item.id, -1), "generic item cap " + item.id)
	_check(generic == 20 and ids.size() == 32, "20 generic and 12 build items")
	for family in SETS.size():
		for tier in SETS[family].size():
			var id: String = SETS[family][tier]
			var item := db.get_item_by_id(id)
			_check(item != null, "missing item " + id)
			if item == null:
				continue
			_check(item.affinity == family and item.tier == tier, "wrong family or tier " + id)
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
