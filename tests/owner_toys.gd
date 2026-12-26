# godot --headless --fixed-fps 60 --script res://tests/owner_toys.gd
extends SceneTree

const Toys := preload("res://scripts/economy/toy_box.gd")
var small
const Links := preload("res://scripts/core/item_links.gd")
var failures := 0
var gm
var game
var player
var shop
var toy
var targets := []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(label)


func _run() -> void:
	gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.start_new_game(null, 0, 1, "fist")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	player = game.player
	shop = game.shop_manager
	_rolls()
	await _choose()
	# 由真实场景的命中信号结算武器、追击、吸血和玩具，手动推进玩具时钟。
	game._start_wave(11)
	game.spawner.stop_spawning()
	player.weapon_manager.set_physics_process(false)
	player.set_physics_process(false)
	for i in 7:
		game.spawner._spawn_one()
		var enemy = game.spawner._living.keys().back()
		enemy.set_physics_process(false)
		targets.append(enemy)
	player.attribute_system.add_modifier("test", GameEnums.Attribute.LIFE_STEAL, 100)
	_check_two_discs()
	_check_ball_heal()
	for hz in [30, 60, 120]:
		_disc(hz)
		_ball(hz)
		_fetch(hz)
		_drag_knot(hz)
		_rope(hz)
	_check(Toys.damage(Toys.DISC, 400) == 33 and Toys.damage(Toys.BALL, 400) == 44
			and Toys.damage(Toys.ROPE, 400) == 88, "endless cap")
	game.wave_manager._complete_wave()
	_check(not toy.visible and not toy.is_physics_processing(), "stop at sweep")
	game._sweep.finish()
	game._start_wave(12)
	_check(toy.visible and toy.is_physics_processing() and toy._anchor == player.global_position
			and toy._contacts.is_empty() and toy._power == 32, "reset position and charge next wave")
	game._end_run(false)
	_check(not toy.is_physics_processing() and not toy.visible, "stop at loss")
	print("Owner toy checks at 30/60/120 Hz failed: ", failures)
	quit(int(failures > 0))


func _rolls() -> void:
	small = load("res://scripts/economy/small_chest.gd")
	var wm = player.weapon_manager
	var start := [shop._rng.state, gm.loot_motion.state, wm.attribute_system.combat_rng.state]
	var counts := {Toys.DISC:0, Toys.BALL:0, Toys.ROPE:0}
	for seed_id in range(1, 24001):
		var first := Toys.pick_id(seed_id, 0)
		counts[first] += 1
		if seed_id <= 600:
			var seen := {}
			for n in 3:
				seen[Toys.pick_id(seed_id, n)] = true
			_check(seen.size() == 3 and first == Toys.pick_id(seed_id, 3), "no repeat before all three")
	for id in counts:
		_check(counts[id] >= 7500 and counts[id] <= 8500, "seed spread")
		var item: ItemData = game.item_database.get_item_by_id(id)
		var links := Links.describe(item, wm.attribute_system, wm.weapons, [], true)
		_check(item not in game.item_database.get_all_items() and links.details.size() >= 4, "chest only with details")
	_check(not small.roll(1, 1, small.TREE, shop, wm).any(func(o): return o.data.id in Toys.IDS), "keep tutorial")
	var a: Array = small.roll(1, 10, small.ELITE, shop, wm)
	var b: Array = small.roll(1, 10, small.ELITE, shop, wm, 1)
	_check(a.slice(0, 2) == b.slice(0, 2) and a[2] != b[2], "changing toy keeps rare options")
	_check(start == [shop._rng.state, gm.loot_motion.state, wm.attribute_system.combat_rng.state], "isolated rolls")
	print("First toys across 24000 seeds: ", counts)


func _choose() -> void:
	game._start_wave(10)
	game.spawner.stop_spawning()
	game._small_chests.append_array([small.ELITE, small.TREE, small.ELITE])
	game.wave_manager._complete_wave()
	game._sweep.finish()
	var ui = game.chest_ui
	var cash: int = game.economy_manager.get_materials()
	var first: String = game._chest_options[2].data.id
	ui._choices[2].pressed.emit()
	await process_frame
	_check(game._toy == null and shop.owned_items.is_empty(), "preview never grants")
	ui._skip_btn.pressed.emit()
	ui._claim_btn.pressed.emit()
	var second: String = game._chest_options[2].data.id
	_check(first != second and game._toys_seen == 1, "decline rotates")
	ui._choices[2].pressed.emit()
	ui._claim_btn.pressed.emit()
	ui._claim_btn.pressed.emit()
	toy = game._toy
	_check(shop.owned_items.size() == 1 and toy.id == second and second in player._runner._gear.worn.values(), "wear exactly one")
	_check(not game._chest_options.any(func(o): return o.data.id in Toys.IDS), "no more offers")
	for id in Toys.IDS:
		_check(not shop.can_purchase_item(game.item_database.get_item_by_id(id)), "cannot stack toys")
	ui._skip_btn.pressed.emit()
	ui._claim_btn.pressed.emit()
	_check(cash == game.economy_manager.get_materials(), "free")
	_check(game.hud._toy_icon.texture == toy.icon and not toy.is_physics_processing(), "HUD matches and shop pauses action")


func _reset(id: String) -> void:
	var item: ItemData = game.item_database.get_item_by_id(id)
	var sprite = root.get_node("SpriteGenerator").get_sprite("item_" + id)
	toy.equip(item, sprite, player, game.spawner._living)
	player.current_hp = player.max_hp - 5
	player._leech_cd = 0
	player.global_position = Vector2.ZERO
	toy.begin(11)
	for enemy in targets:
		enemy.global_position = Vector2(-350, 0)
		enemy.current_hp = 1000.0
		enemy.knockback_velocity = Vector2.ZERO


func _check_two_discs() -> void:
	_reset(Toys.DISC)
	var db = game.item_database
	for id in Toys.IDS:
		_check(not db.get_weapon_by_id(id) and id not in ItemData.STRIKERS, "toys have unique impact sources")
	var wm = player.weapon_manager
	wm.add_weapon(db.get_weapon_by_id("fetch_disc"), 0)
	var combo = game._item_strikes
	combo.begin(1, 11, wm.weapons, [db.get_item_by_id("tracer_round")])
	var counter = combo._sources["fetch_disc"]
	var left: int = counter.remaining
	var hp: float = player.current_hp
	targets[0].take_weapon_hit(2, Vector2.UP, 0, false, Toys.DISC)
	_check(counter.remaining == left and player.current_hp == hp, "returning toy cannot start a weapon combo")
	targets[0].take_weapon_hit(2, Vector2.UP, 0, false, "fetch_disc")
	_check(counter.remaining == left - 1 and player.current_hp == hp + 1, "collie disc still leeches and advances follow-up")
	combo.clear()
	wm.remove_weapon(wm.weapons.size() - 1)


func _check_ball_heal() -> void:
	var gains := []
	var record := func(n): gains.append(n)
	player.player_healed.connect(record)
	for missing in [0.0, 0.5, 2.0]:
		_reset(Toys.BALL)
		gains.clear()
		player.current_hp = player.max_hp - missing
		targets[0].global_position = Vector2(16,0)
		toy.on_weapon_hit(Vector2.ZERO)
		toy._physics_process(0.2)
		_check(gains == ([] if missing == 0 else [missing]) and toy._healed == (missing > 0), "announce only actual healing")
		_check(targets[0].current_hp == 985 and player.current_hp == player.max_hp, "full HP retains push")
	player.player_healed.disconnect(record)


func _disc(hz: int) -> void:
	_reset(Toys.DISC)
	var tick := 1.0 / hz
	for frame in 2 * hz:
		toy._physics_process(tick)
	_check(toy._distance == 0 and not toy._active, "no standing charge")
	targets[0].global_position = Vector2(94, 0)
	targets[1].global_position = Vector2(153, 76)
	targets[2].global_position = Vector2(200, -65)
	var hp: float = player.current_hp
	var before: int = player.attribute_system.combat_rng.state
	toy._distance = Toys.DISC_STEP - 1
	player.global_position.x = 1
	toy._physics_process(tick)
	_check(toy._active and game.hud._toy_active, "charged disc leaves")
	for frame in hz:
		player.global_position.y = minf(150, (frame + 1) * tick * 295)
		toy._physics_process(tick)
	_check(targets[0].current_hp == 988 and targets[1].current_hp == 988 and targets[2].current_hp == 1000,
			"return follows player, once per leg at %d" % hz)
	_check(player.current_hp == hp and before == player.attribute_system.combat_rng.state, "no leech or crit draw")
	_reset(Toys.DISC)
	for i in 5:
		targets[i].global_position = Vector2(50 + i * 35, 0)
	toy._distance = Toys.DISC_STEP
	toy._physics_process(1.0)
	_check(targets.reduce(func(total, e): return total + 1000 - e.current_hp, 0) == 72, "large step, 3 hits per leg")
	_check(not toy._active and toy._tip == player.global_position, "return to player")


func _ball(hz: int) -> void:
	_reset(Toys.BALL)
	var tick := 1.0 / hz
	targets[0].global_position = Vector2(240, 0)
	targets[0].take_weapon_hit(1, Vector2.LEFT, 0, false, ItemData.STRIKERS[0])
	_check(not toy._active, "no ball from follow ups")
	targets[0].take_weapon_hit(1, Vector2.LEFT, 0, false, "fist")
	var hp: float = player.current_hp
	var here: Vector2 = targets[0].global_position
	toy.on_weapon_hit(Vector2.ZERO)
	_check(toy._active and toy._anchor == here, "weapon impact spawns a single ball")
	for i in 6:
		targets[i].global_position = here + Vector2(20 + i * 12, 0)
		targets[i].current_hp = 1000
	for frame in hz:
		toy._physics_process(tick)
	_check(player.current_hp == hp, "have to reach the ball")
	player.global_position = here
	toy._physics_process(tick)
	_check(player.current_hp == hp + Toys.HEAL and not toy._active, "one heal per pickup")
	_check(targets.filter(func(e): return e.current_hp == 985 and e.knockback_velocity.x > 0).size() == 4, "capped push")
	toy.on_weapon_hit(Vector2.ZERO)
	_check(not toy._active, "ball cooldown")
	for frame in 4 * hz:
		toy._physics_process(tick)
	toy.on_weapon_hit(Vector2.ONE * 20000)
	_check(toy._active and player.field.has_point(toy._anchor), "wall clamp")
	for frame in 4 * hz + 1:
		toy._physics_process(tick)
	_check(not toy._active and player.current_hp == hp + Toys.HEAL, "missed ball disappears")


func _rope(hz: int) -> void:
	_reset(Toys.ROPE)
	var tick := 1.0 / hz
	for i in 6:
		targets[i].global_position = Vector2(35 + i * 24, 12)
	targets[6].global_position = Vector2(88, 55)
	for frame in hz:
		player.global_position = Vector2.from_angle(TAU * frame / hz) * 95
		toy._physics_process(tick)
	_check(toy._active and toy._contacts.is_empty(), "short circles cannot arm a pull")
	player.global_position = Vector2(Toys.ROPE_SPAN, 0)
	toy._physics_process(tick)
	_check(targets.filter(func(e): return e.current_hp == 970 and e.knockback_velocity.x < 0).size() == 5,
			"five pulls toward knot")
	_check(targets[6].current_hp == 1000 and not toy._active, "off line target safe")
	player.global_position = Vector2(288, -120)
	for frame in ceili(Toys.ROPE_PERIOD * hz) + 1:
		toy._physics_process(tick)
	_check(toy._active and toy._anchor == player.global_position, "new knot after cooldown")


func _fetch(hz: int) -> void:
	_reset(Toys.BALL)
	var tick := 1.0 / hz
	var hp: float = player.current_hp
	toy.on_weapon_hit(Vector2(100, 0))
	for frame in hz:
		toy._physics_process(tick)
	player.position = Vector2(-2, 0)
	toy._physics_process(tick)
	_check(toy._anchor == Vector2(100, 0) and hp == player.current_hp, "ball waits if idle or leaving")
	for frame in ceili(0.2 * hz):
		player.position.x += 80 * tick
		toy._physics_process(tick)
	_check(toy._anchor.x < 100 and player.current_hp == hp + 2, "roll to an approaching dog")


func _drag_knot(hz: int) -> void:
	_reset(Toys.ROPE)
	for enemy in targets:
		enemy.position = Vector2(0, 200)
	var tick := 1.0 / hz
	for frame in hz:
		player.position.x = 300 * (frame + 1) * tick
		toy._physics_process(tick)
	_check(toy._active and toy._anchor.is_equal_approx(Vector2(120, 0)), "no empty snap, drag the knot")
	_check(toy._meter == Toys.METER_STEPS, "hold the full meter until the first catch")
	targets[0].position = toy._anchor + Vector2(0, toy.KNOT_REACH - 1)
	targets[1].position = toy._anchor + Vector2(0, toy.KNOT_REACH + 1)
	for frame in ceili(0.09 * hz):
		toy._physics_process(tick)
	_check(not toy._active and targets[0].current_hp == 970 and targets[0].knockback_velocity.y < 0,
			"catch an enemy running into a taut knot")
	_check(targets[1].current_hp == 1000 and toy._cooldown > 2.4, "outside the knot stays safe")
