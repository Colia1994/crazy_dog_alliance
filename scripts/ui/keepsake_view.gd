extends Control

const A := preload("res://scripts/ui/arcade.gd")
var _icon: TextureRect
var _name: Label
var _effect: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(272, 56)
	_icon = A.icon(self, null, Rect2(0,3,50,50))
	_name = A.label(self, "", Rect2(60,0,212,26), 16, A.PAPER)
	_effect = A.label(self, "", Rect2(60,26,214,26), 15, A.DIM)


func display(id: String, info: Dictionary, preview := false) -> void:
	visible = not info.is_empty()
	if not visible:
		return
	_icon.texture = SpriteGenerator.get_sprite("keepsake_" + id)
	_name.text = "%s   %s" % [info.name, "已生效" if info.active else "专属"]
	_effect.text = "%s   %s" % [info.condition, info.effect]
	_name.add_theme_color_override("font_color", A.MINT if info.active else A.PAPER)
	_icon.modulate = Color.WHITE if preview or info.active else Color(1,1,1,0.72)
