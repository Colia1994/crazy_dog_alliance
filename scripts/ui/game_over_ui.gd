extends "res://scripts/ui/screen_page.gd"

signal return_to_menu()
signal chest_requested()

const A = preload("res://scripts/ui/arcade.gd")
const Art = preload("res://scripts/utils/dog_portraits.gd")
const Motion = preload("res://scripts/utils/dog_motion.gd")
const PORTRAIT := Rect2(60, 35, 232, 232)
const PANEL := Color("241f3b")
const ADVICE := {
	&"basic": "偷粮鼠贴身 · 沿怪群外侧绕开",
	&"fast": "飞贼鸦贴身 · 转弯甩开追兵",
	&"tank": "桶甲浣熊贴身 · 留条退路，别挤墙角",
	&"ranged": "辣椒鸽贴身 · 拉开距离再回头",
	&"elite_ram": "雷角铁卫贴身 · 趁它起身前拉开",
	&"elite_oracle": "霜火祭司贴身 · 硬直结束前撤步",
	&"boss": "魔王贴身 · 金圈亮起就往外撤",
	&"crow_dive": "飞贼俯冲 · 黄线亮起就往侧面跑",
	&"crow_return": "飞贼折返 · 看见弯箭头先别回头",
	&"barrel": "浣熊滚桶 · 闪到侧面，等它停下",
	&"pepper": "辣椒落地 · 圈一亮就跑出去",
	&"pepper_lead": "辣椒拦路 · 看见前面的圈就转弯",
	&"pepper_pair": "双圈夹击 · 往两圈连线的侧面跑",
	&"ram_rush": "铁卫冲锋 · 锁定路线后往侧面闪",
	&"three_marks": "祭司三印 · 横着跑出整排印记",
	&"echo": "祭司追印 · 躲完三印再离开脚下的圈",
	&"boss_dash": "魔王冲锋 · 侧移出线，等它停下反击",
	&"shock_ring": "环震 · 贴近魔王或跑到外圈以外",
	&"fissure": "十字地裂 · 斜着跑出两条裂缝",
	&"aftershock": "斜裂追击 · 回到十字线上，避开正中",
	&"ignition": "熔印引爆 · 火圈刚亮就往外跑",
	&"burn": "持续灼烧 · 离开火圈才能散热",
}

var _card: Panel
var _safe_pad := Vector2.ZERO
var _portrait: TextureRect
var _starter: TextureRect
var _name_label: Label
var _breed: Label
var _title_label: Label
var _boss_tip: Label
var _new_dog: TextureRect
var _unlock_label: Label
var _stats: Array[Label] = []
var _seed_label: Label
var _menu_btn: Button
var _pick_btn: Button
var _replay_btn: Button
var _retry_btn: Button
var _chest_btn: Button
var _continue_label: Label
var _dog_id := "well_rounded"
var _elapsed := 0.0
var _leaving := false
var _entrance: Tween


func _ready() -> void:
	hide()
	var veil := ColorRect.new()
	veil.color = Color("090719c7")
	add_child(veil)
	_fit_screen([veil])


func _place_page(pad: Vector2) -> void:
	super._place_page(pad)
	_safe_pad = pad
	if _card:
		_layout_report()


func _layout_report() -> void:
	# 结算卡比整页窄，单独按可用宽度放大。按钮和文字共用变换，仍避让刘海和微信胶囊。
	var view := get_viewport_rect().size
	var available := view.x - _safe_pad.x - _safe_pad.y
	var limit := 1.34 if not _safe_pad.is_zero_approx() or OS.has_feature("mobile") or OS.has_feature("web") else 1.0
	var fit := minf(limit, minf((available - 48) / _card.size.x, (view.y - 96) / _card.size.y))
	var center := Vector2(_safe_pad.x + available / 2, view.y / 2)
	var pixels := get_viewport().get_final_transform().get_scale()
	var origin := ((center - _card.size * fit / 2) * pixels).round() / pixels
	_card.scale = Vector2.ONE * fit / scale
	_card.position = (origin - position) / scale


func _build_ui() -> void:
	_card = A.panel(self, Rect2(222, 150, 836, 420))
	var style := A.box(PANEL, A.LINE, 0, 12)
	style.set_corner_radius_all(24)
	_card.add_theme_stylebox_override("panel", style)
	_card.draw.connect(_draw_skyline)
	_portrait = A.icon(_card, null, PORTRAIT)
	_portrait.pivot_offset = PORTRAIT.size / 2
	_starter = A.icon(_card, null, Rect2(0, 0, 73, 73))
	_starter.pivot_offset = _starter.size / 2
	var caption := HBoxContainer.new()
	caption.alignment = BoxContainer.ALIGNMENT_CENTER
	caption.add_theme_constant_override("separation", 12)
	A.place(_card, caption, Rect2(18, 267, 316, 42))
	_name_label = A.label(caption, "", Rect2(), 24, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	_breed = A.label(caption, "", Rect2(), 17, A.DIM)
	_title_label = A.label(_card, "", Rect2(356, 30, 452, 76), 48, A.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_boss_tip = A.label(_card, "", Rect2(358, 110, 452, 36), 20, A.PAPER)
	_new_dog = A.icon(_card, null, Rect2(356, 103, 52, 52))
	_unlock_label = A.label(_card, "", Rect2(417, 106, 399, 45), 20, A.MINT)
	for i in 3:
		var x: int = [358, 531, 685][i]
		A.label(_card, ["守住波次", "击杀", "等级"][i], Rect2(x, 166, 128, 28), 17, A.DIM)
		_stats.append(A.label(_card, "", Rect2(x, 193, 144, 56), 33, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true))
	_seed_label = A.label(_card, "", Rect2(358, 269, 440, 38), 16, A.DIM)
	_chest_btn = A.button(_card, "", Rect2(40, 316, 756, 78), A.GOLD, true)
	A.place(_chest_btn, preload("res://scripts/ui/chest_art.gd").new(), Rect2(20, 2, 84, 70))
	A.label(_chest_btn, "开启金骨宝箱", Rect2(119, 3, 380, 42), 27, A.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	A.label(_chest_btn, "三选一  ·  必出传说道具", Rect2(120, 40, 380, 32), 18, A.INK)
	_continue_label = A.label(_chest_btn, "", Rect2(466, 0, 264, 78), 23, A.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_chest_btn.pressed.connect(_open_chest)
	_menu_btn = A.button(_card, "主菜单", Rect2(40, 326, 158, 68))
	_pick_btn = A.button(_card, "重新选角", Rect2(212, 326, 188, 68))
	_replay_btn = A.button(_card, "再来一局", Rect2(414, 326, 382, 68), A.GOLD, true, 21)
	_replay_btn.tooltip_text = "保留队员和起始武器，换个种子开局"
	_retry_btn = A.button(_card, "同种子重试", Rect2(610, 326, 186, 68), A.MINT, false, 21)
	_retry_btn.tooltip_text = "保留队员、起始武器、难度和种子，从第 1 波重开"
	_retry_btn.pressed.connect(_leave.bind(_retry_btn))
	_menu_btn.pressed.connect(_leave.bind(_menu_btn))
	_pick_btn.pressed.connect(_leave.bind(_pick_btn))
	_replay_btn.pressed.connect(_leave.bind(_replay_btn))


func show_result(victory: bool, waves_survived: int, kills: int, level: int, timed_out: bool = false,
		has_chest := false, last_blow: StringName = &"") -> void:
	if not _card:
		_build_ui()
	var endless := GameManager.current_wave > GameManager.max_waves
	_chest_btn.visible = has_chest
	_card.size.y = 504 if has_chest else 420
	_layout_report()
	for button in [_menu_btn, _pick_btn, _replay_btn]:
		button.position.y = 410 if has_chest else 326
	# 失守后可带着刚才的应对提示重打。胜利时把重点留给金骨宝箱。
	_retry_btn.visible = not victory and not has_chest and GameManager.run_seed > 0
	_replay_btn.size.x = 182 if _retry_btn.visible else 382
	_replay_btn.text = "随机新局" if _retry_btn.visible else "再来一局"
	A.style(_replay_btn, A.LINE if has_chest else A.GOLD, not has_chest)
	if has_chest:
		_continue_label.text = "无尽第 %d 波   ›" % (waves_survived + 1)
	var dog := GameManager.current_character
	_dog_id = dog.id if dog and Art.COATS.has(dog.id) else "well_rounded"
	_name_label.text = dog.display_name if dog else "大黄"
	_breed.text = dog.description.get_slice("，", 0) if dog else "中华田园犬"
	var starter := GameManager.starting_weapon_id
	if starter.is_empty():
		starter = dog.default_weapon_id() if dog else "fist"
	_starter.texture = SpriteGenerator.get_sprite("icon_" + starter)
	_title_label.text = "守住天台了！" if victory else ("挑战超时" if timed_out else "第 %d 波失守" % GameManager.current_wave)
	if endless:
		_title_label.text = "首领已击败！" if victory else ("无尽挑战超时" if timed_out else "无尽挑战结束")
	for key in ["font_color", "font_outline_color"]:
		_name_label.add_theme_color_override(key, Art.accent(_dog_id))
		_title_label.add_theme_color_override(key, A.GOLD if victory else A.CORAL)
	var explain := not victory and not timed_out and ADVICE.has(last_blow)
	_boss_tip.visible = explain or endless or (not victory and GameManager.current_wave == GameManager.max_waves)
	var recruit := GameManager.newly_unlocked
	_unlock_label.visible = victory and not endless and recruit != null
	_new_dog.visible = _unlock_label.visible
	if _unlock_label.visible:
		_new_dog.texture = SpriteGenerator.get_sprite("dog_" + recruit.id)
		_unlock_label.text = "新队员解锁    %s  ·  %s" % [recruit.display_name, recruit.description.get_slice("，", 0)]
		_unlock_label.add_theme_color_override("font_color", Art.accent(recruit.id))
		if GameManager.progress_error != OK:
			_unlock_label.text = "%s已解锁，仅保留到关闭游戏" % recruit.display_name
			_unlock_label.add_theme_color_override("font_color", A.GOLD)
	_title_label.position.y = 25 if _boss_tip.visible or _unlock_label.visible else 54
	_boss_tip.text = "等首领冲过去，趁它停下时反击。" if timed_out else "先走出火圈，首领冲过来时往侧面闪。"
	if endless:
		var best: int = GameManager.progress.best_wave
		_boss_tip.text = "主线已通关  ·  无尽第 %d 波" % GameManager.current_wave
		if GameManager.progress_error != OK:
			_boss_tip.text += "  ·  纪录未保存"
		elif best > GameManager.max_waves:
			_boss_tip.text += "  ·  最高守住 %d 波" % best
	_stats[0].text = str(waves_survived) if endless else "%d / %d" % [waves_survived, GameManager.max_waves]
	_stats[1].text = str(kills)
	_stats[2].text = str(level)
	_seed_label.text = "本局种子    %d" % GameManager.run_seed
	if explain:
		_boss_tip.text = ADVICE[last_blow]
		if endless:
			_title_label.text = "无尽第 %d 波失守" % GameManager.current_wave
			_seed_label.text += "   ·   纪录未保存" if GameManager.progress_error != OK \
					else "   ·   最高守住 %d 波" % GameManager.progress.best_wave
	_elapsed = 0.0
	_leaving = false
	show()
	_card.queue_redraw()
	_update_pose()
	# 结算时按住的键或鼠标不能直接触发重开。
	for button in [_menu_btn, _pick_btn, _replay_btn, _retry_btn, _chest_btn]:
		button.disabled = true
	if _entrance:
		_entrance.kill()
	modulate.a = 0.0
	_entrance = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_entrance.tween_property(self, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_entrance.tween_callback(_enable_buttons)


func _enable_buttons() -> void:
	for button in [_menu_btn, _pick_btn, _replay_btn, _retry_btn, _chest_btn]:
		button.disabled = false
	if _chest_btn.visible:
		_chest_btn.grab_focus()
	else:
		_replay_btn.grab_focus()


func _open_chest() -> void:
	if not _leaving and not _chest_btn.disabled and _chest_btn.is_visible_in_tree():
		chest_requested.emit()


func return_from_chest() -> void:
	show()
	_chest_btn.grab_focus()


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	_update_pose()


func _update_pose() -> void:
	var pose := Motion.pose(_dog_id, _elapsed)
	_portrait.position = PORTRAIT.position + pose.origin * PORTRAIT.size.x
	_portrait.rotation = pose.get_rotation()
	_portrait.scale = pose.get_scale()
	_portrait.texture = SpriteGenerator.dog_frame(_dog_id, _elapsed)
	_starter.position = _portrait.get_transform() * Vector2(211, 190) - _starter.pivot_offset
	_starter.rotation = _portrait.rotation - 0.29


func _draw_skyline() -> void:
	var tint := Art.accent(_dog_id)
	var sun := Vector2(176, 145)
	_card.draw_circle(sun, 118, PANEL.lerp(tint, 0.31), true, -1, true)
	_card.draw_arc(sun, 124, -2.9, -0.24, 96, Color(tint, 0.42), 1.5, true)
	# 拉出天台远处的楼影。固定的窗灯不会用掉游戏的随机数。
	for i in 14:
		var x := 23 + i * 22
		var h := 28 + (i * 29 + i * i * 3) % 58
		_card.draw_rect(Rect2(x, 246 - h, 23, h), PANEL.lerp(tint, 0.10))
		for j in range(0, h - 10, 10):
			_card.draw_rect(Rect2(x + 4 + (j / 10 + i) % 2 * 9, 252 - h + j, 5, 3), Color(tint, 0.42))
	_card.draw_line(Vector2(23, 246), Vector2(331, 246), Color(tint, 0.42), 2)
	_card.draw_set_transform(Vector2(176, 252), 0, Vector2(1, 0.15))
	_card.draw_circle(Vector2.ZERO, 90, A.INK, true, -1, true)
	_card.draw_set_transform(Vector2.ZERO)


func _leave(button: Button) -> void:
	if _leaving or not visible or button.disabled or not button.is_visible_in_tree():
		return
	_leaving = true
	if button == _replay_btn or button == _retry_btn:
		var requested_seed := GameManager.run_seed if button == _retry_btn else 0
		if GameManager.start_new_game(GameManager.current_character, GameManager.danger_level, requested_seed, GameManager.starting_weapon_id):
			GameManager.go_to_game()
		else:
			GameManager.go_to_character_select()
	elif button == _pick_btn:
		GameManager.go_to_character_select()
	else:
		return_to_menu.emit()
		GameManager.go_to_main_menu()
