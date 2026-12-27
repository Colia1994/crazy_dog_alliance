extends "res://scripts/ui/screen_page.gd"

signal claimed(index: int)
signal back_requested()

const A := preload("res://scripts/ui/arcade.gd")
const Chest := preload("res://scripts/ui/chest_art.gd")
const ToyDemo := preload("res://scripts/ui/toy_demo.gd")
const Card := preload("res://scripts/ui/chest_card.gd")

# 只在展示时读取当前配装，连续开箱能看到前一件奖励。
var preview_items: Callable

var _chest := Chest.new()
var _title: Label
var _subtitle: Label
var _choices: Array[Button] = []
var _cards: Array[Dictionary] = []
var _claim_btn: Button
var _back_btn: Button
var _skip_btn: Button
var _small := false
var _skipping := false
var _selected := -1
var _leaving := false
var _deal: Tween
var _last_tap: Rect2
var _repeat_until := 0
var _demo: ToyDemo


func _ready() -> void:
	hide()
	var veil := ColorRect.new()
	veil.color = Color("100d21f5")
	add_child(veil)
	_fit_screen([veil])
	_back_btn = A.button(self, "返回战报", Rect2(76, 57, 166, 68), A.LINE, false, 23)
	_back_btn.pressed.connect(_back)
	_skip_btn = A.button(self, "放弃奖励", _back_btn.get_rect(), A.LINE, false, 23)
	_skip_btn.pressed.connect(_toggle_skip)
	A.place(self, _chest, Rect2(418, 24, 148, 126))
	_title = A.label(self, "", Rect2(580, 30, 412, 69), 44, A.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_subtitle = A.label(self, "", Rect2(581, 98, 560, 38), 21, A.PAPER)
	for i in 3:
		_add_card(i)
	_claim_btn = A.button(self, "", Rect2(406, 582, 468, 82), A.GOLD, true, 26)
	_claim_btn.pressed.connect(_claim)
	for card in _choices:
		card.focus_neighbor_bottom = card.get_path_to(_claim_btn)
	_back_btn.focus_neighbor_bottom = _back_btn.get_path_to(_choices[0])
	_skip_btn.focus_neighbor_bottom = _skip_btn.get_path_to(_choices[0])
	visibility_changed.connect(func():
		if not visible:
			_stop_demo())


func _add_card(i: int) -> void:
	var card := A.button(self, "", Rect2(48 + 402 * i, 163, 380, 385))
	_choices.append(card)
	card.pressed.connect(_select.bind(i))
	card.draw.connect(_draw_check.bind(i))
	_cards.append(Card.make(card))


func show_chest(wave: int, options: Array[Dictionary], attrs: AttributeSystem, source: String = "") -> void:
	# 同一波可连续开箱，不能沿用上一箱的选中项或放弃确认。
	_stop_demo()
	_selected = -1
	_skipping = false
	_leaving = false
	_small = not source.is_empty()
	_skip_btn.visible = _small
	_back_btn.visible = not _small
	_title.text = "小宝箱" if _small else "金骨宝箱"
	for color in ["font_color", "font_outline_color"]:
		_title.add_theme_color_override(color, A.MINT if _small else A.GOLD)
	var prompt := "%s   ·   免费选一件" % source if _small else "选一件奖励带去下一波"
	_subtitle.text = "第 %d 波   ·   %s" % [wave, prompt]
	_refresh_action()
	if _deal:
		_deal.kill()
	_deal = create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var hints: Array[Dictionary] = []
	if preview_items.is_valid():
		hints = preview_items.call(options, attrs)
	for i in _choices.size():
		_choices[i].visible = i < options.size()
		if _choices[i].visible:
			_choices[i].focus_neighbor_top = _choices[i].get_path_to(_skip_btn if _small else _back_btn)
			Card.fill(_choices[i], _cards[i], options[i], attrs, hints[i] if not hints.is_empty() else {})
			# 命中区域保持静止，只让图标依次弹出。
			var icon: TextureRect = _cards[i].icon
			icon.scale = Vector2.ONE * 0.76
			var pop := _deal.tween_property(icon, "scale", Vector2.ONE, 0.22)
			pop.set_delay(0.06 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_chest.open(_small)
	show()


func _style(i: int) -> void:
	Card.style(_choices[i], _cards[i], _selected == i)


func _draw_check(i: int) -> void:
	var picked := _selected == i
	Card.draw_mark(_choices[i], _cards[i], picked, picked and _demo != null and _demo.visible)


func _stop_demo() -> void:
	if _demo and _demo.visible:
		_demo.stop()
		if _selected >= 0:
			_cards[_selected].icon.show()
			_choices[_selected].queue_redraw()


func _play_demo(index: int) -> void:
	if not _demo:
		_demo = ToyDemo.new()
		_demo.finished.connect(_stop_demo)
		add_child(_demo)
	_demo.position = _choices[index].position + Vector2(15, 55)
	_cards[index].icon.hide()
	_demo.play(_cards[index].toy, _cards[index].icon.texture, GameManager.current_character)
	_choices[index].queue_redraw()


func _select(index: int) -> void:
	if _leaving or not _choices[index].is_visible_in_tree():
		return
	_stop_demo()
	if _cards[index].toy:
		_play_demo(index)
	if _selected == index:
		return
	var previous := _selected
	_selected = index
	_skipping = false
	if previous >= 0:
		_style(previous)
	_style(index)
	_refresh_action()


func _toggle_skip() -> void:
	if _leaving or not _skip_btn.is_visible_in_tree():
		return
	_skipping = not _skipping
	_stop_demo()
	if _selected >= 0:
		var previous := _selected
		_selected = -1
		_style(previous)
	_refresh_action()


func _refresh_action() -> void:
	# 放弃与确认分居左上和底部，原位连点只会取消放弃。
	_skip_btn.text = "取消放弃" if _skipping else "放弃奖励"
	A.style(_claim_btn, A.CORAL if _skipping else A.GOLD, true)
	_claim_btn.disabled = _selected < 0 and not _skipping
	if _skipping:
		_claim_btn.text = "确认放弃本箱"
		_claim_btn.focus_neighbor_top = _claim_btn.get_path_to(_skip_btn)
	elif _selected >= 0:
		var action := "免费领取「%s」" if _small else "领取「%s」并整备"
		if _cards[_selected].toy:
			action = "本局带上「%s」"
		_claim_btn.text = action % _cards[_selected].title.text
		_claim_btn.focus_neighbor_top = _claim_btn.get_path_to(_choices[_selected])
	else:
		_claim_btn.text = "请先选择一件"


func _claim() -> void:
	if (_selected < 0 and not _skipping) or _leaving or not is_visible_in_tree():
		return
	_leaving = true
	_claim_btn.disabled = true
	_last_tap = _claim_btn.get_global_rect()
	_repeat_until = Time.get_ticks_msec() + 150
	claimed.emit(_selected)


func _back() -> void:
	if _leaving or not _back_btn.is_visible_in_tree():
		return
	_leaving = true
	back_requested.emit()


func _input(event: InputEvent) -> void:
	# 连点领取时，第二下不能落到刚出现的商店或升级页上。
	if _leaving and Time.get_ticks_msec() < _repeat_until and (event is InputEventScreenTouch or event is InputEventMouseButton):
		if event.pressed and _last_tap.has_point(event.position):
			get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _leaving or not event.pressed or event.echo:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _skipping:
			_toggle_skip()
		else:
			_back()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_3:
		get_viewport().set_input_as_handled()
		_select(event.keycode - KEY_1)
		_claim_btn.grab_focus()
