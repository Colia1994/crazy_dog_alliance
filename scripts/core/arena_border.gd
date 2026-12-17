class_name ArenaBorder
extends Node2D

# 竞技场边框 / 地面网格的纯绘制节点。
# 竞技场尺寸固定为 1200x640，中心位于 (0, 0)。
# 由 game_scene.gd 在 _ready 中实例化并挂到场景中。

const ARENA_HALF_WIDTH: float = 600.0
const ARENA_HALF_HEIGHT: float = 320.0

const COLOR_BORDER: Color = Color("#445566")
const COLOR_GRID: Color = Color("#1E1E30")
const COLOR_FLOOR: Color = Color("#222238")
const COLOR_FLOOR_ALT: Color = Color("#252540")
const COLOR_BORDER_GLOW: Color = Color(0.27, 0.33, 0.40, 0.25)

const BORDER_WIDTH: float = 2.0
const GRID_STEP: int = 100
const CHECKER_SIZE: int = 50
const BORDER_GLOW_WIDTH: float = 3.0


func _ready() -> void:
	# 让背景 / 网格画在玩家、敌人下方。
	z_index = -10


func _draw() -> void:
	var rect := Rect2(
		-ARENA_HALF_WIDTH,
		-ARENA_HALF_HEIGHT,
		ARENA_HALF_WIDTH * 2.0,
		ARENA_HALF_HEIGHT * 2.0
	)
	# 棋盘格地板
	var cx: int = 0
	var cy: int = 0
	var start_x: int = -int(ARENA_HALF_WIDTH)
	var start_y: int = -int(ARENA_HALF_HEIGHT)
	var end_x: int = int(ARENA_HALF_WIDTH)
	var end_y: int = int(ARENA_HALF_HEIGHT)
	cy = 0
	var py: int = start_y
	while py < end_y:
		cx = 0
		var px: int = start_x
		while px < end_x:
			var tile_color: Color = COLOR_FLOOR if (cx + cy) % 2 == 0 else COLOR_FLOOR_ALT
			var tile_w: int = mini(CHECKER_SIZE, end_x - px)
			var tile_h: int = mini(CHECKER_SIZE, end_y - py)
			draw_rect(Rect2(px, py, tile_w, tile_h), tile_color, true)
			px += CHECKER_SIZE
			cx += 1
		py += CHECKER_SIZE
		cy += 1

	# 地板网格线
	var gx: int = start_x
	while gx <= end_x:
		draw_line(
			Vector2(gx, -ARENA_HALF_HEIGHT),
			Vector2(gx, ARENA_HALF_HEIGHT),
			COLOR_GRID,
			1.0
		)
		gx += GRID_STEP
	var gy: int = start_y
	while gy <= end_y:
		draw_line(
			Vector2(-ARENA_HALF_WIDTH, gy),
			Vector2(ARENA_HALF_WIDTH, gy),
			COLOR_GRID,
			1.0
		)
		gy += GRID_STEP

	# 边框内侧发光条
	var glow_rect := Rect2(
		-ARENA_HALF_WIDTH + BORDER_WIDTH,
		-ARENA_HALF_HEIGHT + BORDER_WIDTH,
		ARENA_HALF_WIDTH * 2.0 - BORDER_WIDTH * 2.0,
		ARENA_HALF_HEIGHT * 2.0 - BORDER_WIDTH * 2.0,
	)
	draw_rect(glow_rect, COLOR_BORDER_GLOW, false, BORDER_GLOW_WIDTH)

	# 外边框
	draw_rect(rect, COLOR_BORDER, false, BORDER_WIDTH)
