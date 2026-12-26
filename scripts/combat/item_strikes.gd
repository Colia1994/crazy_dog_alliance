extends Node2D

# 每系一条独立连击计数。只在触发时找目标，动画不创建子节点或计时器。
const F := WeaponData.DamageScaling
const DELAY := [0.075, 0.085, 0.15, 0.12]
const REACH := [69.0, 188.0, 84.0, 96.0]
const FORCE := [90.0, 35.0, 45.0, 140.0]
const FADE := 0.17

class Strike:
	var family: int
	var rng := RandomNumberGenerator.new()
	var assist: int
	var remaining: int
	var age := ItemData.STRIKE_COOLDOWN
	var origin: Vector2
	var axis: Vector2
	var damage: float
	var bounce: EnemyBase
	var end: Vector2

	func reset_hits() -> void:
		remaining = rng.randi_range(ItemData.STRIKE_MIN, ItemData.STRIKE_MAX) - assist


var _families: Array[Strike] = []
var _sources := {}
var _cap: float


func _ready() -> void:
	z_index = -2 # 留出上层的敌人、施法预警和血条。
	set_physics_process(false)


func clear() -> void:
	_sources.clear()
	_families.clear()
	set_physics_process(false)
	queue_redraw()


func begin(run_seed: int, wave: int, weapons: Array, items: Array) -> void:
	clear()
	_cap = ItemData.STRIKE_BASE_CAP + wave
	for f in ItemData.STRIKERS.size():
		if BuildRules.owned_count(items, ItemData.STRIKERS[f]) == 0:
			continue
		var s: Strike
		for slot in weapons:
			if slot.data.damage_scaling == f:
				if not s:
					s = Strike.new()
				_sources[slot.data.id] = s
		if not s:
			continue
		s.family = f
		s.rng.seed = hash([run_seed, "followup", wave, f])
		s.assist = int(BuildRules.owned_count(items, ItemData.ASSISTS[f]) > 0)
		s.reset_hits()
		_families.append(s)


func record(enemy: EnemyBase, source: String, amount: float) -> void:
	var s: Strike = _sources.get(source)
	if not s or s.age < ItemData.STRIKE_COOLDOWN or amount <= 0:
		return
	s.remaining -= 1
	if s.remaining > 0:
		return
	# 在原命中的伤害信号里只记录，等下一次实际接触再结算，避免死亡/掉落重入。
	s.reset_hits()
	s.age = 0.0
	s.origin = enemy.global_position
	s.axis = enemy.impact_direction if enemy.impact_direction != Vector2.ZERO else Vector2.RIGHT
	s.damage = clampf(roundf(amount * ItemData.STRIKE_PERCENT[s.family] * 0.01), 1.0, _cap)
	if s.family == F.RANGED_DMG:
		# 优先折向相邻目标。只剩单体时，光束从侧面折回，仍需目标存活。
		var others := _nearest(s, enemy)
		s.bounce = others[0] if not others.is_empty() else enemy
		s.end = s.bounce.global_position
	set_physics_process(true)
	queue_redraw()


func _nearest(s: Strike, exclude: EnemyBase = null) -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	var limit: int = ItemData.STRIKE_LIMIT[s.family]
	# 只记最近的 1–3 个距离。满额后缩短查询半径，等距保留原先组内顺序。
	var distances: Array[float] = []
	var cutoff_sq: float = REACH[s.family] * REACH[s.family]
	for node in get_tree().get_nodes_in_group("enemies"):
		var target := node as EnemyBase
		if not target or target == exclude or target.current_hp <= 0 or target.is_queued_for_deletion():
			continue
		var d := s.origin.distance_squared_to(target.global_position)
		if d > cutoff_sq:
			continue
		var at := result.size()
		while at > 0 and d < distances[at - 1]:
			at -= 1
		if at < limit:
			if result.size() == limit:
				result.pop_back()
				distances.pop_back()
			result.insert(at, target)
			distances.insert(at, d)
			if result.size() == limit:
				cutoff_sq = distances[limit - 1]
	return result


func _physics_process(delta: float) -> void:
	var running := false
	var redraw := false
	for s in _families:
		if s.age >= ItemData.STRIKE_COOLDOWN:
			continue
		var delay: float = DELAY[s.family]
		redraw = redraw or s.age < delay + FADE
		var pending := s.age < delay
		s.age += delta
		running = running or s.age < ItemData.STRIKE_COOLDOWN
		if not pending:
			continue
		if s.family == F.RANGED_DMG and is_instance_valid(s.bounce):
			s.end = s.bounce.global_position
		if s.age >= delay:
			_contact(s)
	if redraw:
		queue_redraw()
	set_physics_process(running)


func _contact(s: Strike) -> void:
	if s.family == F.RANGED_DMG:
		if is_instance_valid(s.bounce) and not s.bounce.is_queued_for_deletion() and s.bounce.current_hp > 0:
			_hit(s, s.bounce)
		s.bounce = null
	else:
		for target in _nearest(s):
			_hit(s, target)


func _hit(s: Strike, target: EnemyBase) -> void:
	var dir := s.origin.direction_to(target.global_position)
	if dir == Vector2.ZERO:
		dir = s.axis
	if s.family == F.ENGINEERING:
		dir = -dir
	target.take_weapon_hit(s.damage, dir, FORCE[s.family], false, ItemData.STRIKERS[s.family])


func _draw() -> void:
	for s in _families:
		var delay: float = DELAY[s.family]
		if s.age >= delay + FADE:
			continue
		var t := minf(1.0, s.age / delay)
		var fade := maxf(0, (s.age - delay) / FADE)
		var ink := Color(ItemData.STRIKE_COLORS[s.family], 0.88 * (1 - fade))
		var center := to_local(s.origin)
		var radius: float = REACH[s.family]
		match s.family:
			F.MELEE_DMG:
				var a := s.axis.angle() - 1.1 + t * 0.5
				for i in 3:
					var r := radius * (0.48 + i * 0.18 + fade * 0.14)
					draw_arc(center, r, a - 0.7 + fade, a + 2.0 * t, 18, ink, 3 - fade * 2, true)
			F.RANGED_DMG:
				var end := to_local(s.end)
				var bend := center.lerp(end, 0.45) + s.axis.rotated(1.95) * 32
				var tip := center.lerp(bend, t * 2) if t < 0.5 else bend.lerp(end, t * 2 - 1)
				draw_line(center.lerp(bend, fade), tip if t < 0.5 else bend, ink, 2.5, true)
				if t > 0.5:
					draw_line(bend, tip, ink, 2.5, true)
				draw_circle(tip, 4.0 - fade * 3, ink)
			F.ELEMENTAL_DMG:
				var r := radius * (0.19 + 0.81 * t * t + fade * 0.1)
				draw_circle(center, r, Color(ink, ink.a * 0.10))
				draw_arc(center, r, 0, TAU, 36, ink, 3.0, true)
				for i in 7:
					var dir := Vector2.from_angle(i * TAU / 7 + s.axis.angle())
					draw_line(center + dir * r * 0.68, center + dir * r, ink, 2.5)
			F.ENGINEERING:
				var r := radius * (1 - 0.78 * t + fade * 0.1)
				for i in 6:
					var a := i * TAU / 6.0 + t * 0.7
					draw_arc(center, r, a - 0.29, a + 0.29, 8, ink, 3.0, true)
					var dir := Vector2.from_angle(a)
					draw_line(center + dir * r, center + dir * (r + 7), ink, 4.5)
