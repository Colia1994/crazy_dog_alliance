extends RefCounted
# 三个候选共用的内容、品质色和选中标记。界面负责处理领取、放弃和玩具演示。
const A := preload("res://scripts/ui/arcade.gd")
const Toys := preload("res://scripts/economy/toy_box.gd")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER


static func make(card: Button) -> Dictionary:
	var effect := A.label(card, "", Rect2(13, 216, 354, 90), 21, A.PAPER, CENTER)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.add_theme_constant_override("line_spacing", 0)
	var hint := A.label(card, "", Rect2(16, 314, 348, 53), 20, A.MINT, CENTER)
	hint.add_theme_stylebox_override("normal", A.box(A.INK, A.INK, 0))
	var icon := A.icon(card, null, Rect2(138, 57, 104, 104))
	icon.pivot_offset = icon.size * 0.5
	return {
		"rank": A.label(card, "", Rect2(17, 17, 104, 37), 19, A.INK, CENTER),
		"kind": A.label(card, "", Rect2(132, 17, 188, 37), 20),
		"icon": icon,
		"title": A.label(card, "", Rect2(12, 168, 356, 47), 32, A.PAPER, CENTER, true),
		"effect": effect,
		"hint": hint,
		"tint": A.LINE,
		"toy": "",
		"weapon": false,
	}


static func fill(button: Button, card: Dictionary, option: Dictionary, attrs: AttributeSystem, hint: Dictionary) -> void:
	var data: Resource = option.data
	var tier: int = option.tier
	var tint: Color = A.TIERS[tier]
	var category := "道具"
	card.toy = data.id if data is ItemData and data.id in Toys.IDS else ""
	card.weapon = data is WeaponData
	card.tint = tint
	card.title.text = data.display_name
	card.hint.text = option.hint
	card.hint.add_theme_color_override("font_color", A.MINT)
	if data is WeaponData:
		category = "武器升阶" if option.upgrade_index >= 0 else BuildRules.NAMES[data.damage_scaling] + "武器"
		card.icon.texture = SpriteGenerator.get_sprite("icon_" + data.id)
		var damage := DamageCalculator.calculate_damage(data, tier, attrs)
		var cooldown := DamageCalculator.cooldown(data, tier, attrs)
		card.effect.text = "%s %.1f    间隔 %.2f 秒\n%s" % [
			"每发伤害" if data.id == "shotgun" else "伤害", damage, cooldown, data.description]
	else:
		card.icon.texture = SpriteGenerator.get_sprite("item_" + data.id)
		card.effect.text = data.description
		category = data.category + "道具"
		if card.toy:
			category = "主人玩具 · 限一件"
			card.hint.add_theme_color_override("font_color", A.GOLD)
		elif not hint.is_empty():
			card.hint.text = hint.get("text", option.hint)
			if hint.has("note"):
				card.effect.text += "\n" + hint.note
			if hint.get("loss", false):
				card.hint.add_theme_color_override("font_color", A.CORAL)
			elif hint.get("mixed", false):
				card.hint.add_theme_color_override("font_color", A.GOLD)
	card.rank.text = "%s  T%d" % [A.RARITY[tier], tier + 1]
	card.rank.add_theme_stylebox_override("normal", A.box(tint, tint, 0))
	card.kind.text = category
	card.kind.add_theme_color_override("font_color", A.GOLD if card.toy else A.DIM)
	button.accessibility_name = "%s，%s，%s，%s，%s" % [
		card.rank.text, card.kind.text, card.title.text, card.effect.text, card.hint.text]
	style(button, card, false)


static func style(button: Button, info: Dictionary, picked: bool) -> void:
	var tint: Color = info.tint
	var edge := A.MINT if picked else tint
	var base := Color("37213f") if info.toy else A.CARD
	var bg := base.lerp(tint, 0.15 if picked else 0.04)
	var face := A.box(bg, edge, 4 if picked else 2, 4)
	face.border_width_top = 6
	face.set_corner_radius_all(18)
	button.add_theme_stylebox_override("normal", face)
	button.add_theme_stylebox_override("hover", face)
	var pressed := face.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.lightened(0.13)
	button.add_theme_stylebox_override("pressed", pressed)
	var focus := A.box(Color.TRANSPARENT, A.PAPER if not picked else Color.TRANSPARENT)
	focus.set_expand_margin_all(4)
	button.add_theme_stylebox_override("focus", focus)
	button.queue_redraw()


static func draw_mark(card: Button, info: Dictionary, picked: bool, demo_playing: bool) -> void:
	var tint: Color = info.tint
	var spot := Vector2(190, 109)
	if info.toy:
		if not demo_playing:
			_draw_paws(card)
	elif info.weapon:
		# 武器用斜切条，道具用圆盘，不只靠品质色区分。
		for dx in [-62, -43, 43, 62]:
			card.draw_line(spot + Vector2(dx - 10, 29), spot + Vector2(dx + 10, -29),
					Color(tint, 0.22 if absi(dx) == 43 else 0.09), 9, true)
	else:
		card.draw_circle(spot, 53, Color(A.INK, 0.42), true, -1, true)
		for a in [0.0, PI]:
			card.draw_arc(spot, 61, a - 0.46, a + 0.46, 14, Color(tint, 0.5), 3, true)
	var center := Vector2(345, 35)
	if picked:
		card.draw_circle(center, 17, A.MINT, true, -1, true)
		card.draw_polyline(PackedVector2Array([center + Vector2(-9, 0), center + Vector2(-2, 7),
			center + Vector2(10, -7)]), A.INK, 4, true)
	else:
		card.draw_circle(center, 14, A.DIM, false, 2, true)


static func _draw_paws(card: Button) -> void:
	var gold := Color(A.GOLD, 0.52)
	for side in [-1, 1]:
		for n in 2:
			var at := Vector2(190 + side * (82 + n * 38), 110 - side * 12 + n * 9)
			card.draw_set_transform(at, side * (0.48 + n * 0.4))
			card.draw_circle(Vector2.ZERO, 7, gold, true, -1, true)
			for toe in [Vector2(-9,-7), Vector2(0,-12), Vector2(9,-7)]:
				card.draw_circle(toe, 3.2, gold, true, -1, true)
	card.draw_set_transform(Vector2.ZERO)
