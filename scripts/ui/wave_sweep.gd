extends Control

# 回收和发奖相互独立。保留实际落点，不把已销毁的 Area2D 或每颗的 Tween 带入整备页。
signal finished
const A := preload("res://scripts/ui/arcade.gd")
const GOLD := Color("ffda77")
const BLUE := Color("78ebff")
const HOLD := 0.16
const PULL_BACK := 0.71
const START := 0.59
const END := 1.54
const DURATION := 1.88
const EMPTY_DURATION := 0.90
const LIMIT := 96

class Flight:
	var origin: Vector2
	var kind: int
	var amount: int
	var start: float
	var end: float
	var bend: float
	var arrived := false

var _flights: Array[Flight] = []
var _retiring: Array[Dictionary] = []
var _actor: PlayerController
var _camera: Camera2D
var _focus := Vector2.ZERO
var _elapsed := 0.0
var _paid := Vector2i.ZERO
var _total := Vector2i.ZERO
var _title: Label
var _bonus: Label
var _money: Label
var _xp: Label
var _ticket := Control.new()
var _rewards := Control.new()
var _dot: Texture2D
var _icons: Array[Texture2D] = []
var _skyline: Node2D


func _ready() -> void:
	process_mode = PROCESS_MODE_WHEN_PAUSED
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)
	hide()
	_dot = SpriteGenerator.battle.disc
	_icons = [SpriteGenerator.battle.drop_material, SpriteGenerator.battle.drop_xp]
	add_child(_ticket)
	_title = A.label(_ticket, "", Rect2(-315, 6, 296, 64), 36, GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	_bonus = A.label(_ticket, "", Rect2(260, 9, 165, 60), 26, A.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_ticket.add_child(_rewards)
	A.icon(_rewards, _icons[0], Rect2(18, 20, 38, 38))
	A.icon(_rewards, _icons[1], Rect2(164, 20, 38, 38))
	_money = A.label(_rewards, "", Rect2(62, 9, 110, 60), 32, GOLD)
	_xp = A.label(_rewards, "", Rect2(207, 9, 110, 60), 32, BLUE)


func begin(wave: int, dog: PlayerController, camera: Camera2D, drops: Array[Node]) -> void:
	_actor = dog
	_camera = camera
	_focus = camera.global_position
	_title.text = "击败首领！" if WaveData.has_boss(wave) else "第 %02d 波  守住了！" % wave
	_elapsed = 0
	_paid = Vector2i.ZERO
	_total = Vector2i.ZERO
	# 大量掉落时按 8×6 格和种类汇成一束。每一格保留原落点的重心和完整金额。
	var groups := {}
	for drop in drops:
		if not drop is DropItem or drop.is_queued_for_deletion():
			continue
		var kind: int = drop.drop_type
		if kind == DropItem.DropType.CHEST:
			var box := Flight.new()
			box.kind = kind
			box.origin = drop.global_position
			_flights.append(box)
			continue
		if kind not in [DropItem.DropType.MATERIAL, DropItem.DropType.XP]:
			continue
		var start: Vector2 = drop.global_position
		var cell := ((start - dog.field.position) / dog.field.size * Vector2(8, 6)).floor().clamp(Vector2.ZERO, Vector2(7, 5))
		var key := Vector3i(int(cell.x), int(cell.y), kind)
		_total[kind] += drop.value
		if drops.size() > LIMIT and groups.has(key):
			var group: Flight = groups[key]
			group.amount += drop.value
			group.origin = group.origin.lerp(start, float(drop.value) / maxi(group.amount, 1))
			continue
		var f := Flight.new()
		f.origin = start
		f.kind = kind
		f.amount = drop.value
		_flights.append(f)
		groups[key] = f
	for i in _flights.size():
		var f := _flights[i]
		var dist := f.origin.distance_to(dog.global_position)
		var span := minf(1, dist / 1650.0)
		var stagger := (i * 17 % 31) / 30.0
		f.start = START + 0.20 * stagger + 0.04 * f.kind
		f.end = minf(END, f.start + 0.43 + span * 0.30)
		f.bend = minf(dist * 0.19, 128) * (-1.0 if f.kind else 1.0)
	# 撤离只收起敌人原来的姿态，不制造额外击杀和战利品。
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var art := enemy.get_node_or_null("Sprite2D") as Sprite2D
		if art and art.texture:
			var pose := art.global_transform
			if art.flip_h:
				pose.x *= -1.0
			_retiring.append({"pose": pose, "texture": art.texture})
	if not _flights.is_empty() and dog.field != ArenaBorder.FIELD:
		if not _skyline:
			_skyline = preload("res://scripts/ui/roof_distance.gd").new()
			dog.get_parent().add_child(_skyline)
		_skyline.show()
	_rewards.visible = _total != Vector2i.ZERO
	show_harvest(0)
	_money.text = "..." if _total.x else "+0"
	_xp.text = "..." if _total.y else "+0"
	_ticket.position = Vector2(size.x / 2, -78)
	set_process(true)
	show()
	queue_redraw()


func show_harvest(amount: int) -> void:
	_bonus.visible = amount > 0
	_bonus.text = "收获 +%d" % amount
	_title.position.x = -315 if _rewards.visible or _bonus.visible else -_title.size.x / 2
	_bonus.position.x = 297 if _rewards.visible else 42
	_rewards.position.x = -35 if _bonus.visible else 0


func reset() -> void:
	hide()
	set_process(false)
	_flights.clear()
	_retiring.clear()
	if _camera:
		_camera.frame_roof(0, _focus)
		_camera = null
	if _skyline:
		_skyline.hide()


func finish() -> void:
	if not visible:
		return
	reset()
	finished.emit()


func _process(delta: float) -> void:
	_elapsed += delta
	var duration := EMPTY_DURATION if _flights.is_empty() else DURATION
	if _elapsed >= duration:
		finish()
		return
	if _elapsed > HOLD:
		_actor._animate(delta, Vector2.ZERO)
		if not _flights.is_empty() and _actor.field != ArenaBorder.FIELD:
			_camera.frame_roof(smoothstep(HOLD, PULL_BACK, _elapsed), _focus)
	if _elapsed > 0.38:
		_retiring.clear()
	var before := _paid
	for f in _flights:
		if not f.arrived and _elapsed >= f.end:
			f.arrived = true
			if f.kind != DropItem.DropType.CHEST:
				_paid[f.kind] += f.amount
	if _paid.x != before.x:
		_money.text = "+%d" % _paid.x
	if _paid.y != before.y:
		_xp.text = "+%d" % _paid.y
	var shift := -58 if _bonus.visible and _rewards.visible else 0
	_ticket.position = Vector2(roundf(size.x / 2) + shift, -78 * (1.0 - smoothstep(0, 0.23, _elapsed)))
	queue_redraw()


func _draw() -> void:
	var view := get_viewport().canvas_transform
	var dog := view * _actor.global_position
	var retreat := smoothstep(HOLD, 0.38, _elapsed)
	for ghost in _retiring:
		var pose: Transform2D = view * ghost.pose
		pose.origin.y -= retreat * 17
		draw_set_transform_matrix(pose.scaled_local(Vector2(1 + retreat * 0.14, 1 - retreat)))
		draw_texture(ghost.texture, -ghost.texture.get_size() * 0.5, Color(1, 1, 1, 1 - retreat))
	draw_set_transform(Vector2.ZERO)
	if not _flights.is_empty():
		_draw_flights(view, dog)
	# 结算条替换倒计时，给边线上的主角让出整片战场。
	var duration := EMPTY_DURATION if _flights.is_empty() else DURATION
	var shade := smoothstep(duration - 0.17, duration, _elapsed)
	if shade > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(A.INK, 0.68 * shade))
	var y := _ticket.position.y
	draw_rect(Rect2(0, y, size.x, 78), Color("19162f"))
	var cx := size.x * 0.5
	draw_line(Vector2(0, y + 77), Vector2(size.x, y + 77), Color("8d6852"), 2)
	var spread := 214.0
	if _rewards.visible or _bonus.visible:
		var divider := _ticket.position.x - (28 if _bonus.visible else 9)
		draw_line(Vector2(divider, y + 18), Vector2(divider - 6, y + 60), Color("675279"), 3, true)
		spread = 400.0 if _bonus.visible and _rewards.visible else 336.0
	for side in [-1, 1]:
		for i in 3:
			var x: float = cx + side * (spread + i * 14)
			draw_line(Vector2(x, y + 27), Vector2(x + side * 7, y + 51), Color(GOLD, 0.8 - i * 0.25), 6, true)


func _draw_flights(view: Transform2D, dog: Vector2) -> void:
	var cue := smoothstep(0.35, 0.74, _elapsed)
	var fade := 1.0 - smoothstep(END, DURATION - 0.03, _elapsed)
	var radius := 19.0 + cue * 12.0
	draw_arc(dog, radius, 0, TAU, 48, Color(GOLD, 0.66 * cue * fade), 2.3, true)
	draw_arc(dog, radius + cue * 35, 0, TAU, 56, Color(GOLD, 0.85 * (1 - cue) * cue), 4, true)
	if _paid == _total:
		var pulse := smoothstep(END - 0.05, DURATION, _elapsed)
		draw_arc(dog, radius + pulse * 33, 0, TAU, 48, Color(A.PAPER, 0.82 * (1.0 - pulse)), 2, true)
	for f in _flights:
		if f.arrived:
			continue
		var origin := view * f.origin
		var t := clampf((_elapsed - f.start) / (f.end - f.start), 0, 1)
		var ease := t * t
		var curve := (dog - origin).orthogonal().normalized() * f.bend * _camera.zoom.x
		var pos := origin.lerp(dog, ease) + curve * (4 * ease * (1 - ease))
		var size_px := lerpf(18 * _camera.zoom.x, 21.0, cue) * (1 - smoothstep(0.86, 1, t))
		if f.kind == DropItem.DropType.CHEST:
			var box_size := Vector2.ONE * size_px * 2.25
			draw_texture_rect(DropItem.SnackTreeArt.chest(), Rect2(pos - box_size / 2, box_size), false)
			continue
		if t > 0.05:
			# 同一张图集上的圆点串，尾端逐渐变细、变淡，避免与敌方射线相混。
			var color := BLUE if f.kind else GOLD
			for j in range(5, 0, -1):
				var tail := maxf(0, t - j * 0.012)
				tail *= tail
				var prev := origin.lerp(dog, tail) + curve * (4 * tail * (1 - tail))
				var r := Vector2.ONE * (4.1 - 0.52 * j)
				draw_texture_rect(_dot, Rect2(prev - r, r * 2), false, Color(color, 0.84 - j * 0.14))
		var extent := Vector2.ONE * size_px
		draw_texture_rect(_icons[f.kind], Rect2(pos - extent / 2, extent), false)
