# godot --headless --fixed-fps 60 --script res://tests/enemy_readability.gd
extends SceneTree

const Art := preload("res://scripts/utils/enemy_art.gd")
const PHONE_SCALE := 390.0 / 720.0 * 0.9
const TYPES := {
	"basic": EnemyData.EnemyType.BASIC, "fast": EnemyData.EnemyType.FAST,
	"tank": EnemyData.EnemyType.TANK, "ranged": EnemyData.EnemyType.RANGED,
	"elite_ram": EnemyData.EnemyType.ELITE, "elite_oracle": EnemyData.EnemyType.ELITE,
	"boss": EnemyData.EnemyType.BOSS,
}
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var player = load("res://scenes/characters/player.tscn").instantiate()
	root.add_child(player)
	var face_z: int = player.z_index + player._sprite.z_index
	var enemies := {}
	for id: String in TYPES:
		var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
		if TYPES[id] == EnemyData.EnemyType.ELITE:
			enemy.set_script(load("res://scripts/core/elite_enemy.gd"))
		root.add_child(enemy)
		var data := EnemyData.new()
		data.id = id
		data.enemy_type = TYPES[id]
		enemy.setup(data, GameEnums.DangerLevel.D0, 19)
		enemies[id] = enemy
		var sprite: Sprite2D = enemy._art
		# 844×390 横屏，排除贴图四周透明留白，只看实际可见的角色宽度。
		var pixels := sprite.texture.get_image()
		var visible := sprite.get_rect().size.x * sprite.scale.x * PHONE_SCALE
		visible *= float(pixels.get_used_rect().size.x) / pixels.get_width()
		var minimum := 48 if id == "boss" else (31 if id.begins_with("elite_") else 14)
		_check(visible >= minimum, "%s too small on phone (%.1f px)" % [id, visible])
		var radius: int = {"tank": 13, "boss": 26, "elite_ram": 17, "elite_oracle": 17}.get(id, 10)
		for path in ["CollisionShape2D", "HitboxArea/CollisionShape2D", "HurtboxArea/CollisionShape2D"]:
			var shape: CollisionShape2D = enemy.get_node(path)
			var expected := 12 if radius == 10 and path.begins_with("Hurtbox") else radius
			_check(shape.global_transform == Transform2D.IDENTITY and shape.shape.radius == expected,
				id + " changed collision geometry at " + path)
	var caster = enemies.ranged
	caster.target = player
	_check(caster._tick_cast(0.01) and caster._cast_time > 0, "active ranged caster")
	var caster_z: int = caster.z_index + caster._art.z_index
	for id in ["elite_ram", "elite_oracle", "boss"]:
		var enemy = enemies[id]
		var sprite: Sprite2D = enemy._art
		var z: int = enemy.z_index + sprite.z_index
		_check(z > caster_z and z < face_z, id + " must show over casters and under the player face")
		enemy._process(0.0)
		enemy.take_weapon_hit(1, Vector2.UP, 0, true, "hammer")
		enemy._process(0.01)
		_check_arc(id, sprite, Art.BOSS_ARC if id == "boss" else Art.ELITE_ARC)
	print("Enemy phone readability checks failed: ", failures)
	quit(int(failures > 0))


# 读条与敌人共享圆心。暴击抬升、压扁贴图时也不应挡住超过 15% 的弧线。
func _check_arc(id: String, sprite: Sprite2D, radius: float) -> void:
	var pixels := sprite.texture.get_image()
	var rect := sprite.get_rect()
	var covered := 0
	for degree in 360:
		var point := sprite.to_local(Vector2.from_angle(deg_to_rad(degree)) * radius)
		if rect.has_point(point):
			var uv := (point - rect.position) / rect.size
			if pixels.get_pixelv(Vector2i(uv * Vector2(pixels.get_size()))).a >= 0.5:
				covered += 1
	_check(covered <= 54, "%s covers %d degrees during recoil" % [id, covered])
