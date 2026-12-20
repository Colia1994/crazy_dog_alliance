extends SceneTree

# godot --headless --script res://tests/fixed_gear.gd -- /path/to/samples.json
# Each sample is a BUILD record with a unique id. Its final stats already include
# passives and items. Only the local weapon definitions vary across revisions.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open(args[0], FileAccess.READ) if args.size() == 1 else null
	var samples: Variant = JSON.parse_string(file.get_as_text()) if file else null
	if not samples is Array or samples.is_empty():
		printerr("Expected a JSON file containing a nonempty array of BUILD samples")
		quit(2)
		return
	var db := ItemDatabase.new()
	var attrs := AttributeSystem.new()
	root.add_child(db)
	root.add_child(attrs)
	var results := {}
	for i in samples.size():
		var sample: Variant = samples[i]
		var result := _measure(sample, db, attrs) if sample is Dictionary else {}
		if result.is_empty() or results.has(result.id):
			printerr("Invalid sample or duplicate id at index ", i)
			quit(2)
			return
		results[result.id] = result
	for result in results.values():
		print("FIXED ", JSON.stringify(result))
	quit()


func _measure(sample: Dictionary, db: ItemDatabase, attrs: AttributeSystem) -> Dictionary:
	for key in ["id", "build"]:
		if not sample.get(key) is String or sample[key].strip_edges().is_empty():
			return {}
	if not sample.get("stats") is Dictionary or sample.stats.size() != AttributeSystem.BASE_VALUES.size():
		return {}
	attrs.reset()
	for attr in AttributeSystem.BASE_VALUES:
		var value: Variant = sample.stats.get(str(attr))
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(value):
			return {}
		attrs.add_modifier("snapshot", attr, value - AttributeSystem.BASE_VALUES[attr])
		if attrs.get_attribute(attr) != value:
			return {}

	if not sample.get("weapons") is Array or sample.weapons.size() not in range(1, 7):
		return {}
	var total := 0.0
	var extra := 0.0
	for slot in sample.weapons:
		if not slot is String:
			return {}
		var parts: PackedStringArray = slot.split(":")
		if parts.size() != 2:
			return {}
		var tier := ["T1", "T2", "T3", "T4"].find(parts[1])
		var weapon := db.get_weapon_by_id(parts[0])
		if tier < 0 or weapon == null:
			return {}
		var dps := DamageCalculator.calculate_dps(weapon, tier, attrs)
		total += dps
		if weapon.id == "shotgun":
			extra += 2.0 * dps
	if not is_finite(total + extra):
		return {}
	return {"id":sample.id, "build":sample.build, "dps":total, "dps_max":total + extra}
