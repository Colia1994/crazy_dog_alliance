class_name HitResult
extends RefCounted

# Result of a single attack resolution produced by DamageCalculator.
# All consumers (enemies, projectiles, UI) read from this struct
# instead of unpacking raw dictionaries.

var damage: float = 0.0
var is_crit: bool = false
var is_dodged: bool = false
var healed: bool = false
var knockback_force: float = 0.0


# Build a HitResult from the dictionary returned by
# DamageCalculator.process_attack(...).
static func from_dict(data: Dictionary) -> HitResult:
	var r := HitResult.new()
	r.damage = float(data.get("damage", 0.0))
	r.is_crit = bool(data.get("is_crit", false))
	r.is_dodged = bool(data.get("is_dodged", false))
	r.healed = bool(data.get("healed", false))
	r.knockback_force = float(data.get("knockback_force", 0.0))
	return r
