extends CanvasLayer

signal pause_requested

const A = preload("res://scripts/ui/arcade.gd")
var _pause: Button
var _strip := Panel.new()
var _surface := SubViewport.new()
var _display := TextureRect.new()
var _backing := ColorRect.new()
const ScreenPage := preload("res://scripts/ui/screen_page.gd")
const Toys := preload("res://scripts/economy/toy_box.gd")

# HUD 占用顶部 78px。每帧传入的血量和倒计时仅在显示值变化时刷新。
const GOLD := Color("#ffd675")
const MINT := Color("#61e3cc")
const CORAL := Color("#ff6378")
const IVORY := Color("#fff5da")
const DIM := A.DIM

var _hp_bar: Meter
var _xp_bar: Meter
var _wave_bar: Meter
var _hp_label: Label
var _level_label: Label
var _xp_label: Label
var _wave_label: Label
var _timer_label: Label
var _counters: Control
var _coin: TextureRect
var _materials_label: Label
var _kills_label: Label
var _encounter: EnemyBase
var _bearing := Polygon2D.new()
var _encounter_panel: Control
var _portrait: TextureRect
var _enemy_name: Label
var _enemy_stage: Label
var _enemy_hp: Label
var _hp_dirty := false
var _phase := -1
var _enemy_bar: Meter
var _enemy_hint: Label
var _wave_banner: Label
var _banner_tween: Tween
var _pickup_tween: Tween
var _previous_hp := -1.0
var _previous_max := -1.0
var _toy_icon: TextureRect
var _trial_hint: Label
var _toy_fill := 0
var _toy_active := false
var _seconds := -1
var _materials := -1
var _level := -1


# 血条立即反映当前值，浅色残影标示刚损失的血量。
class Meter extends Control:
	var tint: Color
	var segments: int
	var ratio := 0.0
	var trail := 0.0
	var _afterglow: Tween

	func set_fill(target: float, show_loss := false) -> void:
		target = clampf(target, 0.0, 1.0)
		if is_equal_approx(target, ratio):
			return
		if _afterglow != null:
			_afterglow.kill()
		if show_loss and target < ratio:
			_afterglow = create_tween()
			_afterglow.tween_method(_set_trail, trail, target, 0.32).set_delay(0.06)
		else:
			trail = target
		ratio = target
		queue_redraw()

	func _set_trail(value: float) -> void:
		trail = value
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size).grow(2), Color("#0f0b1c"))
		draw_rect(Rect2(Vector2.ZERO, size), Color("#3e3455"))
		if trail > ratio:
			draw_rect(Rect2(0, 0, size.x * trail, size.y), IVORY)
		var width := roundf(size.x * ratio)
		if width > 0:
			draw_rect(Rect2(0, 0, width, size.y), tint)
			draw_rect(Rect2(0, 0, width, 2), tint.lightened(0.38))
			draw_rect(Rect2(0, size.y - 2, width, 2), tint.darkened(0.22))
		for i in range(1, segments):
			draw_rect(Rect2(roundf(size.x * i / segments) - 1, 0, 2, size.y), Color("#171326a0"))


func _ready() -> void:
	_build_ui()
	clear_encounter()


# 精英与首领战共用右栏。材料和击杀仍照常累计，结束后直接恢复。
func track_encounter(enemy: EnemyBase) -> void:
	clear_encounter()
	if not is_instance_valid(enemy) or enemy.current_hp <= 0:
		return
	_encounter = enemy
	_encounter.damaged.connect(_update_enemy_hp)
	_encounter.tree_exiting.connect(clear_encounter)
	_counters.hide()
	_encounter_panel.show()
	_portrait.texture = enemy.get_node("Sprite2D").texture
	_enemy_name.text = enemy.enemy_data.display_name
	# 无尽模式血量增长时给完整数字留出空间。
	var digits := str(ceili(enemy.max_hp)).length()
	_enemy_hp.add_theme_font_size_override("font_size", mini(19, floori(164.0 / (1.15 * digits + 1))))
	var boss := enemy.enemy_data.enemy_type == EnemyData.EnemyType.BOSS
	_enemy_bar.tint = CORAL if boss else GOLD
	_bearing.color = _enemy_bar.tint
	_enemy_stage.add_theme_color_override("font_color", _enemy_bar.tint)
	_update_enemy_hp()
	_flush_enemy_hp()
	set_process(true)
	_update_hint()


func clear_encounter() -> void:
	set_process(false)
	if is_instance_valid(_encounter):
		_encounter.damaged.disconnect(_update_enemy_hp)
		_encounter.tree_exiting.disconnect(clear_encounter)
	_encounter = null
	_hp_dirty = false
	_phase = -1
	_bearing.hide()
	_enemy_bar.set_fill(0.0)
	_encounter_panel.hide()
	_counters.show()


func _update_enemy_hp(_damage := 0.0) -> void:
	if _encounter.current_hp <= 0:
		clear_encounter()
		return
	var ratio := _encounter.current_hp / maxf(1.0, _encounter.max_hp)
	_enemy_bar.set_fill(ratio)
	_hp_dirty = true
	var phase := 0
	if _encounter.enemy_data.enemy_type == EnemyData.EnemyType.BOSS:
		phase = 2 if ratio <= 0.5 else 1
	if phase != _phase:
		_phase = phase
		_enemy_stage.text = ["精英", "首领 · 一阶段", "首领 · 二阶段"][phase]


# 霰弹、穿透与联动可在同一帧多次命中。血条与阶段即时切换，数字只排版最终值。
func _flush_enemy_hp() -> void:
	_hp_dirty = false
	_enemy_hp.text = "%d / %d" % [ceili(_encounter.current_hp), ceili(_encounter.max_hp)]


func _process(_delta: float) -> void:
	if _hp_dirty:
		_flush_enemy_hp()
	# 技能会在未受伤时切换，仅在有技能的敌人在场时读取提示。
	_update_hint()
	_update_bearing()


# 首领或精英离开视野时，沿屏幕边缘指出追击方向。不占用摇杆触摸或重绘顶部缓存。
func _update_bearing() -> void:
	var point := _encounter.get_global_transform_with_canvas().origin
	var view := get_viewport().get_visible_rect().grow_side(SIDE_TOP, -78)
	_bearing.visible = not view.has_point(point)
	if _bearing.visible:
		var delta := point - view.get_center()
		var half := view.size * 0.5 - Vector2(28, 28)
		_bearing.position = view.get_center() + delta / maxf(absf(delta.x / half.x), absf(delta.y / half.y))
		_bearing.rotation = delta.angle()


func _update_hint() -> void:
	var hint: String = _encounter.encounter_hint()
	if hint.is_empty():
		hint = "留意地面预警"
	if hint != _enemy_hint.text:
		_enemy_hint.text = hint
		var urgent := hint.begins_with("灼烧") or hint.begins_with("熔印致命") or hint.begins_with("熔印破防")
		_enemy_hint.add_theme_color_override("font_color", CORAL if urgent else GOLD)


func set_hp(current: float, maximum: float) -> void:
	if current == _previous_hp and maximum == _previous_max:
		return
	maximum = maxf(1, maximum)
	_hp_bar.set_fill(current / maximum, maximum == _previous_max)
	_previous_hp = current
	_previous_max = maximum
	_hp_label.text = "%d / %d" % [ceili(maxf(0, current)), ceili(maximum)]
	_hp_label.add_theme_color_override("font_color", CORAL if current <= maximum * 0.3 else IVORY)


func set_wave(current_wave: int, total_waves: int) -> void:
	if current_wave > total_waves:
		var stage := (current_wave - total_waves - 1) % WaveData.BOSS_INTERVAL + 1
		var title := "首领" if WaveData.has_boss(current_wave) else "无尽"
		_wave_label.text = "%s %d 波" % [title, current_wave]
		_wave_bar.segments = WaveData.BOSS_INTERVAL
		_wave_bar.set_fill(float(stage) / WaveData.BOSS_INTERVAL)
		return
	_wave_label.text = "限时击败首领" if current_wave == total_waves else "第 %02d / %02d 波" % [current_wave, total_waves]
	_wave_bar.segments = maxi(1, total_waves)
	_wave_bar.set_fill(float(current_wave) / _wave_bar.segments)


func set_wave_timer(seconds_remaining: float) -> void:
	var seconds := maxi(0, ceili(seconds_remaining))
	if seconds == _seconds:
		return
	_seconds = seconds
	_timer_label.text = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	_timer_label.add_theme_color_override("font_color", CORAL if seconds <= 5 else IVORY)


func set_materials(amount: int) -> void:
	if _materials == amount:
		return
	_materials_label.text = str(amount)
	# 只弹动图标，连续拾取时数字始终保持原始字距和像素尺寸。
	if _counters.visible and _materials >= 0 and amount > _materials and (_pickup_tween == null or not _pickup_tween.is_running()):
		_coin.scale = Vector2.ONE * 1.15
		_pickup_tween = _coin.create_tween()
		_pickup_tween.tween_property(_coin, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD)
	_materials = amount


func set_kills(count: int) -> void:
	_kills_label.text = str(count)


func set_level(level: int, current_xp: int, xp_needed: int) -> void:
	if level != _level:
		_level = level
		_level_label.text = "Lv.%d" % level
	_xp_label.text = "%d / %d" % [current_xp, xp_needed]
	_xp_bar.set_fill(float(current_xp) / maxi(1, xp_needed))


func show_wave_banner(wave_number: int, warning := "") -> void:
	var title: String = {
		1: "守住零食", 3: "飞贼鸦截路", 4: "辣椒鸽投火", 5: "桶甲抗击退",
		6: "转向躲火圈", 9: "侧移躲俯冲", 10: "精英·侧移避撞",
		12: "精英·避开落印", 16: "三印后有追印", 19: "三印后有追印",
	}.get(wave_number, "第 %02d 波" % wave_number)
	var boss := WaveData.has_boss(wave_number)
	if boss:
		title = "首领来袭"
	elif not warning.is_empty():
		title = warning
	elif wave_number == WaveData.CAMPAIGN_WAVES + 1:
		title = "无尽挑战开始"
	_show_banner(title, CORAL if boss else GOLD)


func show_boss_guard() -> void:
	_show_banner("保命触发·快撤", CORAL)


func show_tree_hint(title: String, tint: Color) -> void:
	_show_banner(title, tint)


func hide_wave_banner() -> void:
	if _banner_tween:
		_banner_tween.kill()
	_wave_banner.hide()


func _show_banner(title: String, color: Color) -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	_wave_banner.text = title
	_wave_banner.add_theme_color_override("font_color", color)
	_wave_banner.visible = true
	_wave_banner.position.y = 78
	_wave_banner.modulate.a = 1
	_banner_tween = _wave_banner.create_tween()
	_banner_tween.tween_property(_wave_banner, "position:y", 99.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(0.65)
	_banner_tween.tween_property(_wave_banner, "modulate:a", 0.0, 0.25)
	_banner_tween.tween_callback(_wave_banner.hide)


# The strip is opaque and normally static between timer ticks. All controls
# still update immediately. Coalesce their redraws into one small GPU surface.
func _refresh_surface() -> void:
	_surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func _resize_surface() -> void:
	_place_surface(ScreenPage.insets(get_viewport().get_visible_rect().size))


func _place_surface(pad: Vector2) -> void:
	var view := get_viewport().get_visible_rect().size
	_backing.visible = not pad.is_zero_approx()
	var width := view.x - pad.x - pad.y
	var base := maxf(ScreenPage.DESIGN.x, floorf(width))
	# 布局用逻辑坐标，缓存按最终屏幕像素绘制，避免先画 78 行再拉伸和双线性模糊。
	var pixels := get_viewport().get_final_transform().get_scale()
	var fit := minf(1.0, width / base)
	var logical := Vector2(base, 78)
	_surface.size_2d_override = Vector2i(logical)
	_surface.size_2d_override_stretch = true
	var left_edge := ceilf(pad.x * pixels.x)
	var right_edge := floorf((view.x - pad.y) * pixels.x)
	var target := (logical * fit * pixels).round()
	target.x = minf(target.x, right_edge - left_edge)
	_surface.size = Vector2i(target)
	_display.position = Vector2(left_edge / pixels.x, 0)
	_display.size = logical
	_display.scale = target / (logical * pixels)
	_refresh_surface()


# 玩具只占据原有两根进度条末端，不压血量数字，不在战场中央叠加文字。
func equip_toy(sprite: Texture2D, title: String) -> void:
	_hp_bar.size.x = 151
	_xp_bar.size.x = 151
	if not _toy_icon:
		_toy_icon = _icon(_hp_bar.get_parent(), Rect2(228, 18, 40, 40))
		_toy_icon.draw.connect(_draw_toy_charge)
	_toy_icon.show()
	_toy_icon.texture = sprite
	_toy_icon.accessibility_name = title
	set_toy_charge(0, false)


func show_trial_hint(title: String) -> void:
	# 贴着图标说操作。即使开包时已经处于磁吸范围，也不打断中间的奖励数字。
	_trial_hint = _label(_toy_icon, Rect2(-74, 66, 188, 40), title, 22, MINT)
	_trial_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trial_hint.add_theme_stylebox_override("normal", A.box(Color("171226ef"), Color("438c88"), 2))
	var fade := _trial_hint.create_tween()
	fade.tween_interval(1.85)
	fade.tween_property(_trial_hint, "modulate:a", 0.0, 0.22)
	fade.tween_callback(_trial_hint.hide)


func unequip_toy() -> void:
	if _trial_hint:
		_trial_hint.hide()
		_trial_hint.queue_free()
		_trial_hint = null
	_hp_bar.size.x = 208
	_xp_bar.size.x = 208
	_toy_icon.hide()


func set_toy_charge(steps: int, active: bool) -> void:
	_toy_fill = steps
	_toy_active = active
	_toy_icon.queue_redraw()


func _draw_toy_charge() -> void:
	var center := _toy_icon.size * 0.5
	_toy_icon.draw_circle(center, 24, Color("524b68"), false, 4, true)
	if _toy_fill:
		var end := TAU * _toy_fill / Toys.METER_STEPS - PI / 2
		_toy_icon.draw_arc(center, 24, -PI / 2, end, 28, GOLD if _toy_active else MINT, 4, true)


func _build_ui() -> void:
	_bearing.polygon = PackedVector2Array([Vector2(-9,-14), Vector2(14,0), Vector2(-9,14), Vector2(-3,0)])
	add_child(_bearing)
	_surface.disable_3d = true
	_surface.gui_disable_input = true
	_resize_surface()
	get_viewport().size_changed.connect(_resize_surface)
	add_child(_surface)
	_backing.color = Color("19142a")
	_backing.anchor_right = 1
	_backing.offset_bottom = 78
	_backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backing)
	var display := _display
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.texture = _surface.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(display)

	var strip := _strip
	strip.anchor_right = 1
	strip.offset_bottom = 78
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#19142a")
	style.border_color = Color("#514269")
	style.border_width_bottom = 3
	strip.add_theme_stylebox_override("panel", style)
	_surface.add_child(strip)

	var left := _section(strip, 0.0, 84, 388)
	_pause = A.button(display, "", Rect2(18,15,46,46))
	_pause.focus_mode = Control.FOCUS_NONE
	_pause.tooltip_text = "暂停"
	_pause.pressed.connect(func(): pause_requested.emit())
	for x in [15, 26]:
		var bar := ColorRect.new()
		bar.color = IVORY
		_place(_pause, bar, Rect2(x,13,5,20))
	_label(left, Rect2(0, 4, 51, 34), "生命", 22, CORAL)
	# 高频经验、伤害和掉落在缓存层之上绘制，避免整条 HUD 随每次命中重绘。
	var live := _section(display, 0.0, 84, 388)
	_hp_bar = _meter(live, Rect2(62, 14, 208, 16), CORAL, 8)
	_hp_label = _label(left, Rect2(282, 3, 110, 36), "", 23, IVORY)
	_level_label = _label(left, Rect2(0, 37, 60, 32), "", 20, MINT)
	_xp_bar = _meter(live, Rect2(62, 49, 208, 8), MINT, 1)
	_xp_label = _label(live, Rect2(282, 37, 110, 32), "", 20, DIM)

	var middle := _section(strip, 0.5, -156, 312)
	_wave_label = _label(middle, Rect2(28, 5, 138, 44), "", 22, GOLD)
	_wave_bar = _meter(middle, Rect2(28, 53, 130, 7), GOLD, 20)
	_timer_label = _label(middle, Rect2(173, 5, 124, 62), "", 39, IVORY)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for x in [0, 310]:
		var divider := ColorRect.new()
		divider.color = Color("#514269")
		_place(middle, divider, Rect2(x, 14, 2, 47))

	_counters = _section(display, 1.0, -385, 321)
	_coin = _icon(_counters, Rect2(0, 19, 36, 36), "ui_material")
	_coin.pivot_offset = _coin.size * 0.5
	_label(_counters, Rect2(46, 5, 102, 27), "材料", 20, DIM)
	_materials_label = _label(_counters, Rect2(46, 26, 104, 42), "0", 28, GOLD)
	_icon(_counters, Rect2(178, 19, 36, 36), "ui_enemy")
	_label(_counters, Rect2(224, 5, 97, 27), "击杀", 20, DIM)
	_kills_label = _label(_counters, Rect2(224, 26, 97, 42), "0", 28, IVORY)

	_encounter_panel = _section(display, 1.0, -472, 438)
	_portrait = _icon(_encounter_panel, Rect2(0, 11, 54, 54))
	_enemy_name = _label(_encounter_panel, Rect2(60, 1, 90, 30), "", 20, IVORY)
	_enemy_stage = _label(_encounter_panel, Rect2(150, 2, 123, 29), "", 19, GOLD)
	_enemy_hp = _label(_encounter_panel, Rect2(274, 2, 164, 29), "", 19, IVORY)
	_enemy_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_enemy_bar = _meter(_encounter_panel, Rect2(60, 33, 378, 10), GOLD, 10)
	_enemy_hint = _label(_encounter_panel, Rect2(60, 43, 378, 32), "", 22, GOLD)

	# Keep touch input and the animated banner outside the 78px cache.
	for section in strip.get_children():
		section.visibility_changed.connect(_refresh_surface)
		for control in section.get_children():
			control.draw.connect(_refresh_surface)
	var overlay := _section(display, 0.5, -156, 312)
	_wave_banner = _label(overlay, Rect2(64, 99, 184, 44), "", 24, GOLD)
	_wave_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_banner.visible = false
	var banner_style := StyleBoxFlat.new()
	banner_style.bg_color = Color("#171226e6")
	banner_style.border_color = Color("#a28254")
	banner_style.border_width_left = 4
	banner_style.border_width_right = 4
	_wave_banner.add_theme_stylebox_override("normal", banner_style)


# 横屏分区分别锚定左右两端和中心，局部尺寸使用设计分辨率下的像素坐标。
func _section(parent: Control, anchor: float, x: int, width: int) -> Control:
	var area := Control.new()
	area.anchor_left = anchor
	area.anchor_right = anchor
	area.offset_left = x
	area.offset_right = x + width
	area.offset_bottom = 76
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(area)
	return area


func _place(parent: Control, control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)


func _label(parent: Control, rect: Rect2, initial: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.text = initial
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_place(parent, label, rect)
	return label


func _meter(parent: Control, rect: Rect2, tint: Color, segments: int) -> Meter:
	var meter := Meter.new()
	meter.tint = tint
	meter.segments = segments
	_place(parent, meter, rect)
	return meter


func _icon(parent: Control, rect: Rect2, key := "") -> TextureRect:
	var icon := TextureRect.new()
	if not key.is_empty():
		icon.texture = SpriteGenerator.get_sprite(key)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(parent, icon, rect)
	return icon
