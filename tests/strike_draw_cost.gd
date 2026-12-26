# godot --headless --fixed-fps 60 --script res://tests/strike_draw_cost.gd
# 同屏六把近战，在真实绘制回调里单独计时绘图命令，不包含命中结算、场景调度或 GPU。
extends SceneTree

const GROUPS := {
	"mixed": ["frost_bell", "torch", "tesla_coil", "hammer", "storm_lantern", "circular_saw"],
	"waves": ["frost_bell", "torch"],
	"saws": ["circular_saw"],
}
const WARMUP := 16
const FRAMES := 120
var attrs := AttributeSystem.new()
var db := ItemDatabase.new()
var failures := 0
var drawn := 0
var usec := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		if failures < 5:
			push_error(reason)
		failures += 1


func _run() -> void:
	root.add_child(db)
	root.add_child(attrs)
	attrs.add_modifier("test", GameEnums.Attribute.RANGE, 60)
	for label in GROUPS:
		await _measure(label, GROUPS[label])
	print("Strike draw failures: ", failures)
	quit(int(failures > 0))


func _measure(label: String, ids: Array) -> void:
	var scene := load("res://scenes/weapons/melee_attack.tscn")
	var attacks := []
	for i in 6:
		var id: String = ids[i % ids.size()]
		var swing = scene.instantiate()
		root.add_child(swing)
		swing.set_physics_process(false)
		swing.position = Vector2(160 + 270 * (i % 3), 130 + 280 * (i / 3))
		swing.setup(Vector2.from_angle(i * 2.6), db.get_weapon_by_id(id), 3, attrs)
		swing.draw.connect(_time_draw.bind(swing))
		attacks.append(swing)
	await process_frame
	for swing in attacks:
		_check(not swing._resolved and swing._strike_phase() < 0, "no contact before first physics tick")
		swing._physics_process(1.0 / 60.0)
		_check(swing._resolved and swing._strike_phase() == 0.0, "contact at phase zero")
		if swing.weapon.id in ["tesla_coil", "storm_lantern"]:
			for i in (6 if swing.weapon.id == "storm_lantern" else 4):
				swing._bolt_ends.append(Vector2.from_angle(1.9 * i) * (41.0 + i * 12))
		if swing.weapon.id == "hammer":
			swing._hammer_hit = Vector2(27, 61)
	var state := attrs.combat_rng.state
	var samples := PackedInt64Array()
	for frame in FRAMES + WARMUP:
		drawn = 0
		usec = 0
		# 复用已命中的实体，交错回放三种刷新率下的余光，不重复触发攻击。
		var hz: int = [30, 60, 120][frame % 3]
		for i in attacks.size():
			var swing = attacks[i]
			var duration: float = swing.lifetime - swing._contact_time
			var steps := ceili(duration * hz - 0.0000001)
			var tick := (frame / 3 + i * 3) % steps
			swing.elapsed = swing._contact_time + float(tick) / hz
			swing.queue_redraw()
		await process_frame
		_check(drawn == 6 and attrs.combat_rng.state == state, "six redraws without extra rolls")
		if frame >= WARMUP:
			samples.append(usec)
	for swing in attacks:
		swing.free()
	samples.sort()
	print("Strike %s x6 frames=%d median_us=%d p95_us=%d" % [
			label, FRAMES, samples[FRAMES / 2], samples[ceili(FRAMES * 0.95) - 1]])


func _time_draw(swing) -> void:
	var transform: Transform2D = swing.global_transform
	var phase: float = swing._strike_phase()
	var reach: float = swing._effect_reach
	var start := Time.get_ticks_usec()
	swing._draw()
	usec += Time.get_ticks_usec() - start
	drawn += 1
	_check(swing.global_transform == transform and swing.z_index == -2, "fixed strike transform and layer")
	_check(swing._strike_phase() == phase and swing._effect_reach == reach, "fixed animation phase and reach")
