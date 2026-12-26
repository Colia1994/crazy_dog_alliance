# godot --headless --fixed-fps 60 --script res://tests/item_strikes.gd
extends SceneTree

const Links := preload("res://scripts/core/item_links.gd")
const IDS := ["fist", "revolver", "torch", "wrench"]
var failures := 0
var game
var fx
var db: ItemDatabase
var victims := []
var weapons := []
var items := []
var assists := []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			push_error(label)


func _run() -> void:
	root.size = Vector2i(844, 390)
	var gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	db = game.item_database
	fx = game._item_strikes
	game.player.weapon_manager.set_physics_process(false)
	for i in 4:
		weapons.append({"data":db.get_weapon_by_id(IDS[i]), "tier":0})
		items.append(db.get_item_by_id(ItemData.STRIKERS[i]))
		assists.append(db.get_item_by_id(ItemData.ASSISTS[i]))
	_check(fx._families.is_empty() and not fx.is_physics_processing(), "no item, no work")
	_check_seeds()
	_check_shop()
	game.shop_manager.owned_items.append(items[0])
	game._start_wave(2)
	_check(fx._families.size() == 1 and fx._sources.has("fist"), "wave start loads the purchased item")
	game.spawner.stop_spawning()
	for x in [0, 54, 26, 36, 220]:
		game.spawner._spawn_one()
		var target = game.spawner._living.keys().back()
		target.set_physics_process(false)
		target.global_position = Vector2(x, 170)
		victims.append(target)
	for i in 4:
		_check_contact(i)
	_check_retire()
	print("Item strike checks failed: ", failures)
	quit(int(failures > 0))


func _check_seeds() -> void:
	var combat: int = game.player.attribute_system.combat_rng.state
	var rolls := {}
	fx.begin(99, 10, [weapons[0]], assists)
	_check(fx._families.is_empty(), "a partner alone does not attack")
	for id in range(1, 129):
		fx.begin(id, 10, weapons, items)
		_check(fx._families.size() == 4, "all four weapon families")
		var remaining := []
		for s in fx._families:
			remaining.append(s.remaining)
			rolls[s.remaining] = true
		fx.begin(id, 10, weapons, items + items + assists)
		_check(fx._families.size() == 4, "duplicates do not create more strikes")
		for s in fx._families:
			_check(remaining[s.family] - 1 == s.remaining, "same random roll, partner saves one hit")
		fx.begin(id, 10, [weapons[3]], items)
		_check(fx._families.size() == 1 and fx._families[0].remaining == remaining[3], "separate random streams")
	_check(rolls.size() == 3 and rolls.has(4) and rolls.has(5) and rolls.has(6), "variable but bounded charge")
	_check(combat == game.player.attribute_system.combat_rng.state, "no combat reroll")


func _check_shop() -> void:
	for i in 4:
		var result := Links.describe(items[i], game.player.attribute_system, [weapons[i]], [assists[i]])
		_check(result.stack and result.partners == [assists[i].display_name], "show linked gear")
		_check("3~5" in " ".join(result.details) and ItemData.STRIKE_NAMES[i] in items[i].description, "trigger and card agree")
		var reverse := Links.describe(assists[i], game.player.attribute_system, [weapons[i]], [items[i]])
		_check("3~5" in " ".join(reverse.details), "reverse link")
		var plain := Links.describe(items[i], game.player.attribute_system, [], [])
		_check("未装备" in " ".join(plain.details), "missing school")


func _check_contact(f: int) -> void:
	fx.begin(218, 10, weapons, items)
	for target in victims:
		target.current_hp = 1000
		target.knockback_velocity = Vector2.ZERO
	var s = fx._families[f]
	var hits: int = s.remaining
	for n in hits:
		victims[0].take_weapon_hit(100, Vector2.RIGHT, 0, false, IDS[f])
		_check(fx.is_physics_processing() == (n == hits - 1), "charge only on weapon impact")
	var next: int = s.remaining
	var before := victims.map(func(e): return e.current_hp)
	game.player.current_hp = game.player.max_hp - 3
	game.player._leech_cd = 0.0
	var rng: int = game.player.attribute_system.combat_rng.state
	fx._physics_process(fx.DELAY[f] - 0.01)
	_check(victims.map(func(e): return e.current_hp) == before, "no early damage")
	fx._physics_process(0.011)
	var struck := []
	for i in victims.size():
		var loss: float = before[i] - victims[i].current_hp
		if loss > 0:
			struck.append(i)
			_check(loss == 14.0 and victims[i].impact_source == ItemData.STRIKERS[f], "wave cap and source")
	_check(struck == [[0, 2], [2], [0, 2, 3], [0, 2, 3]][f], "nearest valid targets of family %d" % f)
	if f == 3:
		_check(victims[2].knockback_velocity.x < 0, "magnet pulls inwards")
	_check(game.player.attribute_system.combat_rng.state == rng, "no extra crit or leech roll")
	for n in 25:
		fx.record(victims[0], IDS[f], 1)
	_check(s.remaining == next, "cooldown rejects pellets and chains")
	fx._physics_process(0.66)
	_check(not fx.is_physics_processing(), "no idle animation ticking")
	fx.record(victims[0], IDS[f], 1)
	_check(s.remaining == next - 1, "cooldown releases")


func _check_retire() -> void:
	fx.begin(218, 10, weapons, items)
	for i in fx._families[1].remaining:
		fx.record(victims[0], "revolver", 18)
	var hp: float = victims[2].current_hp
	victims[2].retire()
	fx._physics_process(0.10)
	_check(victims[2].current_hp == hp, "departing target cannot take a ricochet")
	for i in fx._families[2].remaining:
		fx.record(victims[0], "torch", 24)
	game.wave_manager._complete_wave()
	_check(not fx.is_physics_processing() and fx._sources.is_empty() and fx._families.is_empty(), "wave ends cancel pending strikes")
