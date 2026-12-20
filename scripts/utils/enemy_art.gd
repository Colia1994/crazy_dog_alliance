extends RefCounted

# 固定 256 单位的画布保留圆弧和小尺寸高光。逻辑尺寸沿用原场内贴图。
const IDS: Array[String] = ["basic", "fast", "tank", "ranged", "elite", "elite_ram", "elite_oracle", "boss"]
const INK := "281d37"
const CREAM := "fff7d9"
const ICE := "83fcff"


static func _size(id: String) -> Vector2i:
	match id:
		"tank", "elite": return Vector2i(22, 22)
		"elite_ram": return Vector2i(24, 21)
		"elite_oracle": return Vector2i(24, 22)
		"boss": return Vector2i(36, 36)
	return Vector2i(18, 18)


static func create(id: String) -> ImageTexture:
	var art: String
	match id:
		"basic": art = _slime()
		"fast": art = _bat()
		"tank": art = _beetle()
		"ranged": art = _caster()
		"elite": art = _king()
		"elite_ram": art = _ram()
		"elite_oracle": art = _oracle()
		"boss": art = _demon()
		_: return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256"><defs>'
	svg += _gradient("gold", "fff482", "f18025") + _gradient("steel", "cedbf5", "595582")
	svg += _gradient("lava", "ff7950", "c32142") + _gradient("ice", "c5ffff", "2797fc")
	svg += _gradient("blue", "599eff", "343681") + _gradient("teal", "67fff0", "0582ae")
	svg += _gradient("green", "bafa66", "199961") + _gradient("plum", "e384ff", "7432c3")
	svg += '</defs><g stroke-linejoin="round" stroke-linecap="round">' + art + '</g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		push_error("Cannot draw enemy " + id)
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	result.set_size_override(_size(id))
	return result


static func _gradient(key: String, top: String, bottom: String) -> String:
	return '<linearGradient id="%s" x1="0%%" x2="0%%" y1="0%%" y2="100%%"><stop stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient>' % [key, top, bottom]


static func _paint(key: String) -> String:
	if key == "none":
		return key
	return "#" + key if key.length() == 6 else "url(#%s)" % key


static func _p(d: String, key: String, width := 0, stroke := INK) -> String:
	return '<path d="%s" fill="%s" stroke="#%s" stroke-width="%d"/>' % [d, _paint(key), stroke, width]


static func _oval(x: int, y: int, rx: int, ry: int, key: String, width := 0) -> String:
	return '<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="%s" stroke="#281d37" stroke-width="%d"/>' % [x, y, rx, ry, _paint(key), width]


static func _pair(left: String) -> String:
	return left + '<g transform="translate(256 0) scale(-1 1)">' + left + '</g>'


static func _slime() -> String:
	var s := _pair(_p("M58 75Q45 43 59 19Q83 34 97 60Z","green",9))
	s += _p("M19 143C19 90 56 45 128 45C205 45 237 93 237 144Q237 181 204 197Q205 227 188 227Q169 227 169 205L153 209Q154 240 132 240Q112 240 111 210L91 209Q91 228 73 228Q54 227 54 197Q19 183 19 143Z","green",10)
	s += _p("M28 150Q55 191 131 187Q209 185 230 150Q222 202 132 203Q43 201 28 150Z","279351")
	s += _p("M57 90Q71 70 103 66","none",13,"eeffa5") + _oval(123,65,7,6,"eeffa5")
	s += _pair(_p("M52 99L111 121Q107 151 75 143Q56 139 52 99Z","fa365c",9) + _oval(74,119,7,6,CREAM))
	s += _pair(_oval(44,149,10,6,"348854"))
	s += _p("M86 153Q128 162 170 153Q155 184 128 183Q101 183 86 153Z",INK,5)
	s += _pair(_p("M95 156L103 172L114 158Z",CREAM))
	return s


static func _bat() -> String:
	var wing := _p("M86 100Q67 52 11 44Q8 119 63 167L69 146L102 173Z","blue",9)
	wing += _p("M20 54Q50 59 71 95L35 81L63 129Q35 116 20 54Z",ICE)
	var s := _pair(wing + _p("M94 158L104 216L131 185Z","blue",7))
	s += _p("M70 102L71 41L111 82Q128 76 145 82L185 41L186 102C237 229 19 229 70 102Z","blue",9)
	s += _pair(_p("M80 68L85 99L100 89Z","ff86bb"))
	s += _p("M87 106Q128 84 169 106L128 123Z","62dbff")
	s += _p("M101 102L119 98","none",6,"c5ffff")
	s += _pair(_p("M81 113L118 129Q107 159 84 139Z","ff476a",7) + _oval(95,128,4,5,CREAM))
	s += _p("M99 155L111 179L127 158L145 179L157 155Z",CREAM,5)
	return s


static func _beetle() -> String:
	var s := ""
	for y in [98, 146, 194]:
		s += _pair(_oval(34,y,23,20,"plum",8))
	s += _pair(_p("M72 69Q43 46 58 16L104 51Z","plum",8))
	s += _p("M35 183L32 106Q42 58 87 46Q128 30 169 46Q214 58 224 106L221 183Q213 232 128 235Q43 232 35 183Z","plum",9)
	s += _p("M57 77Q128 54 199 77L184 119L128 132L72 119Z",INK,6)
	s += _pair(_p("M72 85L115 95Q112 116 92 109Z","ff526b"))
	s += _pair(_p("M40 116L128 137V227Q54 226 38 188Z","plum",7))
	s += _pair(_p("M43 162L123 180","none",8) + _p("M51 133L109 146","none",6,"f4bbff"))
	s += _pair(_oval(63,191,9,9,"steel",4))
	s += _pair(_oval(60,188,3,3,CREAM))
	s += _p("M108 55L128 39L148 55L128 95Z","steel",6)
	return s


static func _caster() -> String:
	var s := _p("M70 127L16 217Q78 251 188 219L150 127Z","gold",9)
	s += _p("M96 144L69 221L108 207L151 223L129 147Z","ae5032")
	s += _p("M33 213L52 177M168 215L153 177","none",7,"ffda52")
	s += _p("M14 125Q22 72 123 15Q130 51 168 79L193 133Q96 208 14 125Z","gold",9)
	s += _p("M44 119Q88 59 130 84L164 124Q91 166 44 119Z",INK,6)
	s += _p("M65 98L91 106L86 125Q64 120 65 98M141 98L115 106L120 125Q142 120 141 98","ffef66")
	s += _p("M65 69L104 40","none",9,"fff9b6")
	s += _p("M88 162L105 151L122 162L105 184Z","ff64ca",5)
	s += _p("M201 60L216 62L202 228Q195 242 185 227Z","b0624d",7)
	s += _oval(190,160,20,18,"gold",7) + _oval(211,46,29,29,"plum",9) + _oval(202,37,10,8,CREAM)
	return s


static func _king() -> String:
	var s := _pair(_oval(89,218,25,20,"teal",9))
	s += _oval(128,146,93,75,"teal",9)
	s += _pair(_p("M47 111Q9 117 11 167L52 180L63 147Z","teal",8) + _p("M23 146L42 151","none",6,CREAM))
	s += _p("M80 92L57 25L105 51L128 12L151 51L199 25L176 92Z","gold",8)
	s += _p("M76 81Q128 69 180 81","none",7,"b76325") + _p("M111 68L128 48L145 68L128 88Z","ff426a",5)
	s += _p("M122 68L127 62","none",5,CREAM)
	s += _pair(_p("M70 108L116 122Q106 148 76 138Z","ff4374",8) + _oval(88,125,6,5,CREAM))
	s += _p("M89 164Q128 143 167 164L155 190Q128 180 101 190Z",INK)
	s += _pair(_p("M106 167Q78 174 70 145Q63 184 101 187Z",CREAM,5))
	s += _p("M115 189L128 200L141 189L128 219Z","gold",4)
	return s


static func _ram() -> String:
	var s := _pair(_p("M60 172L112 185L106 231L48 237L45 212Z","steel",8))
	s += _p("M57 141Q128 114 199 141L170 209L128 224L86 209Z","lava",8)
	s += _pair(_p("M80 133L63 156L128 204V165Z","gold",5))
	var arm := _p("M29 145L80 157L63 208L21 201L12 178Z","steel",7)
	arm += _p("M10 157Q13 105 60 105L88 141L64 175Z","lava",8) + _p("M24 147L60 158","none",9,"ffd164")
	arm += _p("M27 131L42 119M31 173L55 180","none",5,CREAM)
	s += _pair(arm)
	var horn := _p("M82 105Q4 99 18 13Q38 62 81 54Z","gold",8)
	horn += _p("M32 58L49 73L67 71","none",6,"fff6de")
	s += _pair(horn)
	s += _p("M48 88Q53 33 128 23Q203 33 208 88L191 144L128 177L65 144Z","steel",9)
	s += _p("M55 88L128 102L201 88L182 130L128 153L74 130Z",INK,6)
	s += _pair(_p("M78 99L118 110L106 127L88 121Z",ICE))
	s += _pair(_p("M74 65L108 47L102 78L64 80Z","e0edff"))
	s += _p("M109 40L128 12L147 40L136 104L128 135L120 104Z","gold",6)
	s += _p("M128 26L118 43L128 74Z","fffddd")
	s += _p("M106 144L128 152L150 144L128 177Z","gold",5)
	return s


static func _oracle() -> String:
	var s := _pair(_p("M127 124Q65 138 61 201L83 193L66 228Q110 217 135 184Z","blue",7))
	s += _p("M97 129Q128 152 159 129L151 213L128 246L105 213Z","ice",8)
	s += _p("M54 126Q48 86 128 11Q208 86 202 126L175 159L128 184L81 159Z","ice",8)
	s += _p("M72 122L128 63L184 122Q178 153 128 166Q78 153 72 122Z",INK,6)
	s += _pair(_p("M87 111L119 125L109 140L91 129Z",ICE) + _p("M76 90L105 52","none",7,"e0ffff"))
	s += _p("M111 83L128 56L145 83L128 107Z","gold",5)
	s += _p("M120 81L128 66V93Z",CREAM)
	s += _p("M110 182L128 167L146 182L128 205Z","plum",5)
	var flame := _p("M15 153Q26 126 20 94Q72 143 54 169Q26 205 15 153Z","ice",7)
	flame += _p("M25 156L34 132L45 161L33 174Z",CREAM) + _oval(34,193,7,7,ICE)
	s += _pair(flame)
	return s


static func _demon() -> String:
	var s := _pair(_p("M59 163L111 173L108 234L47 238Q36 211 59 163Z","lava",8))
	s += _p("M44 148Q128 126 212 148L182 211L128 240L74 211Z","942444",9)
	s += _pair(_p("M72 163L128 189V227L84 205Z","lava",6))
	var claw := _p("M21 140L71 156Q79 207 33 213L12 197Z","lava",7)
	claw += _p("M18 184L31 195L14 215Z M40 191L54 203L33 224Z","gold",5)
	claw += _p("M25 130L11 90L53 108L56 141Z","gold",7)
	claw += _p("M12 158Q12 105 63 112L81 145L55 176Z","lava",7)
	claw += _p("M26 145L41 138L53 153","none",6,"ffcf62") + _oval(38,126,7,4,CREAM)
	s += _pair(claw)
	s += _p("M46 94Q57 44 128 44Q199 44 210 94L201 141L177 169L128 183L79 169L55 141Z","lava",9)
	var horn := _p("M100 63Q52 105 29 57Q21 41 36 10Q48 39 76 35Z","gold",8)
	horn += _p("M38 38Q43 55 59 57","none",7,"fff8b0") + _p("M77 43L65 69","none",5,"cf572e")
	s += _pair(horn)
	s += _p("M88 53L111 37L128 20L145 37L168 53L128 95Z","9a2440",6)
	s += _p("M109 56L128 33L147 56L128 75Z","gold",5)
	s += _p("M119 54L128 40V63Z",CREAM)
	s += _pair(_p("M61 84L118 103Q116 142 75 125Q57 111 61 84Z","fff65a",7)
			+ _oval(91,109,5,15,INK) + _oval(81,105,6,5,CREAM))
	s += _p("M73 136Q128 151 183 136Q173 178 128 177Q83 178 73 136Z",INK,5)
	s += _pair(_p("M83 141L107 145L98 165Z M111 169L122 156L126 172Z",CREAM))
	s += _p("M99 203L128 178L157 203L128 237Z","gold",6) + _p("M115 204L128 188L141 204L128 223Z","ff4c33")
	return s
