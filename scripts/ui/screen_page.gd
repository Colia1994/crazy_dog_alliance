extends Control

# 用设计尺寸摆控件，背景单独铺满整个窗口。按钮命中区域和绘制共用一个变换。
const DESIGN := Vector2(1280, 720)
var _screen_rect := Rect2(Vector2.ZERO, DESIGN)
var _covers: Array[Control] = []


# 微信返回的是逻辑像素，Godot 已经处理过 DPR 和等比拉伸。
static func margins(view: Vector2, info: Dictionary, capsule: Dictionary) -> Vector2:
	var w := float(info.get("windowWidth", 0))
	var h := float(info.get("windowHeight", 0))
	if w <= 0 or h <= 0:
		return Vector2.ZERO
	var safe = info.get("safeArea")
	var left := 0.0
	var right := 0.0
	if safe is Dictionary:
		left = clampf(safe.get("left", 0), 0, w * 0.2)
		right = clampf(w - float(safe.get("right", w)), 0, w * 0.2)
	var x := float(capsule.get("left", w))
	if x > w * 0.6 and x < w and float(capsule.get("top", 0)) < h * 0.25:
		# 微信返回的胶囊矩形不包含左侧的「更多游戏」图标，另留一个图标和间距。
		var icon := clampf(float(capsule.get("height", 32)), 28, 44)
		right = maxf(right, w - x + icon + 12)
	return Vector2(left, right) * (view.x / w)


static func insets(view: Vector2) -> Vector2:
	if OS.has_feature("web"):
		var bridge = JavaScriptBridge.get_interface("godotMiniGameBridgeV1")
		if bridge:
			var info = JSON.parse_string(bridge.getWindowInfo())
			var button = JSON.parse_string(bridge.getMenuButtonRect())
			if info is Dictionary:
				return margins(view, info, button if button is Dictionary else {})
	return Vector2.ZERO


func _fit_screen(covers: Array[Control] = []) -> void:
	_covers = covers
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = DESIGN
	get_viewport().size_changed.connect(_layout_screen)
	_layout_screen()


func _layout_screen() -> void:
	_place_page(insets(get_viewport_rect().size))


func _place_page(pad: Vector2) -> void:
	var view := get_viewport_rect().size
	# 页面内左右各保留 24px 空隙，优先平移，空间不足时再等比缩小。
	var fit := minf(1.0, (view.x - pad.x - pad.y) / (DESIGN.x - 48.0))
	scale = Vector2.ONE * fit
	var center := (view - DESIGN * fit) * 0.5
	center.x = clampf(center.x, pad.x - 24 * fit, view.x - pad.y - (DESIGN.x - 24) * fit)
	var pixels := get_viewport().get_final_transform().get_scale()
	position = (center * pixels).round() / pixels
	_screen_rect = Rect2(-position / fit, view / fit).grow(1)
	for cover in _covers:
		cover.set_anchors_preset(Control.PRESET_TOP_LEFT)
		cover.position = _screen_rect.position
		cover.size = _screen_rect.size
	queue_redraw()
