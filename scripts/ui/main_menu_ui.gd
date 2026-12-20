extends Control

const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")
signal start_pressed()
signal quit_pressed()
var _start_btn: Button
var _quit_btn: Button
var _music_btn: Button

func _ready() -> void:
	_build_ui()
	_start_btn.grab_focus()


func _build_ui() -> void:
	var tag := A.label(self,"C R A Z Y    D O G    A L L I A N C E",Rect2(101,142,500,40),19,A.MINT,HORIZONTAL_ALIGNMENT_LEFT,true)
	for offset in [10,5,0]:
		var tint: Color = {10:A.INK, 5:Color("db6956"), 0:A.GOLD}[offset]
		# Keep the counters of dense characters open at display size.
		var title := A.label(self,"暴走汪星人",Rect2(88,174+offset,586,140),94,tint,HORIZONTAL_ALIGNMENT_LEFT,true)
		title.add_theme_constant_override("outline_size",3)
		title.rotation = -0.045
	A.label(self,"选一只狗狗，带上武器，守住天台。",Rect2(100,314,555,52),23,A.PAPER)
	_start_btn = A.button(self,"开始游戏       →",Rect2(98,424,324,72),A.GOLD,true,26)
	_start_btn.pressed.connect(_on_start_pressed)
	_quit_btn = A.button(self,"退出",Rect2(446,424,120,72),A.LINE,false,20)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_music_btn = A.button(self,"",Rect2(98,527,196,44),A.MINT,false,17)
	_music_btn.pressed.connect(Soundtrack.toggle)
	Soundtrack.enabled_changed.connect(_show_music)
	_show_music(Soundtrack.enabled)
	A.label(self,"W A S D   移动      /      自动攻击      /      ESC   暂停",Rect2(100,593,550,42),16,A.DIM)
	# Three original squad members at different depths on the rooftop.
	for entry in [["apprentice", 632, 348, 190],["ranger",1015, 324, 215],["well_rounded",762,246,320]]:
		var dog := A.icon(self,SpriteGenerator.get_sprite("dog_"+entry[0]),Rect2(entry[1],entry[2],entry[3],entry[3]))
		var tw := dog.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		var t: float = entry[3] * 0.0025
		tw.tween_property(dog,"position:y",entry[2]-6.0,t)
		tw.tween_property(dog,"position:y",float(entry[2]),t)
	UIEffects.fade_in(tag,0.35)
	UIEffects.fade_in(_start_btn,0.2)


func _show_music(enabled: bool) -> void:
	_music_btn.text = "音乐    %s     [M]" % ("开" if enabled else "关")
	A.style(_music_btn, A.MINT if enabled else A.LINE)


func _draw() -> void:
	# Dusk, a banded moon and two layers of windows. No gameplay RNG.
	for y in 90:
		var color := Color("221a41").lerp(Color("8b507e"),smoothstep(0,65,y))
		draw_rect(Rect2(0,8*y,1280,8),color)
	var moon := Vector2(940,278)
	for i in 6:
		draw_circle(moon, 290.0-14*i, Color("ffc28109"),true,-1,false)
	for i in range(-25,26):
		var span := 8 * roundi(sqrt(26*26-i*i))
		var h := 8 if i < 0 else 7 - i / 6
		draw_rect(Rect2(940-span,278+8*i,span*2,h),Color("ffdf8c").lerp(Color("ff8580"),(i+25)/51.0))
	for i in 89:
		var p := Vector2((i*173)%1270, (i*97)%338+12)
		if p.distance_to(moon) < 213: continue
		draw_rect(Rect2(p,Vector2(3,3)),Color("fff2bc"))
		if i%8 == 0:
			draw_rect(Rect2(p-Vector2(4,0),Vector2(11,3)),A.PAPER)
			draw_rect(Rect2(p-Vector2(0,4),Vector2(3,11)),A.PAPER)
	for layer in 2:
		var color := Color("503661") if layer == 0 else Color("302446")
		for i in 23:
			var x := i*60 - layer*27
			var top := 330 + layer*67 - ((i*67 + layer*41) % 96)
			draw_rect(Rect2(x,top,58,430),color)
			draw_rect(Rect2(x+8,top-10,25,10),color)
			if i % 3 == 0: draw_rect(Rect2(x+18,top-40,3,32),color)
			for k in 30:
				if (k*17+i*11)%10 < 6: continue
				draw_rect(Rect2(x+6+(k%4)*12,top+10+int(k/4.0)*16,6,8),Color("ffbf7c") if k%2 == 0 else Color("ac80bb"))
	draw_rect(Rect2(0,513,1280,207), A.INK)
	for i in 14:
		draw_line(Vector2(630+i*48,514),Vector2(410+i*88,720),A.CARD,3)
	for y in [516,548,599,680]:
		draw_rect(Rect2(0,y,1280,4),A.CARD)
	draw_rect(Rect2(0,508,1280,5),Color("f29574"))
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(741,0),Vector2(543,720),Vector2(0,720)]),Color("17122df4"))
	for i in 3:
		draw_rect(Rect2(104+i*38,390,28,5),A.GOLD if i == 0 else A.LINE)
	for i in 16:
		draw_rect(Rect2(621+i*44,651,28,6),Color("685079"))


func _on_start_pressed() -> void:
	start_pressed.emit()
	GameManager.go_to_character_select()

func _on_quit_pressed() -> void:
	quit_pressed.emit()
	get_tree().quit()
