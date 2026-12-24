extends SceneTree

const Progress := preload("res://scripts/core/crew_progress.gd")
const RECRUITS := {"schnauzer":"xiaoxue", "ranger":"collie", "mage":"samoyed", "engineer":"dachshund"}
var failures := 0
var team := CharacterSystem.new()
var db := ItemDatabase.new()
var shop
var gm


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	shop = load("res://scripts/economy/shop_manager.gd").new()
	for node in [team, db, shop]:
		root.add_child(node)
	gm = root.get_node("GameManager")
	var temp := FileAccess.create_temp(FileAccess.WRITE, "paws", "cfg", true)
	var path := temp.get_path_absolute()
	temp.close()
	gm.progress = Progress.new(path)
	_check(team.get_unlocked_characters().size() == 12, "fresh profile")
	var pepper := team.get_character_by_id("schnauzer")
	var snow := team.get_character_by_id("xiaoxue")
	_check(not gm.start_new_game(snow) and gm.current_character == null, "lock also enforced at launch")
	_check(gm.start_new_game(pepper), "start with ordinary schnauzer")
	gm.sync_wave(19)
	gm.finish_run(true, team)
	_check(gm.progress.wins.is_empty(), "no early unlock")
	gm.start_new_game(pepper)
	gm.sync_wave(20)
	gm.finish_run(false, team)
	_check(not gm.is_unlocked(snow) and gm.newly_unlocked == null, "boss defeat or timeout")
	# Capture a stale second window. It must not undo the first window's win on disk.
	var other := Progress.new(path)
	var count := 12
	for id in RECRUITS:
		var dog := team.get_character_by_id(RECRUITS[id])
		_check(not gm.is_unlocked(dog), "other wins do not open " + dog.id)
		var winner := team.get_character_by_id(id)
		gm.start_new_game(winner)
		gm.sync_wave(20)
		gm.finish_run(true, team)
		count += 1
		_check(gm.newly_unlocked == dog and gm.progress_error == OK, "recruit " + dog.id)
		gm.progress = Progress.new(path)
		_check(team.get_unlocked_characters().size() == count and gm.start_new_game(dog), "reload " + dog.id)
		_check(gm.newly_unlocked == null, "notice expires on restart")
		gm.start_new_game(winner)
		gm.sync_wave(20)
		gm.finish_run(true, team)
		_check(gm.newly_unlocked == null, "no second notice")
	_check(other.record("well_rounded") == OK and Progress.new(path).wins.size() == 5, "merge wins")
	# 老存档没有无尽字段。另一个窗口记下的新纪录和新增队员应能相互保留。
	_check(other.best_wave == 0 and other.record_wave(37) == OK, "existing save accepts endless record")
	_check(gm.progress.record_wave(25) == OK and gm.progress.best_wave == 37, "stale window keeps higher record")
	_check(gm.progress.record("brawler") == OK, "merge another dog")
	var saved = Progress.new(path)
	_check(saved.best_wave == 37 and saved.wins.size() == 6, "round trip both records")
	DirAccess.remove_absolute(path)
	_test_shops()
	print("Crew progress checks failed: ", failures)
	quit(int(failures > 0))


func _test_shops() -> void:
	shop.item_database = db
	var wm = load("res://scripts/core/weapon_manager.gd").new()
	for dog in team.get_all_characters():
		shop.configure_loadout(dog, wm)
		var starter := db.get_weapon_by_id(dog.default_weapon_id())
		wm.add_weapon(starter)
		var seen := false
		for seed_id in range(1, 65):
			shop.set_run_seed(seed_id)
			shop.generate_shop(1, 0)
			for slot in shop.get_slots():
				if slot.is_weapon and not slot.item_data.owner_id.is_empty():
					_check(slot.item_data == starter and slot.item_data.owner_id == dog.id, "owner shop only")
					if slot.item_tier == 0:
						_check(shop.can_purchase_weapon(starter, 0, wm).will_merge, "signature merges like ordinary weapon")
						seen = true
		_check(seen != dog.unlocked_by_default, dog.id + " access to signature merges")
		for owner in RECRUITS.values():
			var w := db.get_weapon_by_id(team.get_character_by_id(owner).default_weapon_id())
			_check(shop.can_purchase_weapon(w, 0, wm).can_buy == (owner == dog.id), "purchase gate")
		wm.remove_weapon(0)
	shop.configure_loadout(null, null)
	wm.free()
