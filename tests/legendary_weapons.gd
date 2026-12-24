# godot --headless --fixed-fps 60 --script res://tests/legendary_weapons.gd
extends SceneTree

const A := GameEnums.Attribute
const NAMES := ["moon_fang", "star_bow", "storm_lantern", "gear_hound"]
const STATS := [A.MELEE_DAMAGE, A.RANGED_DAMAGE, A.ELEMENTAL_DAMAGE, A.ENGINEERING]
var game
var shop
var wm
var attrs: AttributeSystem
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		if failures < 6:
			push_error(label)
		failures += 1


func _rates(wave: int, family: int, luck: int, value: int, runs: int) -> int:
	attrs.remove_all_from_source("gate")
	attrs.add_modifier("gate", STATS[family], value)
	attrs.add_modifier("gate", A.LUCK, luck)
	var count := 0
	for i in runs:
		shop.set_run_seed(i + 1)
		shop.generate_shop(wave, luck)
		for offer in shop.get_slots():
			if not offer.is_weapon:
				continue
			var w: WeaponData = offer.item_data
			_check(w.legendary == (offer.item_tier == 3), "T4 direct sale reserved for gated weapons")
			if w.legendary:
				_check(w.id == NAMES[family] and w.damage_scaling == family, "matching specialty")
				count += 1
	return count


func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.start_new_game(null, 0, 218, "star_bow")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	wm = game.player.weapon_manager
	_check(wm.weapons[0].data.id == "fist", "cannot start with a legend")
	attrs = game.player.attribute_system
	shop = game.shop_manager
	game._start_wave(16)
	game.wave_manager._complete_wave()
	game._sweep.finish()
	_check(game.shop_ui.visible, "real intermission")
	var samples := []
	for family in 4:
		_check(_rates(7, family, 80, 25, 128) == 0, "no early legends")
		_check(_rates(16, family, 19, 25, 256) == 0, "luck threshold")
		_check(_rates(16, family, 80, 7, 256) == 0, "specialty threshold")
		var count := _rates(16, family, 20, 8, 1000)
		samples.append(count)
		_check(count > 60 and count < 175, "threshold allows a chance, never a guarantee")
		var w: WeaponData = game.item_database.get_weapon_by_id(NAMES[family])
		_check(shop.can_purchase_weapon(w, 3, wm).can_buy, "can purchase")
		_check(not shop.can_purchase_weapon(w, 2, wm).can_buy, "no low grade legend")
		for i in 30:
			var offers: Array = game.BossChest.roll(i, 20, shop, wm)
			for o in offers:
				_check(not o.data is WeaponData or not o.data.legendary, "no bypass from golden chest")
	var gun: WeaponData = game.item_database.get_weapon_by_id("gear_hound")
	for i in 5:
		wm.add_weapon(wm.weapons[0].data)
	var full_count := _rates(16, 3, 20, 8, 1000)
	_check(full_count > 30 and not shop.can_purchase_weapon(gun, 3, wm).can_buy, "full can see and lock, no auto replacement")
	var card = shop.get_slot(0)
	shop._pick_weapon(card, 3, {}, true, true)
	card.price = 80
	shop.lock_slot(0)
	attrs.add_modifier("loss", A.LUCK, -1)
	game.economy_manager.set_materials(500)
	game._on_shop_weapon_sold(5)
	shop.reroll(16, 19.0)
	game._refresh_shop_ui()
	var money: int = game.economy_manager.get_materials()
	var ui = game.shop_ui._offers[0]
	_check(ui.buy.disabled and "幸运" in ui.buy.text and card.is_locked, "lost stats disable a locked legend")
	game._on_shop_item_purchased(0)
	_check(game.economy_manager.get_materials() == money and card.item_data == gun, "failed claim is free")
	attrs.remove_all_from_source("loss")
	game._refresh_shop_ui()
	_check("专武" in ui.kind.text and not ui.buy.disabled, "active card names the rarity")
	_check("机关犬炮" in game.shop_ui._shelf_hint.text and "工程 8" in ui.preview.text, "show availability and gate")
	ui.buy.pressed.emit()
	_check(wm.weapons[5].data == gun and wm.weapons[5].tier == 3 and game.economy_manager.get_materials() == money - 80, "T4 equipped once")
	var tank = game.character_system.get_character_by_id("brawler")
	shop.configure_loadout(tank, wm)
	_check(_rates(16, 3, 100, 30, 256) == 0, "banned ranged filter also applies to engineering cannon")
	print("Legend rolls per 1000, w16: ", samples, " full: ", full_count, " failures: ", failures)
	quit(int(failures != 0))
