# godot --headless --fixed-fps 60 --script res://tests/melee_burst_cost.gd
# 真实物理重叠固定后回放六件武器同帧接触，含本体、子受击区、空投和道具连携。
extends SceneTree

const MIX := ["tesla_coil", "storm_lantern", "hammer", "circular_saw", "frost_bell", "fist"]
const LIGHTNING := ["tesla_coil", "storm_lantern"]
const WARM := 10
const ROUNDS := 90

class Parcel extends Area2D:
	var current_hp := 1000000.0
	var hits := 0

	func take_damage(amount: float) -> void:
		current_hp -= amount
		hits += 1


var stage := Node2D.new()
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var fx
var enemies := []
var parcel := Parcel.new()
var history := PackedInt32Array()
var amounts := PackedFloat64Array()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures <= 6:
			push_error(reason)


func _record(amount: float, index: int) -> void:
	var target = enemies[index]
	history.append(index)
	amounts.append(amount)
	fx.record(target, target.impact_source, amount)


func _swing(id: String, x := 0.0):
	var attack = load("res://scenes/weapons/melee_attack.tscn").instantiate()
	attack.position.x = x
	stage.add_child(attack)
	attack.set_physics_process(false)
	attack.setup(Vector2.RIGHT, db.get_weapon_by_id(id), 3, attrs)
	return attack


func _run() -> void:
	root.add_child(stage)
	current_scene = stage
	fx = load("res://scripts/combat/item_strikes.gd").new()
	for node in [db, attrs, fx, parcel]:
		stage.add_child(node)
	attrs.add_modifier("test", GameEnums.Attribute.RANGE, 80)
	attrs.add_modifier("test", GameEnums.Attribute.CRIT_CHANCE, 20)
	parcel.add_to_group("snack_trees")
	parcel.collision_layer = 2
	parcel.position = Vector2(15, 0)
	var col := CollisionShape2D.new()
	col.shape = CircleShape2D.new()
	parcel.add_child(col)
	var template := load("res://scenes/enemies/enemy_base.tscn")
	var rng := RandomNumberGenerator.new()
	rng.seed = 219
	var data := EnemyData.new()
	for i in 64:
		var e = template.instantiate()
		stage.add_child(e)
		e.setup(data, 0, 19, rng)
		e.set_physics_process(false)
		e.current_hp = 1000000.0
		e.position = Vector2(i % 9 - 4, floori(i / 9.0) - 3) * 23 if i < 63 else Vector2(900, 0)
		e.damaged.connect(_record.bind(i))
		enemies.append(e)
	# 等距的四个目标中，一个仅有子受击区，一个仅有本体，其余两个同时接触。
	enemies[22].collision_layer = 8
	enemies[32].get_node("HurtboxArea").collision_layer = 0
	var mixed := MIX.map(func(id): return _swing(id))
	var bolts := []
	for i in 6:
		bolts.append(_swing(LIGHTNING[i % 2]))
	var single = _swing("storm_lantern", 900)
	var empty = _swing("tesla_coil", 1800)
	for frame in 3:
		await physics_frame
	single._resolve_hits()
	empty._resolve_hits()
	_check(history == PackedInt32Array([63]) and empty._bolt_ends.is_empty(), "single and empty")
	# 仍在物理重叠列表里的退场敌人不得占用电弧名额。
	enemies[31].queue_free()
	_measure("mixed", mixed)
	_measure("bolts", bolts)
	_check(enemies[31].current_hp == 1000000, "queued enemy skipped")
	print("Melee burst failures: ", failures)
	quit(int(failures != 0))


func _targets(attack) -> Array:
	if attack.weapon.id in LIGHTNING:
		# 中央退场后，四个轴向最近，其次取四个对角里场景顺序最早的两个。
		return [22, 30, 32, 40] if attack.weapon.id == "tesla_coil" else [22, 30, 32, 40, 21, 23]
	var order := {}
	for body in attack.get_overlapping_bodies():
		if not body.is_queued_for_deletion():
			order[enemies.find(body)] = true
	for area in attack.get_overlapping_areas():
		if area != parcel and not area.get_parent().is_queued_for_deletion():
			order[enemies.find(area.get_parent())] = true
	# enemies 按入场顺序保存，排序去重后的索引即可独立核对普通近战。
	var indices := order.keys()
	indices.sort()
	return indices


func _measure(label: String, attacks: Array) -> void:
	var gear := []
	var items := []
	for id in ItemData.STRIKERS + ItemData.ASSISTS:
		items.append(db.get_item_by_id(id))
	var order := PackedInt32Array()
	var sources := []
	for a in attacks:
		gear.append({"data":a.weapon, "tier":3})
		for index in _targets(a):
			order.append(index)
			sources.append(a)
	fx.begin(219, 19, gear, items)
	var oracle := RandomNumberGenerator.new()
	oracle.seed = 819
	attrs.combat_rng.seed = 819
	var times := PackedInt64Array()
	for frame in WARM + ROUNDS:
		history.clear()
		amounts.clear()
		parcel.hits = 0
		for a in attacks:
			a._bolt_ends.clear()
		var start := Time.get_ticks_usec()
		for a in attacks:
			a._resolve_hits()
		var elapsed := Time.get_ticks_usec() - start
		_check(history == order and parcel.hits == 6, label + " dedup, order and parcel")
		if frame >= WARM:
			times.append(elapsed)
		for i in sources.size():
			var a = sources[i]
			var crit := oracle.randf() < float(a.crit_chance_total)
			_check(i < amounts.size() and amounts[i] == a.damage * (a.crit_multiplier if crit else 1.0), "critical damage")
		var expected := order.duplicate()
		var followup_damage := PackedFloat64Array()
		for strike in fx._families:
			if strike.age > 0:
				continue
			var sorted := []
			for i in 63:
				if i != 31 and strike.origin.distance_to(enemies[i].position) <= fx.REACH[strike.family]:
					sorted.append(i)
			sorted.sort_custom(func(a, b):
				var da: float = strike.origin.distance_squared_to(enemies[a].position)
				var other_distance: float = strike.origin.distance_squared_to(enemies[b].position)
				return a < b if da == other_distance else da < other_distance)
			for index in sorted.slice(0, ItemData.STRIKE_LIMIT[strike.family]):
				expected.append(index)
				followup_damage.append(strike.damage)
		fx._physics_process(0.78)
		_check(not followup_damage.is_empty() and amounts.slice(order.size()) == followup_damage, label + " follow-up damage")
		_check(history == expected and attrs.combat_rng.state == oracle.state, label + " follow-up order and RNG")
	times.sort()
	print("COST %s contacts=%d rounds=%d median_us=%d p95_us=%d" % [
			label, order.size(), ROUNDS, times[ROUNDS / 2], times[ceili(ROUNDS * 0.95) - 1]])
