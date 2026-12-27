extends "res://scripts/ui/screen_page.gd"

const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")
const Motion = preload("res://scripts/utils/dog_motion.gd")
const Art = preload("res://scripts/utils/dog_portraits.gd")
# Feet and size in the same 1280×720 reference space as the rooftop.
const LINEUP := {
	"apprentice": Vector3(668, 528, 208),
	"ranger": Vector3(1147, 536, 210),
	"well_rounded": Vector3(902, 603, 290),
}

signal start_pressed()
signal quit_pressed()

var _start_btn: Button
var _quit_btn: Button
var _music_btn: Button
var _sound_button: Button
var _sound_panel := preload("res://scripts/ui/sound_panel.gd").new()
var _dogs := {}
var _pats := {}
var _hearts := {}


class Heart extends Control:
	func _draw() -> void:
		# 两片圆弧在底端收尖。
		var path := PackedVector2Array()
		for n in 64:
			var t := n * TAU / 64
			path.append(Vector2(16 * pow(sin(t), 3),
					-13 * cos(t) + 5 * cos(2*t) + 2 * cos(3*t) + cos(4*t)))
		draw_colored_polygon(path, Color("ef5368"))
		path.append(path[0])
		draw_polyline(path, A.PAPER, 2.5, true)
		draw_arc(Vector2(-8,-4),4,PI,PI*1.5,10,A.PAPER,2.0,true)

var _elapsed := 0.0
var _halo := GradientTexture2D.new()


var _first_roster: Control


func _exit_tree() -> void:
	if _first_roster:
		_first_roster.free()


func _ready() -> void:
	GameManager.prepare_match()
	_first_roster = GameManager.prepare_first_roster()
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0)])
	_halo.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5,0.5)
	_halo.fill_to = Vector2(1,0.5)
	_halo.width = 256
	_halo.height = 256
	_build_ui()
	add_child(_sound_panel)
	_fit_screen([_sound_panel])
	_start_btn.grab_focus()


func _build_ui() -> void:
	A.label(self,"P A W   S U R V I V O R S",Rect2(143,139,416,38),18,A.GOLD)
	for i in 2:
		var title := A.label(self,["汪星人","幸存者"][i],Rect2(88+228*i,176,242,122),76,
				[A.GOLD,A.PAPER][i],HORIZONTAL_ALIGNMENT_LEFT,true)
		title.add_theme_constant_override("outline_size", 2)
	var caption := "击败第 %d 波首领，开宝箱挑战无尽" % GameManager.max_waves
	if GameManager.progress.best_wave > GameManager.max_waves:
		var record := "本机纪录" if GameManager.progress_error == OK else "本次纪录"
		caption = "无尽挑战    ·    %s  %d 波" % [record, GameManager.progress.best_wave]
	A.label(self,caption,Rect2(94,302,470,49),22,Color("e3d9f3"))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 18)
	A.place(self,actions,Rect2(96,401,444,68))
	_start_btn = A.button(actions,"挑选队员    →",Rect2(),A.GOLD,true,25)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(_on_start_pressed)
	_quit_btn = A.button(actions,"退出",Rect2(),A.LINE,false,20)
	_quit_btn.custom_minimum_size.x = 112
	_quit_btn.pressed.connect(_on_quit_pressed)
	_music_btn = A.button(self,"",Rect2(96,495,213,68),A.MINT,false,22)
	_music_btn.pressed.connect(Soundtrack.toggle)
	Soundtrack.enabled_changed.connect(_show_music)
	_show_music(Soundtrack.enabled)
	_sound_button = A.button(self, "游戏设置", Rect2(327,495,213,68), A.LINE, false, 22)
	_sound_button.pressed.connect(_sound_panel.open)
	_round_button(_sound_button)
	_round_button(_start_btn)
	_round_button(_quit_btn)
	A.label(self,"拖动走位，武器会自动攻击附近的敌人",Rect2(97,609,466,38),17,A.DIM)
	for id in LINEUP:
		var mark: Vector3 = LINEUP[id]
		var dog := A.icon(self, SpriteGenerator.get_sprite("dog_" + id), Rect2(0,0,mark.z,mark.z))
		dog.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		dog.pivot_offset = dog.size / 2
		dog.mouse_filter = Control.MOUSE_FILTER_STOP
		dog.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		dog.gui_input.connect(_pet.bind(id))
		_dogs[id] = dog
		var heart := Heart.new()
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heart.hide()
		add_child(heart)
		_hearts[id] = heart
	_update_dogs()
	UIEffects.fade_in(self, 0.08)


func _round_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := button.get_theme_stylebox(state) as StyleBoxFlat
		box.set_corner_radius_all(16)
		box.shadow_size = 0
		box.set_border_width_all(1)
		if state == "focus":
			box.set_border_width_all(2)
			box.set_expand_margin_all(4.0)
			box.set_corner_radius_all(20)


func _show_music(enabled: bool) -> void:
	_music_btn.text = "声音    %s" % ("开" if enabled else "关") + _sound_panel.mute_shortcut()
	A.style(_music_btn, A.MINT if enabled else A.LINE)
	_round_button(_music_btn)


func _pet(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not _pats.has(id) or _elapsed - _pats[id] > 0.38:
			_pats[id] = _elapsed
			Soundtrack.jingle()


func _process(delta: float) -> void:
	_elapsed += delta
	_update_dogs()


func _update_dogs() -> void:
	for id in LINEUP:
		var mark: Vector3 = LINEUP[id]
		var dog: TextureRect = _dogs[id]
		var pose := Motion.pose(id, _elapsed)
		dog.position = Vector2(mark.x - mark.z * 0.5, mark.y - mark.z * 0.96) + pose.origin * mark.z
		dog.scale = pose.get_scale()
		dog.rotation = pose.get_rotation()
		var blink := Motion.blink(id, _elapsed)
		if _pats.has(id):
			var time: float = _elapsed - _pats[id]
			var heart: Heart = _hearts[id]
			heart.visible = time < 0.76
			if heart.visible:
				var bounce := sin(clampf(time / 0.36, 0, 1) * PI)
				blink = time < 0.21
				dog.rotation += bounce * (0.14 if id == "ranger" else -0.13)
				dog.position.y -= bounce * (18 if id == "apprentice" else 10)
				heart.position = Vector2(mark.x + 26 * sin(time*4), mark.y - mark.z - time*74)
				heart.modulate.a = 1.0 - smoothstep(0.48, 0.76, time)
				heart.scale = Vector2.ONE * smoothstep(0, 0.12, time)
			else:
				_pats.erase(id)
		dog.texture = SpriteGenerator.get_sprite(("blink_" if blink else "dog_") + id)


func _wash(rect: Rect2, first: Color, last: Color, horizontal := false) -> void:
	var p := rect.position
	var q := rect.end
	draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),
			PackedColorArray([first,last,last,first] if horizontal else [first,first,last,last]))


func _draw() -> void:
	# The scenery is cached by CanvasItem. Only the three dogs move each frame.
	var bounds := _screen_rect
	var x0 := bounds.position.x
	var x1 := bounds.end.x
	var width := bounds.size.x
	if bounds.position.y < 0:
		draw_rect(Rect2(Vector2(x0, bounds.position.y), Vector2(width, -bounds.position.y)), Color("302650"))
	_wash(Rect2(x0,0,width,230), Color("302650"),Color("a16293"))
	_wash(Rect2(x0,230,width,270), Color("a16293"),Color("ffa273"))
	var sun := Vector2(916,264)
	draw_texture_rect(_halo,Rect2(sun-Vector2(478,463),Vector2(956,926)),false,Color("ff8e5fcc"))
	for i in 54:
		var p := Vector2(409+(i*193)%864, 10+(i*71+i*i*17)%255)
		if p.distance_to(sun) < 207: continue
		draw_circle(p, 0.8 + (i%5) * 0.19, Color("fff4d8bb"),true,-1,true)
		if i%8 == 0:
			draw_texture_rect(_halo,Rect2(p-Vector2(20,20),Vector2(40,40)),false,Color("fff1c070"))
			draw_line(p-Vector2(5,0),p+Vector2(5,0),A.PAPER,1,true)
			draw_line(p-Vector2(0,6),p+Vector2(0,6),A.PAPER,1,true)
	var disc := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 144:
		var radius := Vector2.from_angle(i*TAU/144)
		disc.append(sun + radius*181)
		colors.append(Color("fff3b1").lerp(Color("ff8069"), (radius.y+1.0)/2.0))
	draw_polygon(disc,colors)
	draw_arc(sun,181,0,TAU,145,Color("ffedba88"),1,true)
	# Streaks of haze and swifts silhouetted against the sun.
	for tuft in [Rect2(620,173,230,6),Rect2(695,185,130,3),Rect2(1004,208,255,6),Rect2(1035,196,143,3)]:
		var p: Vector2 = tuft.position
		var w := Vector2(tuft.size.x,0)
		var h := Vector2(0,tuft.size.y)
		draw_colored_polygon(PackedVector2Array([p,p+w*0.57-h,p+w,p+w*0.36+h*0.6]),Color("fff5d653"))
	for bird in [Vector3(982,148,13), Vector3(925,180,17), Vector3(967,190,9)]:
		for side in [-1,1]:
			var wing := PackedVector2Array()
			for i in 12:
				var t := i/11.0
				wing.append(Vector2(bird.x,bird.y) + Vector2(t*side, t*t*0.8-t*1.0+side*t*0.17)*bird.z)
			draw_polyline(wing, Color("6b4363"),bird.z*0.13,true)
	_skyline()
	_wash(Rect2(x0,489,width,bounds.end.y-489),Color("573b66"),A.INK)
	for x in range(-450,2000,136):
		draw_line(Vector2(915+(x-915)*0.45,489),Vector2(x,bounds.end.y),Color("a183b42f"),1.5,true)
	for y in [506,541,598,689]:
		draw_line(Vector2(x0,y),Vector2(x1,y),Color("a183b42f"),1.5,true)
	draw_rect(Rect2(x0,486,width,3),Color("ffb589"))
	_wash(Rect2(x0,bounds.position.y,425-x0,bounds.size.y), Color("17122d"),Color("211937fa"),true)
	_wash(Rect2(425,bounds.position.y,384,bounds.size.y),Color("211937fa"),Color("24183800"),true)
	for id in LINEUP:
		var mark: Vector3 = LINEUP[id]
		draw_texture_rect(_halo,Rect2(mark.x-mark.z*0.76,mark.y-mark.z*0.29,mark.z*1.52,mark.z*0.58),
				false,Color(Art.accent(id),0.26))
		draw_texture_rect(_halo,Rect2(mark.x-mark.z*0.46,mark.y-mark.z*0.1,mark.z*0.92,mark.z*0.2),
				false,Color("0f0a20ef"))
	# A small paw next to the wordmark.
	draw_set_transform(Vector2(112,158),-0.22)
	for p in [Vector2(-14,-3),Vector2(-5,-11),Vector2(5,-11),Vector2(14,-3)]:
		draw_circle(p,4,A.GOLD,true,-1,true)
	for p in [Vector2(-5,7),Vector2(5,7),Vector2(0,3)]:
		draw_circle(p,7,A.GOLD,true,-1,true)
	draw_set_transform(Vector2.ZERO)


func _skyline() -> void:
	for layer in 2:
		var color := Color("87557b") if layer == 0 else Color("43385f")
		var x := 445.0
		for i in 40:
			var width := float(37 + ((i*43+layer*73)%58))
			var top := 351 + layer*78 - ((i*35 + layer*89)%109)
			if absf(x-895) < 145: top += 65
			_wash(Rect2(x,top,width,490-top),color,color.darkened(0.38))
			if i%3 == 2:
				draw_colored_polygon(PackedVector2Array([Vector2(x,top),Vector2(x+width,top),
						Vector2(x+width*0.79,top-19),Vector2(x+width*0.21,top-19)]),color)
			else:
				draw_rect(Rect2(x+width*0.13,top-9,width*0.57,9),color)
			if i % 3 == 0:
				draw_line(Vector2(x+13,top-60),Vector2(x+13,top),color,2,true)
				draw_circle(Vector2(x+13,top-60),2,Color("ffaca0"),true,-1,true)
			for row in 9:
				var y := top + 12 + row*16
				for col in 3:
					if (row*17+i*11+col*3+row*col)%10 < 6: continue
					draw_rect(Rect2(x+6+col*width*0.3,y,width*0.16,4),
							Color("ffbd93b2") if row%2 == 0 else Color("f8b59d5e"))
			x += width + 1
			if x > _screen_rect.end.x: break


func _on_start_pressed() -> void:
	if _start_btn.disabled:
		return
	_start_btn.disabled = true
	start_pressed.emit()
	GameManager.go_to_character_select(_first_roster)
	_first_roster = null


func _on_quit_pressed() -> void:
	quit_pressed.emit()
	get_tree().quit()
