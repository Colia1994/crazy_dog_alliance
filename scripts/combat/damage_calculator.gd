class_name DamageCalculator

# Pure static utility that turns a weapon, its tier, and the attacker's
# AttributeSystem into final damage numbers. No state is kept here; every
# method is deterministic given the same inputs (modulo RNG rolls).
#
# Design notes:
# - Tier index is 0..3 mapped to Tier 1..4 of the weapon arrays.
# - Percentage attributes (DAMAGE, ATTACK_SPEED, CRIT_CHANCE, DODGE,
#   LIFE_STEAL, SPEED, LUCK) are stored as percentages (e.g. 25 == +25%).
# - Positive outgoing hits deal at least 1 damage before mitigation.


# Pick the correct primary scaling attribute for the weapon.
static func _scaling_value(weapon: WeaponData, attributes: AttributeSystem) -> float:
	if weapon == null or attributes == null:
		return 0.0
	match weapon.damage_scaling:
		WeaponData.DamageScaling.MELEE_DMG:
			return attributes.get_attribute(GameEnums.Attribute.MELEE_DAMAGE)
		WeaponData.DamageScaling.RANGED_DMG:
			return attributes.get_attribute(GameEnums.Attribute.RANGED_DAMAGE)
		WeaponData.DamageScaling.ELEMENTAL_DMG:
			return attributes.get_attribute(GameEnums.Attribute.ELEMENTAL_DAMAGE)
		WeaponData.DamageScaling.ENGINEERING:
			return attributes.get_attribute(GameEnums.Attribute.ENGINEERING)
	return 0.0


# Clamp the tier index to the weapon's array length to avoid OOB access.
static func _tier_index(weapon: WeaponData, tier: int) -> int:
	if weapon == null or weapon.base_damage.is_empty():
		return 0
	return clampi(tier, 0, weapon.base_damage.size() - 1)


# Compute the un-crit, pre-armor damage of one hit.
# Formula: (base_damage[tier] + scaling_attr * damage_multiplier[tier])
#          * (1 + DAMAGE% / 100)
static func calculate_damage(weapon: WeaponData, tier: int, attributes: AttributeSystem) -> float:
	if weapon == null or attributes == null:
		return 0.0
	var t := _tier_index(weapon, tier)
	var base: float = float(weapon.base_damage[t])
	var mul: float = 1.0
	if t < weapon.damage_multiplier.size():
		mul = weapon.damage_multiplier[t]
	var scaling: float = _scaling_value(weapon, attributes)
	var raw: float = base + scaling * mul
	var dmg_pct: float = attributes.get_attribute(GameEnums.Attribute.DAMAGE)
	return maxf(1.0, raw * (1.0 + dmg_pct / 100.0))


# Targeting, collision geometry and the shop preview use the same distances in px.
static func reach(weapon: WeaponData, tier: int, attrs: AttributeSystem) -> float:
	var base := float(weapon.range_value[_tier_index(weapon, tier)])
	var bonus := attrs.get_attribute(GameEnums.Attribute.RANGE) if attrs != null else 0.0
	if weapon.weapon_type == WeaponData.WeaponType.RANGED:
		return base * clampf(1.0 + bonus / 100.0, 0.5, 1.8)
	return base * 1.65 * clampf(1.0 + bonus / 200.0, 0.75, 1.5)


static func cooldown(weapon: WeaponData, tier: int, attrs: AttributeSystem) -> float:
	var speed := attrs.get_attribute(GameEnums.Attribute.ATTACK_SPEED) if attrs != null else 0.0
	return maxf(0.08, weapon.attack_cooldown[_tier_index(weapon, tier)] / maxf(0.25, 1.0 + speed / 100.0))


# Roll a crit. Combined chance is weapon.crit_chance[tier] (0..1) plus the
# attacker's CRIT_CHANCE attribute (percent), capped at 100%.
static func roll_crit(weapon: WeaponData, tier: int, attributes: AttributeSystem) -> bool:
	if weapon == null or attributes == null:
		return false
	var t := _tier_index(weapon, tier)
	var weapon_crit: float = 0.0
	if t < weapon.crit_chance.size():
		weapon_crit = weapon.crit_chance[t]
	var attr_crit_pct: float = attributes.get_attribute(GameEnums.Attribute.CRIT_CHANCE)
	var total: float = clampf(weapon_crit + attr_crit_pct / 100.0, 0.0, 1.0)
	return attributes.combat_rng.randf() < total


# Apply the weapon-specific crit multiplier to a base damage value.
static func apply_crit(base_damage: float, weapon: WeaponData) -> float:
	if weapon == null:
		return base_damage
	return base_damage * weapon.crit_multiplier


# Roll a dodge. Probability = DODGE attribute (percent), capped at 60%.
static func roll_dodge(attributes: AttributeSystem) -> bool:
	if attributes == null:
		return false
	var dodge_pct: float = attributes.get_attribute(GameEnums.Attribute.DODGE)
	var p: float = clampf(dodge_pct / 100.0, 0.0, 0.6)
	return attributes.combat_rng.randf() < p


# One armor point adds 6% effective health. Preserve fractional damage for small hits.
static func apply_armor(damage: float, armor: float) -> float:
	if damage <= 0.0:
		return 0.0
	return damage / (1.0 + armor * 0.06) if armor >= 0 else damage * (1.0 - armor * 0.06)


# Roll a life-steal trigger. Probability = LIFE_STEAL attribute (percent).
static func roll_life_steal(attributes: AttributeSystem) -> bool:
	if attributes == null:
		return false
	var ls_pct: float = attributes.get_attribute(GameEnums.Attribute.LIFE_STEAL)
	var p: float = clampf(ls_pct / 100.0, 0.0, 1.0)
	if p <= 0.0:
		return false
	return attributes.combat_rng.randf() < p


# Full attack pipeline. Order:
#   1) dodge check (attacker bypassed if defender dodges)
#   2) base damage
#   3) crit roll & multiplier
#   4) armor mitigation
#   5) life-steal roll
# Returns a dictionary that can be wrapped by HitResult.from_dict().
static func process_attack(
	weapon: WeaponData,
	tier: int,
	attacker_attrs: AttributeSystem,
	defender_armor: float
) -> Dictionary:
	var result: Dictionary = {
		"damage": 0.0,
		"is_crit": false,
		"is_dodged": false,
		"healed": false,
		"knockback_force": 0.0,
	}

	# Dodge requires the defender's attributes; this overload only has
	# defender_armor available, so callers should evaluate dodge before
	# invoking this method (or use process_attack_vs which handles it).
	var base_damage: float = calculate_damage(weapon, tier, attacker_attrs)

	var is_crit: bool = roll_crit(weapon, tier, attacker_attrs)
	if is_crit:
		base_damage = apply_crit(base_damage, weapon)
	result.is_crit = is_crit

	var final_damage: float = apply_armor(base_damage, defender_armor)
	result.damage = final_damage

	result.healed = roll_life_steal(attacker_attrs)

	if weapon != null:
		var t := _tier_index(weapon, tier)
		if t < weapon.knockback.size():
			result.knockback_force = weapon.knockback[t]

	return result


# Convenience wrapper that resolves a defender dodge before delegating to
# process_attack. Prefer this when both attacker and defender expose an
# AttributeSystem.
static func process_attack_vs(
	weapon: WeaponData,
	tier: int,
	attacker_attrs: AttributeSystem,
	defender_attrs: AttributeSystem
) -> Dictionary:
	if defender_attrs != null and roll_dodge(defender_attrs):
		return {
			"damage": 0.0,
			"is_crit": false,
			"is_dodged": true,
			"healed": false,
			"knockback_force": 0.0,
		}
	var defender_armor: float = 0.0
	if defender_attrs != null:
		defender_armor = defender_attrs.get_attribute(GameEnums.Attribute.ARMOR)
	return process_attack(weapon, tier, attacker_attrs, defender_armor)


# Theoretical sustained DPS.
# DPS = average_damage / effective_cooldown
# average_damage = base_damage * (1 + crit_chance * (crit_mul - 1))
# effective_cooldown = base_cooldown / (1 + ATTACK_SPEED% / 100)
static func calculate_dps(weapon: WeaponData, tier: int, attributes: AttributeSystem) -> float:
	if weapon == null or attributes == null:
		return 0.0
	var t := _tier_index(weapon, tier)
	var base_damage: float = calculate_damage(weapon, tier, attributes)

	var weapon_crit: float = 0.0
	if t < weapon.crit_chance.size():
		weapon_crit = weapon.crit_chance[t]
	var attr_crit_pct: float = attributes.get_attribute(GameEnums.Attribute.CRIT_CHANCE)
	var crit_p: float = clampf(weapon_crit + attr_crit_pct / 100.0, 0.0, 1.0)

	var avg_damage: float = base_damage * (1.0 + crit_p * (weapon.crit_multiplier - 1.0))

	return avg_damage / cooldown(weapon, tier, attributes)
