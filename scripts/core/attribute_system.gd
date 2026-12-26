class_name AttributeSystem
extends Node

# AttributeSystem manages the 16 core player attributes.
# Each attribute keeps a base value plus a list of modifiers contributed
# by characters, items, upgrades or runtime effects. Final attribute value
# is base + sum(modifiers), clamped by per-attribute caps where applicable.

signal attribute_changed(attr: GameEnums.Attribute, new_value: float)

# Default base values for the 16 attributes.
const BASE_VALUES: Dictionary = {
	GameEnums.Attribute.MAX_HP: 16.0,
	GameEnums.Attribute.HP_REGEN: 0.0,
	GameEnums.Attribute.LIFE_STEAL: 0.0,
	GameEnums.Attribute.DAMAGE: 0.0,
	GameEnums.Attribute.MELEE_DAMAGE: 0.0,
	GameEnums.Attribute.RANGED_DAMAGE: 0.0,
	GameEnums.Attribute.ELEMENTAL_DAMAGE: 0.0,
	GameEnums.Attribute.ATTACK_SPEED: 0.0,
	GameEnums.Attribute.CRIT_CHANCE: 0.0,
	GameEnums.Attribute.ENGINEERING: 0.0,
	GameEnums.Attribute.RANGE: 0.0,
	GameEnums.Attribute.ARMOR: 0.0,
	GameEnums.Attribute.DODGE: 0.0,
	GameEnums.Attribute.SPEED: 0.0,
	GameEnums.Attribute.LUCK: 0.0,
	GameEnums.Attribute.HARVESTING: 0.0,
}

# Base movement speed (px/s) used when SPEED attribute is applied as %.
const BASE_MOVE_SPEED: float = 200.0

# Per-attribute caps. Use INF for uncapped attributes.
const ATTRIBUTE_CAPS: Dictionary = {
	GameEnums.Attribute.CRIT_CHANCE: 100.0,
	GameEnums.Attribute.DODGE: 60.0,
	GameEnums.Attribute.RANGE: 80.0,
}

# Modifier list per attribute. Each modifier: { "source": String, "value": float }.
var _modifiers: Dictionary = {}
# Cached final value per attribute, refreshed on every change.
var _cached_values: Dictionary = {}
var combat_rng := RandomNumberGenerator.new()
# 满血、回复速度和吸血冷却都会改变吸血判定次数。不要用它们推进暴击与闪避序列。
var leech_rng := RandomNumberGenerator.new()
# 供命中判定读取本局角色。试装、重开时和面板属性一起清空。
var crew_id := &""
# 卷卷的弹丸共用同一份属性。只数本波实际直击，不进入配装快照。
var direct_hits := 0
var sniper_hits := 0


func _ready() -> void:
	reset()


func set_run_seed(value: int) -> void:
	combat_rng.seed = hash(["combat", value])
	leech_rng.seed = hash(["leech", value])


# Reset all attributes back to their base values, clearing all modifiers.
func reset() -> void:
	crew_id = &""
	reset_shot_counts()
	_modifiers.clear()
	_cached_values.clear()
	for attr in BASE_VALUES.keys():
		_modifiers[attr] = []
		_cached_values[attr] = BASE_VALUES[attr]


func reset_shot_counts() -> void:
	direct_hits = 0
	sniper_hits = 0


# Get the final computed value of an attribute (base + sum(modifiers)),
# clamped by the configured cap if any.
func get_attribute(attr: GameEnums.Attribute) -> float:
	if not _cached_values.has(attr):
		return 0.0
	return _cached_values[attr]


# Get the effective movement speed in pixels per second based on SPEED %.
func get_move_speed() -> float:
	var pct: float = get_attribute(GameEnums.Attribute.SPEED)
	return BASE_MOVE_SPEED * (1.0 + pct / 100.0)


# Add a modifier to an attribute. Multiple modifiers from the same source
# on the same attribute are stacked (each call adds a new entry).
func add_modifier(source: String, attr: GameEnums.Attribute, value: float) -> void:
	if not _modifiers.has(attr):
		_modifiers[attr] = []
	if value == 0.0:
		return
	_modifiers[attr].append({ "source": source, "value": value })
	_recalculate(attr)


# Remove all modifiers contributed by the given source on the given attribute.
func remove_modifier(source: String, attr: GameEnums.Attribute) -> void:
	if not _modifiers.has(attr):
		return
	var kept: Array = []
	for mod in _modifiers[attr]:
		if mod.source != source:
			kept.append(mod)
	_modifiers[attr] = kept
	_recalculate(attr)


# Remove every modifier (across all attributes) tagged with the given source.
func remove_all_from_source(source: String) -> void:
	for attr in _modifiers.keys():
		var kept: Array = []
		var changed := false
		for mod in _modifiers[attr]:
			if mod.source == source:
				changed = true
			else:
				kept.append(mod)
		if changed:
			_modifiers[attr] = kept
			_recalculate(attr)


# Apply the bonuses defined on a CharacterData resource as initial modifiers.
func apply_character_bonuses(character: CharacterData) -> void:
	if character == null:
		return
	crew_id = character.id
	var src := "character:%s" % character.id
	add_modifier(src, GameEnums.Attribute.MAX_HP, float(character.max_hp_bonus))
	add_modifier(src, GameEnums.Attribute.HP_REGEN, character.hp_regen_bonus)
	add_modifier(src, GameEnums.Attribute.LIFE_STEAL, character.life_steal_bonus)
	add_modifier(src, GameEnums.Attribute.DAMAGE, character.damage_bonus)
	add_modifier(src, GameEnums.Attribute.MELEE_DAMAGE, float(character.melee_damage_bonus))
	add_modifier(src, GameEnums.Attribute.RANGED_DAMAGE, float(character.ranged_damage_bonus))
	add_modifier(src, GameEnums.Attribute.ELEMENTAL_DAMAGE, float(character.elemental_damage_bonus))
	add_modifier(src, GameEnums.Attribute.ATTACK_SPEED, character.attack_speed_bonus)
	add_modifier(src, GameEnums.Attribute.CRIT_CHANCE, character.crit_chance_bonus)
	add_modifier(src, GameEnums.Attribute.ENGINEERING, float(character.engineering_bonus))
	add_modifier(src, GameEnums.Attribute.RANGE, float(character.range_bonus))
	add_modifier(src, GameEnums.Attribute.ARMOR, float(character.armor_bonus))
	add_modifier(src, GameEnums.Attribute.DODGE, character.dodge_bonus)
	add_modifier(src, GameEnums.Attribute.SPEED, character.speed_bonus)
	add_modifier(src, GameEnums.Attribute.LUCK, character.luck_bonus)
	add_modifier(src, GameEnums.Attribute.HARVESTING, float(character.harvesting_bonus))


# Apply the bonuses contributed by an ItemData resource. Each item id
# can be applied multiple times if owned in multiple stacks; therefore
# we use a unique source per call to allow independent removal.
func apply_item_bonuses(item: ItemData) -> void:
	if item == null:
		return
	var src := "item:%s:%d" % [item.id, _next_instance_id()]
	add_modifier(src, GameEnums.Attribute.MAX_HP, float(item.max_hp_bonus))
	add_modifier(src, GameEnums.Attribute.HP_REGEN, item.hp_regen_bonus)
	add_modifier(src, GameEnums.Attribute.LIFE_STEAL, item.life_steal_bonus)
	add_modifier(src, GameEnums.Attribute.DAMAGE, item.damage_bonus)
	add_modifier(src, GameEnums.Attribute.MELEE_DAMAGE, float(item.melee_damage_bonus))
	add_modifier(src, GameEnums.Attribute.RANGED_DAMAGE, float(item.ranged_damage_bonus))
	add_modifier(src, GameEnums.Attribute.ELEMENTAL_DAMAGE, float(item.elemental_damage_bonus))
	add_modifier(src, GameEnums.Attribute.ATTACK_SPEED, item.attack_speed_bonus)
	add_modifier(src, GameEnums.Attribute.CRIT_CHANCE, item.crit_chance_bonus)
	add_modifier(src, GameEnums.Attribute.ENGINEERING, float(item.engineering_bonus))
	add_modifier(src, GameEnums.Attribute.RANGE, float(item.range_bonus))
	add_modifier(src, GameEnums.Attribute.ARMOR, float(item.armor_bonus))
	add_modifier(src, GameEnums.Attribute.DODGE, item.dodge_bonus)
	add_modifier(src, GameEnums.Attribute.SPEED, item.speed_bonus)
	add_modifier(src, GameEnums.Attribute.LUCK, item.luck_bonus)
	add_modifier(src, GameEnums.Attribute.HARVESTING, float(item.harvesting_bonus))


# Apply a single level-up upgrade. Each application produces a unique
# modifier so that the same upgrade can be picked multiple times.
func apply_upgrade(upgrade: UpgradeData) -> void:
	if upgrade == null:
		return
	var src := "upgrade:%s:%d" % [upgrade.id, _next_instance_id()]
	add_modifier(src, GameEnums.Attribute.MAX_HP, float(upgrade.max_hp_change))
	add_modifier(src, GameEnums.Attribute.HP_REGEN, upgrade.hp_regen_change)
	add_modifier(src, GameEnums.Attribute.LIFE_STEAL, upgrade.life_steal_change)
	add_modifier(src, GameEnums.Attribute.DAMAGE, upgrade.damage_change)
	add_modifier(src, GameEnums.Attribute.MELEE_DAMAGE, float(upgrade.melee_damage_change))
	add_modifier(src, GameEnums.Attribute.RANGED_DAMAGE, float(upgrade.ranged_damage_change))
	add_modifier(src, GameEnums.Attribute.ELEMENTAL_DAMAGE, float(upgrade.elemental_damage_change))
	add_modifier(src, GameEnums.Attribute.ATTACK_SPEED, upgrade.attack_speed_change)
	add_modifier(src, GameEnums.Attribute.CRIT_CHANCE, upgrade.crit_chance_change)
	add_modifier(src, GameEnums.Attribute.ENGINEERING, float(upgrade.engineering_change))
	add_modifier(src, GameEnums.Attribute.RANGE, float(upgrade.range_change))
	add_modifier(src, GameEnums.Attribute.ARMOR, float(upgrade.armor_change))
	add_modifier(src, GameEnums.Attribute.DODGE, upgrade.dodge_change)
	add_modifier(src, GameEnums.Attribute.SPEED, upgrade.speed_change)
	add_modifier(src, GameEnums.Attribute.LUCK, upgrade.luck_change)
	add_modifier(src, GameEnums.Attribute.HARVESTING, float(upgrade.harvesting_change))


# Debug helper — produce a snapshot of every attribute final value.
func snapshot() -> Dictionary:
	var out: Dictionary = {}
	for attr in BASE_VALUES.keys():
		out[attr] = get_attribute(attr)
	return out


# ---------- Internal helpers ----------

func _recalculate(attr: GameEnums.Attribute) -> void:
	var base: float = BASE_VALUES.get(attr, 0.0)
	var total: float = base
	for mod in _modifiers.get(attr, []):
		total += float(mod.value)
	# Apply caps. Negative values are allowed (negative armor, etc.).
	if ATTRIBUTE_CAPS.has(attr):
		var cap: float = ATTRIBUTE_CAPS[attr]
		if total > cap:
			total = cap
	if attr == GameEnums.Attribute.MAX_HP:
		total = maxf(total, 6.0)
	var prev: float = _cached_values.get(attr, base)
	_cached_values[attr] = total
	if not is_equal_approx(prev, total):
		attribute_changed.emit(attr, total)


# Monotonically increasing id used to make item/upgrade modifier sources
# unique so the same id can be applied multiple times independently.
var _instance_counter: int = 0

func _next_instance_id() -> int:
	_instance_counter += 1
	return _instance_counter
