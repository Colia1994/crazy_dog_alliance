# godot --headless --fixed-fps 60 --script res://tests/roof_raiders.gd
extends SceneTree

const Art := preload("res://scripts/utils/enemy_art.gd")


func _initialize() -> void:
	var failures := 0
	for id in Art.IDS:
		# 缩到横屏手机可见尺寸，再对照左右翻转后的剪影和色块。
		# 原图与镜像过于相似，追击和转身的方向感就会消失。
		var px := Art.render(id)
		var size := Vector2(Art.logical_size(id)) * float(Art.BATTLE_SCALE[id]) * 0.9 * 390.0 / 720.0
		px.resize(roundi(size.x), roundi(size.y), Image.INTERPOLATE_LANCZOS)
		var distinct := 0
		var visible := 0
		for y in px.get_height():
			for x in px.get_width() / 2:
				var a := px.get_pixel(x, y)
				var b := px.get_pixel(px.get_width() - 1 - x, y)
				if maxf(a.a, b.a) < 0.5:
					continue
				visible += 1
				if absf(a.a - b.a) >= 0.5 or absf(a.get_luminance() - b.get_luminance()) >= 0.16:
					distinct += 1
		print(id, " direction contrast ", distinct, "/", visible)
		if visible == 0 or distinct < visible * 0.30:
			push_error(id + " unreadable facing direction")
			failures += 1
	print("Rooftop raider checks failed: ", failures)
	quit(int(failures > 0))
