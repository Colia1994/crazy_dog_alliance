extends RefCounted

# Shared menu palette, typography and rounded panels.
const INK := Color("151126")
const CARD := Color("2a2344")
const LINE := Color("534674")
const GOLD := Color("ffd675")
const MINT := Color("61e3cc")
const PAPER := Color("fff4e4")
const DIM := Color("dfd7ed")
const CORAL := Color("ff7087")
const TIERS := [Color("f2eff5"), Color("63baff"), Color("cf94ff"), Color("ffab47")]
const RARITY := ["普通", "稀有", "史诗", "传说"]

static func box(fill: Color, edge: Color, stroke := 2, depth := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(stroke)
	s.set_corner_radius_all(11)
	s.corner_detail = 12
	s.shadow_color = Color("0c091f70")
	s.shadow_offset = Vector2(0,depth * 0.6)
	s.shadow_size = depth * 2
	return s

static func place(parent: Control, node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size
	parent.add_child(node)

static func label(parent: Control, title: String, rect: Rect2, px: int, tint := PAPER,
		align := HORIZONTAL_ALIGNMENT_LEFT, bold := false) -> Label:
	var lbl := Label.new()
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lbl.text = title
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", tint)
	# 小号汉字使用字体自身的笔画，避免同色描边填满字腔。
	if bold and px >= 40:
		lbl.add_theme_constant_override("outline_size", 1)
		lbl.add_theme_color_override("font_outline_color", tint)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(parent, lbl, rect)
	return lbl

static func button(parent: Control, title: String, rect: Rect2, tint := LINE, solid := false, px := 18) -> Button:
	var b := Button.new()
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Acknowledge contact now. Commands stay on release so a drag can cancel.
	b.button_down.connect(Soundtrack.tap)
	b.text = title
	b.add_theme_font_size_override("font_size",px)
	style(b, tint, solid)
	place(parent,b,rect)
	return b

static func style(b: Button, tint: Color, solid := false) -> void:
	b.begin_bulk_theme_override()
	var bg := tint if solid else CARD
	b.add_theme_stylebox_override("normal", box(bg,tint,1,2))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.10),PAPER,1,3))
	b.add_theme_stylebox_override("pressed", box(bg.darkened(0.23),PAPER,2))
	b.add_theme_stylebox_override("disabled", box(Color("231e39"),Color("3c3355"),1))
	var ring := box(Color.TRANSPARENT,PAPER if solid else GOLD)
	ring.set_expand_margin_all(3)
	b.add_theme_stylebox_override("focus", ring)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state, INK if solid else PAPER)
	b.add_theme_color_override("font_disabled_color", Color("c8bedb"))
	b.end_bulk_theme_override()

static func icon(parent: Control, texture: Texture2D, rect: Rect2) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(parent,view,rect)
	return view

static func panel(parent: Control, rect: Rect2, fill := CARD, edge := LINE) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel",box(fill,edge,2,5))
	place(parent,p,rect)
	return p
