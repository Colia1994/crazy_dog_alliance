extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/keepsake.gd
const Keepsake := preload("res://scripts/core/keepsake.gd")
const A := GameEnums.Attribute
const EXPECTED := {
	"well_rounded": ["搪瓷饭盆", A.HARVESTING, 2, "收获 +2"],
	"apprentice": ["沙发弹簧", A.ATTACK_SPEED, 5, "攻速 +5%"],
	"brawler": ["铆钉项圈", A.ARMOR, 1, "护甲 +1"],
	"one_armed": ["竞速钉鞋", A.SPEED, 6, "移速 +6%"],
	"gladiator": ["百宝腰包", A.DODGE, 4, "闪避 +4%"],
	"ranger": ["巡回飞盘", A.SPEED, 5, "移速 +5%"],
	"hunter": ["棱镜发夹", A.CRIT_CHANCE, 4, "暴击 +4%"],
	"mage": ["火花铃铛", A.ATTACK_SPEED, 5, "攻速 +5%"],
	"engineer": ["磁力扳手", A.HP_REGEN, 1, "回复 +1"],
	"entrepreneur": ["集点卡", A.LUCK, 8, "幸运 +8"],
	"chunky": ["夜巡哨", A.ARMOR, 1, "护甲 +1"],
	"schnauzer": ["胡须梳", A.CRIT_CHANCE, 4, "暴击 +4%"],
	"xiaoxue": ["雪花发夹", A.DODGE, 4, "闪避 +4%"],
	"collie": ["口哨", A.ATTACK_SPEED, 5, "攻速 +5%"],
	"samoyed": ["奶油围巾", A.HP_REGEN, 1, "回复 +1"],
	"dachshund": ["卷尺", A.RANGE, 8, "射程 +8%"],
}
const NEXT_WEAPON := {"brawler":"knife", "ranger":"revolver", "gladiator":"hammer",
	"mage":"laser_gun", "engineer":"rivet_gun", "xiaoxue":"fist", "collie":"pistol",
	"samoyed":"torch", "dachshund":"wrench"}
var failures := 0
var attrs := AttributeSystem.new()
var db := ItemDatabase.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	var characters := CharacterSystem.new()
	for node in [attrs, characters, db]:
		root.add_child(node)
	var roster := characters.get_all_characters()
	_check(roster.size() == 16 and Keepsake.RULES.size() == 16, "one keepsake per dog")
	for dog in roster:
		_test_dog(dog)
	for id in ["", "unknown"]:
		attrs.reset()
		var baseline := attrs.snapshot()
		Keepsake.apply(attrs, "apprentice", [], 1, 5)
		_check(Keepsake.describe(id, [], 20, 20).is_empty(), "missing dog has no preview")
		_check(Keepsake.apply(attrs, id, [], 20, 20).is_empty() and attrs.snapshot() == baseline,
				"clear a previous owner")
	for item in db.get_all_items():
		for entry in EXPECTED.values():
			_check(entry[0] != item.display_name, "not sold in the shop")
	print("Keepsake checks failed: ", failures)
	quit(int(failures > 0))


func _test_dog(dog: CharacterData) -> void:
	var id := dog.id
	var expected: Array = EXPECTED[id]
	var wm = load("res://scripts/core/weapon_manager.gd").new()
	wm.add_weapon(db.get_weapon_by_id(dog.default_weapon_id()))
	if id == "gladiator":
		wm.add_weapon(db.get_weapon_by_id("knife"))
		wm.add_weapon(db.get_weapon_by_id("knife"), 1) # 同名不同阶仍只算一种。
	if id == "ranger":
		wm.add_weapon(db.get_weapon_by_id("laser_gun")) # 远程武器，按元素伤害加成。
	if id == "schnauzer":
		wm.merge_weapon_at(0)
	attrs.reset()
	attrs.apply_character_bonuses(dog)
	var baseline := attrs.snapshot()
	var off := Keepsake.apply(attrs, id, wm.weapons, 3, 4)
	_check(not off.active and attrs.snapshot() == baseline, id + " below threshold")
	_check(off.name == expected[0] and off.effect == expected[3] and not off.condition.is_empty(), id + " preview")

	var wave := 3
	var level := 4
	if NEXT_WEAPON.has(id):
		wm.add_weapon(db.get_weapon_by_id(NEXT_WEAPON[id]))
	elif id in ["one_armed", "hunter", "schnauzer"]:
		wm.merge_weapon_at(0)
	elif id == "apprentice":
		level += 1
	else:
		wave += 1
	seed(218)
	var reference := randi()
	seed(218)
	var combat := attrs.combat_rng.state
	var preview := Keepsake.describe(id, wm.weapons, wave, level)
	_check(preview.active and attrs.snapshot() == baseline, id + " read-only preview")
	var boosted := baseline.duplicate()
	boosted[expected[1]] += expected[2]
	for i in 2:
		var on := Keepsake.apply(attrs, id, wm.weapons, wave, level)
		_check(on == preview and attrs.snapshot() == boosted, id + " exactly one bonus")
	_check(randi() == reference and combat == attrs.combat_rng.state, id + " RNG unchanged")
	if id in ["one_armed", "hunter", "schnauzer"]:
		wm.merge_weapon_at(0)
		_check(Keepsake.apply(attrs, id, wm.weapons, wave, level).active, id + " above minimum tier")
	if wave == 3 and level == 4:
		wm.remove_weapon(wm.weapons.size() - 1)
	var reset := Keepsake.apply(attrs, id, wm.weapons, 3, 4)
	_check(reset == off and attrs.snapshot() == baseline, id + " reversible without affecting the dog")
	wm.free()
