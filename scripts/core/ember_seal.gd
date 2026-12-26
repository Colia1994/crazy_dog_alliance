class_name EmberSeal
extends Node2D

const Incoming := preload("res://scripts/combat/incoming_hit.gd")

# 首领持有并推进计时。点燃后留在地面，位置与父节点的移动无关。
const RADIUS := 108.0
const WARNING := 1.1
const INTERVAL := 0.6
const PULSES := 8
# 只有预警结束的瞬间重击。后续误入仍从低热开始，出圈不会重置首爆。
const IGNITION_MULTIPLIER := 3
const HEAT_MULTIPLIERS := [0.5, 1.0, 2.0, 4.0, 5.0]

var heat := 0
var _remaining := 0
var _until_pulse := 0.0


func ignite(point: Vector2) -> void:
	top_level = true
	z_index = -1
	global_position = point
	_remaining = PULSES
	_until_pulse = WARNING
	heat = 0
	show()
	queue_redraw()


func is_warning() -> bool:
	return _remaining == PULSES


func is_lingering() -> bool:
	return _remaining == 0 and heat == HEAT_MULTIPLIERS.size()


func is_active() -> bool:
	return _remaining > 0 or is_lingering()


func contains_point(point: Vector2) -> bool:
	return is_active() and global_position.distance_squared_to(point) <= RADIUS * RADIUS


func tick(delta: float, victim: Node2D, power: int) -> void:
	if not is_active():
		return
	# 两次爆发之间短暂离开也会散热。闪避、护甲和无敌帧仍由角色处理。
	var inside := is_instance_valid(victim) and contains_point(victim.global_position)
	if not inside:
		if is_lingering():
			cancel()
			return
		heat = 0
	_until_pulse -= delta
	while _until_pulse <= 1e-8 and is_active():
		_remaining = maxi(0, _remaining - 1)
		_until_pulse += INTERVAL
		if inside:
			heat = mini(HEAT_MULTIPLIERS.size(), heat + 1)
			var ignition := _remaining == PULSES - 1
			var amount := power * IGNITION_MULTIPLIER if ignition else ceili(power * HEAT_MULTIPLIERS[heat - 1])
			Incoming.apply(victim, amount, &"ignition" if ignition else &"burn", ignition)
		# 末次脉冲仍在满热区才会续燃，闪避不清热，跨出边界立即熄灭。
		if not is_active():
			cancel()
	queue_redraw()


func cancel() -> void:
	_remaining = 0
	_until_pulse = 0.0
	heat = 0
	hide()


func _draw() -> void:
	if not is_active():
		return
	var edge := Color("#ff6347")
	if is_warning():
		var progress := 1.0 - _until_pulse / WARNING
		edge = Color("#ffcb57").lerp(Color("#ff4558"), progress)
		draw_circle(Vector2.ZERO, RADIUS, Color(edge, 0.12 + progress * 0.15), true, -1.0, true)
		draw_arc(Vector2.ZERO, maxf(1.0, RADIUS * (1.0 - progress)), 0, TAU, 64, Color("#ffe9a8"), 2, true)
		_draw_exit_arrows(progress, edge)
	else:
		var pulse := _until_pulse / INTERVAL
		var flare := pow(pulse, 3.0)
		draw_circle(Vector2.ZERO, RADIUS, Color(0.54 + 0.35 * flare, 0.09, 0.08, 0.54), true, -1.0, true)
		_draw_fissures(flare)
		if is_lingering():
			_draw_exit_arrows(1.0 - pulse, Color("#fff4b9"))
		draw_arc(Vector2.ZERO, RADIUS * pulse, 0, TAU, 64, Color(1.0, 0.82, 0.4, 0.45), 2, true)
		for i in _remaining:
			var start := -PI / 2 + i * TAU / (PULSES - 1)
			draw_arc(Vector2.ZERO, RADIUS - 7, start, start + 0.76, 12, Color("#ffbd54"), 3, true)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 72, Color("#251229"), 7, true)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 72, edge, 3, true)


func _draw_exit_arrows(progress: float, color: Color) -> void:
	for i in 4:
		draw_set_transform(Vector2.ZERO, PI * 0.5 * i)
		var tip := Vector2(lerpf(RADIUS - 36.0, RADIUS - 10.0, progress), 0)
		draw_polyline(PackedVector2Array([tip + Vector2(-10,-8), tip, tip + Vector2(-10,8)]), color, 4, true)
	draw_set_transform(Vector2.ZERO)


func _draw_fissures(flare: float) -> void:
	# 固定裂纹只随脉冲亮暗变化，不消耗战斗随机序列。
	var hot := Color("#ff8b32").lerp(Color("#fff4b9"), flare)
	for i in 6:
		draw_set_transform(Vector2.ZERO, i * TAU / 6, Vector2(1, 1 if i % 2 == 0 else -1))
		var crack := PackedVector2Array([Vector2(10,0), Vector2(27,9), Vector2(35,1),
			Vector2(46,6), Vector2(56,-7), Vector2(73,-10)])
		draw_polyline(crack, Color("#da3a23"), 6, true)
		draw_polyline(crack, hot, 2, true)
		draw_line(Vector2(46,6), Vector2(52,20), hot, 2, true)
	draw_set_transform(Vector2.ZERO)
