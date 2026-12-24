# godot --headless --fixed-fps 60 --script res://tests/attack_art.gd
extends SceneTree

const Art := preload("res://scripts/utils/shot_art.gd")
const SHOT := "res://scenes/weapons/projectile.tscn"
const SWING := "res://scenes/weapons/melee_attack.tscn"
const ENEMY := "res://scenes/enemies/enemy_base.tscn"

var failures := 0
var attrs := AttributeSystem.new()
var db := ItemDatabase.new()


class Dummy extends Node2D:
	var damage := 0.0
	var impulse := Vector2.ZERO

	func take_damage(amount: float, direction := Vector2.ZERO, force := 0.0) -> void:
		damage += amount
		impulse += direction * force


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	root.add_child(attrs)
	root.add_child(db)
	_check_art()
	_check_attacks()
	_check_hits()
	print("Attack art checks failed: ", failures)
	quit(1 if failures else 0)


func _check_art() -> void:
	var old_sizes := {"bullet_normal": Vector2(10,10), "bullet_laser": Vector2(16,8),
			"bullet_fire": Vector2(12,12), "bullet_ball": Vector2(10,10),
			"bullet_rocket": Vector2(14,10), "melee_slash": Vector2(32,32)}
	var sprites = root.get_node("SpriteGenerator")
	var pixels := {}
	seed(543)
	var expected := randi()
	seed(543)
	for key in Art.IDS:
		var texture: ImageTexture = sprites.get_sprite(key)
		_check(texture != null, key + " missing from sprite cache")
		if texture == null:
			continue
		if old_sizes.has(key):
			_check(texture.get_size() == old_sizes[key], key + " logical size")
			old_sizes.erase(key)
		var image := texture.get_image()
		_check(image.has_mipmaps() and image.get_size() == Vector2i(texture.get_size() * 8), key + " detail")
		_check(image.get_used_rect().has_area() and image.get_pixel(0,0).a == 0, key + " bounds")
		pixels[hash(image.get_data())] = true
		_check(image.get_data() == Art.create(key).get_image().get_data(), key + " stable raster")
	_check(pixels.size() == Art.IDS.size() and old_sizes.is_empty(), "unique art and existing keys")
	_check(randi() == expected, "drawing consumed gameplay RNG")


func _check_attacks() -> void:
	var shots := {}
	var sprites = root.get_node("SpriteGenerator")
	for w in db.get_all_weapons():
		var ranged := w.weapon_type == WeaponData.WeaponType.RANGED
		var attack = load(SHOT if ranged else SWING).instantiate()
		root.add_child(attack)
		attack.setup(Vector2.DOWN, w, 0, attrs)
		var icon: Sprite2D = attack.get_node("Sprite2D")
		_check(attack.z_index < -1, w.id + " should render below enemy telegraphs")
		_check(icon.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, w.id + " filter")
		if ranged:
			_check(icon.texture == sprites.get_sprite(Art.WEAPON_SHOTS[w.id]), w.id + " projectile")
			shots[icon.texture] = true
			_check(attack.max_range == DamageCalculator.reach(w, 0, attrs), w.id + " projectile range")
		else:
			_check(attack._effect_reach == DamageCalculator.reach(w, 0, attrs), w.id + " visual reach")
		attack.free()
	_check(shots.size() == 16 and Art.WEAPON_SHOTS.size() == shots.size(), "each ranged weapon has a distinct projectile")


func _check_hits() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	var enemies := []
	for x in [0, 76, 77]:
		var target = load(ENEMY).instantiate()
		arena.add_child(target)
		target.position.x = x
		target.current_hp = 100.0
		enemies.append(target)
	var dummy := Dummy.new()
	arena.add_child(dummy)
	dummy.add_to_group("enemies")
	var expected := RandomNumberGenerator.new()
	attrs.combat_rng.seed = 48
	expected.seed = 48
	var rocket = load(SHOT).instantiate()
	arena.add_child(rocket)
	rocket.setup(Vector2.UP, db.get_weapon_by_id("rocket_launcher"), 0, attrs)
	rocket.crit_chance_total = 1.0
	rocket._try_hit(enemies[0])
	expected.randf()
	_check(enemies[0].current_hp == 58.0 and enemies[0].impact_direction == Vector2.UP, "rocket direct crit")
	_check(enemies[1].current_hp == 79.0 and enemies[1].impact_direction == Vector2.RIGHT
			and enemies[1].knockback_velocity == Vector2.ZERO, "splash edge, direction and no knockback")
	_check(enemies[0].impact_critical and enemies[1].impact_critical
			and enemies[1].impact_source == "rocket_launcher", "splash carries original crit")
	_check(enemies[2].current_hp == 100 and dummy.damage == 21, "outside radius and legacy target")
	_check(attrs.combat_rng.state == expected.state, "single crit roll for area hit")
	var hammer = load(SWING).instantiate()
	arena.add_child(hammer)
	hammer.setup(Vector2.LEFT, db.get_weapon_by_id("hammer"), 0, attrs)
	hammer._apply_damage(enemies[1])
	hammer._apply_damage(dummy)
	expected.randf()
	expected.randf()
	_check(not enemies[1].impact_critical and enemies[1].impact_source == "hammer"
			and enemies[1].knockback_velocity == Vector2(220,0) and enemies[1].current_hp == 61.0,
			"normal melee hit and radial impulse")
	_check(dummy.damage == 39.0 and dummy.impulse == Vector2(-220,0), "old target at thrust origin")
	_check(attrs.combat_rng.state == expected.state, "melee rolls unaffected")
	arena.free()
