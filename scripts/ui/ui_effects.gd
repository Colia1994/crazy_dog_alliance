extends RefCounted


static func fade_in(node: CanvasItem, duration: float = 0.3, delay: float = 0.0) -> Tween:
	# Interactive menus are already readable in the first frame.
	node.modulate.a = 0.80
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(node, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return tw


static func fade_out(node: CanvasItem, duration: float = 0.25, free_after: bool = false) -> Tween:
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(node, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	if free_after:
		tw.tween_callback(node.queue_free)
	return tw


static func slide_in(node: Control, from_offset: Vector2, duration: float = 0.4, delay: float = 0.0) -> Tween:
	var target_pos := node.position
	node.position = target_pos + from_offset
	node.modulate.a = 0.0
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	if delay > 0.0:
		tw.chain().tween_interval(delay)
		tw.set_parallel(true)
	tw.tween_property(node, "position", target_pos, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, duration * 0.5).set_ease(Tween.EASE_OUT)
	return tw


static func scale_bounce(node: Control, duration: float = 0.5, delay: float = 0.0) -> Tween:
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(0.3, 0.3)
	node.modulate.a = 0.0
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, duration * 0.3).set_ease(Tween.EASE_OUT)
	return tw


static func scale_pop(node: Control, target_scale: float = 1.05, duration: float = 0.15) -> Tween:
	node.pivot_offset = node.size / 2.0
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(node, "scale", Vector2(target_scale, target_scale), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return tw


static func scale_reset(node: Control, duration: float = 0.15) -> Tween:
	node.pivot_offset = node.size / 2.0
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return tw


static func pulse_color(node: CanvasItem, color: Color, duration: float = 0.4) -> Tween:
	var original := node.modulate
	var bright := Color(color.r * 1.5, color.g * 1.5, color.b * 1.5, 1.0)
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(node, "modulate", bright, duration * 0.3).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate", original, duration * 0.7).set_ease(Tween.EASE_IN)
	return tw


static func shake(node: Control, strength: float = 8.0, duration: float = 0.3) -> Tween:
	var orig_pos := node.position
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var steps: int = int(duration / 0.04)
	for i in steps:
		var offset := Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
		strength *= 0.85
		tw.tween_property(node, "position", orig_pos + offset, 0.04)
	tw.tween_property(node, "position", orig_pos, 0.04)
	return tw


static func count_up(label: Label, from_val: int, to_val: int, duration: float = 1.0, prefix: String = "", suffix: String = "") -> Tween:
	var tw: Tween = label.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(func(v: float):
		label.text = "%s%d%s" % [prefix, int(v), suffix]
	, float(from_val), float(to_val), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	return tw


static func float_text(parent: Node, text: String, pos: Vector2, color: Color = Color.WHITE, duration: float = 0.8, font_size: int = 18) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = pos
	lbl.z_index = 100
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	var tw: Tween = lbl.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", pos.y - 40.0, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(lbl, "modulate:a", 0.0, duration * 0.6).set_delay(duration * 0.4).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(lbl.queue_free)


static func shrink_out(node: Control, duration: float = 0.3) -> Tween:
	node.pivot_offset = node.size / 2.0
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector2(0.0, 0.0), duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(node, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	return tw


static func flash_white(node: CanvasItem, duration: float = 0.2) -> Tween:
	var tw: Tween = node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(node, "modulate", Color(2.0, 2.0, 2.0, 1.0), duration * 0.3)
	tw.tween_property(node, "modulate", Color.WHITE, duration * 0.7)
	return tw
