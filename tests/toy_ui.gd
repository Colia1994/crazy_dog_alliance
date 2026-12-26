# godot --headless --fixed-fps 60 --script res://tests/toy_ui.gd
extends SceneTree

const Toys := preload("res://scripts/economy/toy_box.gd")
const Page := preload("res://scripts/ui/screen_page.gd")
var game
var panel
var db
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures < 12:
			push_error("%s   %s" % [root.size, reason])


func _run() -> void:
	var gm := root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	var dogs := CharacterSystem.new()
	root.add_child(dogs)
	gm.start_new_game(dogs.get_character_by_id("schnauzer"), 0, 88, "revolver")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	game._ensure_chest_ui()
	paused = true
	db = game.item_database
	panel = game.chest_ui
	var attrs = game.player.attribute_system
	var initial := [attrs.snapshot(), attrs.combat_rng.state, game.shop_manager._rng.state]
	for dim in [Vector2i(667, 375), Vector2i(844, 390), Vector2i(1024, 768)]:
		root.size = dim
		await process_frame
		var pad := Page.margins(root.get_visible_rect().size, {"windowWidth":dim.x, "windowHeight":dim.y,
				"safeArea":{"left":47,"right":dim.x-47}}, {"left":dim.x-100,"top":8,"height":32})
		panel._place_page(pad)
		var safe := root.get_visible_rect().grow_side(SIDE_LEFT, -pad.x).grow_side(SIDE_RIGHT, -pad.y).grow(1)
		for id in Toys.IDS:
			var item: ItemData = db.get_item_by_id(id)
			var offers: Array[Dictionary] = [_offer("metal_detector"), _offer("scope"), _offer(id)]
			panel.show_chest(10, offers, attrs, "精英")
			await process_frame
			var card: Dictionary = panel._cards[2]
			_check("玩具" in card.kind.text and "限一件" in card.kind.text and "T2" in card.rank.text, "slot and rarity")
			_check("秒伤-" in panel._cards[0].hint.text and "秒伤+" in panel._cards[1].hint.text, "show cost and benefit")
			for btn in panel._choices:
				_check(safe.encloses(btn.get_global_rect()), "safe card region")
			_check(panel._selected == -1 and panel._claim_btn.disabled, "nothing selected")
			panel._choices[2].pressed.emit()
			await process_frame
			_check(panel._demo.visible and panel._demo._runner._id == gm.current_character.id, "demo uses real dog")
			_check(panel._choices[2].get_global_rect().encloses(panel._demo.get_global_rect()), "preview on card")
			_check(not card.icon.visible and item.display_name in panel._claim_btn.text, "can claim during preview")
			panel._choices[1].pressed.emit()
			_check(not panel._demo.visible and card.icon.visible and not panel._demo.is_processing(), "rest after change")
			panel._choices[2].pressed.emit()
			for frame in 105:
				await process_frame
			_check(panel._selected == 2 and not panel._demo.visible and card.icon.visible, "one shot demo")
			panel._choices[2].pressed.emit()
			panel._skip_btn.pressed.emit()
			_check(not panel._demo.visible and panel._selected == -1 and card.icon.visible, "cancel during replay")
			_check(game.shop_manager.owned_items.is_empty() and not game._toy, "visual only")
	var offers: Array[Dictionary] = []
	var all: Array = db.get_all_items()
	for id in Toys.IDS:
		all.append(db.get_item_by_id(id))
	for item in all:
		offers.append(_offer(item.id))
	for offset in range(0, offers.size(), 3):
		panel.show_chest(10, offers.slice(offset, offset + 3), attrs, "精英")
		await process_frame
		for i in panel._cards.size():
			if not panel._choices[i].visible:
				continue
			var card: Dictionary = panel._cards[i]
			for label in [card.rank, card.kind, card.title, card.effect, card.hint]:
				_check(not label.text.is_empty() and panel._choices[i].get_rect().size.x >= label.position.x + label.size.x,
						"card overflow " + label.text)
			_check(not card.effect.get_rect().intersects(card.hint.get_rect()), "hint clear of copy " + card.title.text)
			_check(card.effect.get_line_count() <= 3 and card.hint.get_line_count() == 1, "line limits " + card.title.text)
			_check(card.rank.get_rect().end.x < card.kind.position.x and card.kind.get_rect().end.x < 327, "clear of rank/check")
	_check(initial == [attrs.snapshot(), attrs.combat_rng.state, game.shop_manager._rng.state], "previews keep stats and random states")
	print("Chest items ", all.size(), "  toy UI failures: ", failures)
	quit(int(failures != 0))


func _offer(id: String) -> Dictionary:
	var item: ItemData = db.get_item_by_id(id)
	return {"data":item, "tier":item.tier, "hint":Toys.tip(id, 11) if id in Toys.IDS else "道具效果"}
