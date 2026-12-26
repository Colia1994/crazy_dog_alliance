extends Node2D

# 时间、碰撞与销毁由空投本体管理。按同一进度采样可复现，掉帧也会落在准星中心。
const Art := preload("res://scripts/utils/snack_tree_art.gd")
const RELEASE := 0.23
const TOUCHDOWN := 0.86
const DROP_HEIGHT := 108.0
const FOOT := 28.0

var _parcel: Texture2D
var _wind: float
var _progress := 0.0
var _canopy := Transform2D.IDENTITY
var _case := Transform2D.IDENTITY
var _land := 0.0


func setup(kind: int, wind: float) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_parcel = Art.texture(kind)
	_wind = clampf(wind, -1.0, 1.0)
	sample(0.0)


func sample(progress: float) -> void:
	_progress = clampf(progress, 0.0, 1.0)
	var fall := clampf(inverse_lerp(RELEASE, TOUCHDOWN, _progress), 0.0, 1.0)
	_land = maxf(inverse_lerp(TOUCHDOWN, 1.0, _progress), 0.0)
	# 伞先接风，箱子稍后跟随。触地前绳摆逐渐减弱，落点始终与判定对齐。
	var wave := fall * TAU + _wind
	var sway := sin(wave) * (1.0 - fall)
	var drift := _wind * 44.0 * (1.0 - fall) + 14.0 * sway
	var height := DROP_HEIGHT * (1.0 - fall) * (1.0 + 0.22 * fall)
	var pull := (cos(wave) * 12.0 + _wind * 7.0) * (1.0 - fall)
	var fold := smoothstep(0.0, 0.82, _land)
	var sail := Vector2(drift + pull + _wind * fold * 28.0, -height - 72.0 + fold * 22.0)
	_canopy = Transform2D(pull * 0.008 + _wind * fold * 0.4,
			Vector2(1.0 - fold * 0.33, 1.0 - fold * 0.84), 0.0, sail)
	# 压扁时贴住地面，回弹时才有高度。最后一帧与可击中的静态包裹完全重合。
	var squash := sin(_land * TAU) * (1.0 - _land) * 0.25
	var bounce := 5.0 * sin(PI * clampf((_land - 0.33) / 0.67, 0.0, 1.0))
	var center := Vector2(drift, -height + FOOT * squash - bounce)
	_case = Transform2D(-sway * 0.19, Vector2(1.0 + squash, 1.0 - squash), 0.0, center)
	queue_redraw()


func _draw() -> void:
	if not _parcel:
		return
	if _progress < 1.0:
		var pulse := 1.0 + 0.075 * sin(_progress * TAU * 2.0)
		var pad := Art.pad()
		draw_set_transform(Vector2(0, 17), 0.0, Vector2.ONE * pulse)
		draw_texture(pad, -pad.get_size() / 2, Color(Color.WHITE, 1.0 - _land))
	if _progress <= RELEASE:
		return
	draw_set_transform(Vector2.ZERO)
	var visible_fraction := smoothstep(RELEASE, RELEASE + 0.08, _progress)
	var sail_alpha := visible_fraction * (1.0 - smoothstep(0.04, 0.82, _land))
	if sail_alpha > 0.0:
		var sail := Art.canopy()
		var rope := Color(Color("fff4d8"), sail_alpha * 0.88)
		for side in range(-1, 2, 2):
			var anchor := _case * Vector2(17 * side, -21)
			draw_line(anchor, _canopy * Vector2(42 * side, 17), rope, 1.8, true)
			draw_line(anchor, _canopy * Vector2(22 * side, 17), rope, 1.4, true)
		draw_set_transform_matrix(_canopy)
		draw_texture(sail, -sail.get_size() / 2, Color(Color.WHITE, sail_alpha))
	if _land > 0 and _land < 1:
		draw_set_transform(Vector2.ZERO)
		var spread := 1.0 - (1.0 - _land) * (1.0 - _land)
		for side in range(-1, 2, 2):
			var puff := Vector2(side * (23 + 21 * spread), FOOT - 6 * spread)
			draw_circle(puff, 3 + 4 * spread, Color(Color("ffefd4"), (1.0 - _land) * 0.72))
			draw_circle(puff + Vector2(10 * side, -10 * spread), 3, Color(Color("ffe9ac"), 1.0 - _land))
	draw_set_transform_matrix(_case)
	draw_texture(_parcel, -_parcel.get_size() / 2, Color(Color.WHITE, visible_fraction))
