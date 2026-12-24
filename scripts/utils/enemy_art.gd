extends RefCounted

# 固定 256 单位的画布保留圆弧和小尺寸高光。逻辑尺寸沿用原场内贴图。
const IDS: Array[String] = ["basic", "fast", "tank", "ranged", "elite", "elite_ram", "elite_oracle", "boss"]
# 场上放大美术层，不改变图集分区、碰撞或技能范围。蓄力环留出浮动动画的空间。
const BATTLE_SCALE := {
	"basic": 2.0, "fast": 1.9, "tank": 2.0, "ranged": 2.1,
	"elite": 3.0, "elite_ram": 3.0, "elite_oracle": 3.0, "boss": 3.0,
}
const RANGED_ARC := 23.0
const ELITE_ARC := 40.0
const BOSS_ARC := 57.0
const INK := "281d37"
const CREAM := "fff7d9"
const ICE := "83fcff"


static func logical_size(id: String) -> Vector2i:
	match id:
		"tank", "elite": return Vector2i(22, 22)
		"elite_ram": return Vector2i(24, 21)
		"elite_oracle": return Vector2i(24, 22)
		"boss": return Vector2i(36, 36)
	return Vector2i(18, 18)


static func create(id: String) -> ImageTexture:
	var image := render(id)
	if image == null:
		return null
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	result.set_size_override(logical_size(id))
	return result


static func render(id: String) -> Image:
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
	return image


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
	# 追击怪：拖着融化的下巴蹦跳，偏心瞳孔和垂下的舌头朝同一侧。
	var s := _oval(46, 51, 14, 17, "green", 8) + _oval(42, 46, 5, 6, CREAM)
	s += _p("M15 154C17 80 83 97 78 27Q101 37 105 55C135 17 173 15 202 23Q163 38 162 61C222 72 238 123 231 167C227 188 247 196 237 216Q226 239 207 217L190 202C154 241 90 189 69 223C59 243 24 242 29 209Q13 191 15 154Z", "green", 10)
	s += _p("M22 163Q53 198 106 181L210 163Q222 199 233 205Q236 229 210 211L192 192C154 226 81 177 63 219Q31 246 37 203Z", "178653")
	s += _p("M37 129Q41 115 62 102M129 44L150 30", "none", 10, "e7ff98")
	s += _oval(47, 147, 6, 6, "5abb41") + _oval(202, 121, 8, 12, "58b43a")
	s += _oval(122, 106, 61, 53, CREAM, 10) + _oval(133, 110, 41, 42, "ff3866")
	s += _oval(140, 111, 19, 30, INK) + _oval(122, 93, 13, 12, "ffffff")
	s += _p("M47 159Q123 180 210 138Q202 196 135 201Q77 208 47 159Z", INK, 6)
	s += _p("M68 165L84 189L95 168M159 157L179 178L183 149", CREAM)
	s += _p("M106 188Q122 173 147 178C164 180 160 206 175 213C170 252 119 253 116 211Z", "ff5584", 7)
	s += _p("M132 192Q132 207 141 213", "none", 6, "b62a59")
	return s


static func _bat() -> String:
	# 镰刃状主翼压住短翼，翼膜留下两个明显的负形切口。
	var wing := _p("M90 130Q62 45 11 16Q8 87 25 155Q42 126 54 190Q66 157 87 199L106 160Z", "blue", 10)
	wing += _p("M17 30Q50 51 74 115L36 82L57 150L36 125L29 136Q17 97 17 30Z", "ice")
	wing += _p("M19 34L48 77L24 59Z", CREAM)
	var s := _pair(wing)
	s += _p("M95 177L138 170L168 201L144 203L164 242L107 200L125 196Z", ICE, 8)
	s += _p("M70 121Q68 80 90 42L115 94L141 94L166 42Q188 80 186 121L199 151L183 151Q183 194 128 204Q73 194 73 151L57 151Z", "blue", 9)
	s += _pair(_p("M84 112L90 67L105 104Z", "ff70b2"))
	s += _p("M74 120L110 126L128 108L146 126L182 120L171 172L128 190L85 172Z", INK)
	s += _pair(_p("M75 116L123 142Q78 166 75 116Z", "ff3470") + _oval(95, 135, 5, 5, CREAM))
	s += _p("M101 157Q128 162 155 157L144 184L128 167L112 184Z", CREAM)
	s += _p("M116 98L135 95L126 108L144 104L118 130L126 113L112 115Z", ICE)
	return s


static func _beetle() -> String:
	# 重甲怪：低趴的铆接车体，左右履带分出三块独立装甲。
	var tread := _p("M16 101Q32 77 61 92L74 201Q46 224 12 205Z", INK, 8)
	for y in [102, 144, 186]:
		tread += _oval(35, y, 24, 22, "steel", 9)
		tread += _p("M18 %dL43 %d" % [y - 2, y - 9], "none", 7, "e5e6ff")
	var s := _pair(tread)
	s += _p("M42 103L61 65L96 44L160 44L195 65L214 103L201 201L162 232H94L55 201Z", "plum", 10)
	s += _p("M51 111L89 78H167L205 111L185 165L71 165Z", INK)
	s += _p("M65 108H191L173 135H83Z", "ff3953")
	s += _p("M76 112H181L173 120H83Z", "ffcf52")
	s += _p("M55 88L73 54L101 39V83Z M201 88L183 54L155 39V83Z", "e9a3ff")
	s += _p("M93 76L106 35L128 16L150 35L163 76L128 93Z", "steel", 8)
	s += _p("M128 26L106 72L128 64Z", CREAM)
	var jaw := _p("M15 62L66 91L79 146L128 157V225L63 222L36 196L46 147Q11 120 15 62Z", "plum", 9)
	jaw += _p("M23 76L58 100L69 139L50 129Z", "eab8ff")
	jaw += _p("M45 174L55 149L123 172V180Z", "efbcff")
	jaw += _p("M49 188L123 205V222L68 214Z", "742ba8")
	jaw += _oval(68, 192, 11, 11, "steel", 5)
	s += _pair(jaw)
	s += _p("M89 164L128 172L167 164L155 217L128 221L101 217Z", INK, 5)
	s += _p("M105 182L111 203M128 185V209M151 182L145 203", "none", 7, "ff9046")
	return s


static func _caster() -> String:
	# 焰术师：身体拖成一道火尾；前伸的手掌托起一颗比头还亮的火球。
	var s := _p("M92 105C44 137 45 202 14 211Q44 223 70 212L51 241Q134 239 160 164L154 120Z", "lava", 9)
	s += _p("M91 146L49 207L81 192L83 224L134 161Z", "gold")
	s += _p("M143 134Q153 174 188 149L218 174Q197 213 125 189Z", "gold", 8)
	s += _p("M93 120L144 117Q122 192 99 191Q85 184 93 120Z", INK)
	s += _p("M27 153Q3 107 46 66L39 91Q55 75 54 47Q52 23 67 12C68 43 129 34 149 85L151 62Q181 102 153 145Q79 175 27 153Z", "gold", 10)
	s += _p("M34 123Q25 101 60 83L66 52L105 68Q69 81 65 115Z", "fffabb")
	s += _p("M56 130L92 80Q135 83 157 124L141 151L87 160Z", INK, 7)
	s += _p("M73 111L108 126L94 144Z M145 107L119 128L135 140Z", "fff478")
	s += _p("M45 138Q87 176 150 137L129 170L88 181L47 163Z", "ff5556", 8)
	s += _p("M54 148L86 162L130 153", "none", 6, "ffba5d")
	s += _oval(192, 162, 29, 17, "gold", 7)
	s += _p("M205 143Q146 126 182 57L192 86Q214 64 200 27Q255 69 241 117Q231 143 205 143Z", "lava", 8)
	s += _p("M186 125L194 94L202 110L219 70Q247 135 208 137Z", "ffdf49")
	s += _oval(211, 120, 13, 16, CREAM)
	return s


static func _king() -> String:
	# 备用精英保留王冠，身侧伸出一对蟹钳。
	var s := _pair(_p("M104 186L63 232L80 192L24 215L73 165Z", "teal", 8))
	s += _p("M38 147Q41 88 128 86Q215 88 218 147Q204 220 128 220Q52 220 38 147Z", "teal", 9)
	s += _p("M46 110Q38 78 17 97Q27 113 55 136M210 110Q218 78 239 97Q229 113 201 136", "gold", 7)
	var claw := _p("M66 145Q77 196 34 191Q5 173 12 123L18 64L36 121L58 95L57 144Z", "teal", 8)
	claw += _p("M15 135L20 88L33 126L51 111L45 142Z", "9bfffa")
	claw += _p("M16 159L55 169", "none", 8, "ffc539")
	s += _pair(claw)
	s += _p("M68 97L36 19L94 59L128 12L162 59L220 19L188 97Z", "gold", 9)
	s += _p("M76 89Q128 77 180 89", "none", 7, "b76325")
	s += _p("M105 70L128 43L151 70L128 93Z", "ff426a", 6)
	s += _pair(_p("M60 100L117 119Q98 146 76 131Z", "ff3971", 8) + _oval(84, 119, 5, 5, CREAM))
	s += _p("M75 153Q128 128 181 153L157 207L128 216L99 207Z", INK, 6)
	s += _pair(_p("M78 155L100 151L104 179Z M86 184L115 197L118 174Z", CREAM))
	s += _p("M109 214L128 191L147 214L128 243Z", "gold", 6)
	return s


static func _ram() -> String:
	# 雷角铁卫伏低额甲。环角向内卷，留出突出的撞锤和两侧推进器。
	var boot := "M50 139L101 170L92 222Q58 237 20 224L28 182Z"
	var curl := "M108 96C62 -27 -23 72 26 140Q40 158 65 145C96 132 77 77 45 102C45 72 64 67 81 122Z"
	var foot := _p(boot, "steel", 9)
	foot += _p("M21 184L45 143L92 178L84 198L57 174L31 204Z", "lava", 7)
	foot += _p("M37 213L46 195M57 214L65 202", "none", 6)
	# 特征部位的彩边在生成贴图时一起绘制，战斗中不叠加精灵或描边着色器。
	var s := _pair(_p(boot, "none", 19, "ffca54") + _p(curl, "none", 14, "ffe283"))
	s += _pair(foot)
	s += _p("M44 125L95 79H161L212 125L186 190L128 229L70 190Z", "lava", 10)
	s += _pair(_p("M43 134L121 149L101 194L57 158Z", "gold", 6))
	var horn := _p(curl, "gold", 9)
	horn += _p("M15 89Q20 37 51 41L65 56Q40 53 21 99Z", "fffbc0")
	horn += _p("M32 117Q49 154 62 117M84 52L70 74M16 80L38 90", "none", 7, "be602e")
	s += _pair(horn)
	s += _p("M62 99L79 59L128 35L177 59L194 99L173 163L128 193L83 163Z", "steel", 9)
	s += _p("M63 98L128 120L193 98L170 148L128 165L86 148Z", INK, 7)
	s += _pair(_p("M78 108L119 122L106 140L87 131Z", ICE))
	s += _pair(_p("M72 89L89 64L110 76L104 98Z", "f1ffff"))
	s += _p("M93 73L128 13L163 73L134 143H122Z", "gold", 8)
	s += _p("M106 71L131 27L126 64L147 65L125 112L128 72Z", "fffce6")
	s += _p("M88 156L128 136L168 156L153 194L128 221L103 194Z", "steel", 8)
	s += _p("M97 159L128 146L159 159L128 178Z", "f3ffff")
	s += _pair(_oval(113, 174, 6, 10, INK))
	return s


static func _oracle() -> String:
	# 霜火祭司：中空月牙、悬浮长尾与三颗冰印对应三印术。
	var feathers := "M116 180C73 169 87 76 13 49Q21 111 34 117L13 103Q14 177 83 178L58 195Q108 210 116 180Z"
	var gem := "M128 13L147 42L128 70L109 42Z"
	var crown := _p(gem, "ice", 7)
	crown += _pair(_p("M58 35L86 49L84 80L58 68Z", "ice", 7))
	var s := _pair(_p(feathers, "none", 17, ICE)) + _p(gem, "none", 17, ICE)
	s += crown
	s += _p("M110 126Q131 151 170 144Q190 192 239 185Q211 228 163 212L178 236L119 214L72 231Q112 188 110 126Z", "blue", 8)
	s += _p("M115 157Q139 216 201 204Q171 223 126 201L94 214Z", ICE)
	var wing := _p(feathers, "ice", 9)
	wing += _p("M36 78Q75 97 75 152L52 128L58 152Q34 151 26 132L53 138Z", "5387ff")
	wing += _p("M31 84L55 119M29 149L60 165", "none", 7, "edffff")
	s += _pair(wing)
	s += _p("M62 130L77 99L128 65L179 99L194 130L169 164L128 206L87 164Z", "plum", 9)
	s += _p("M69 117Q128 66 187 117L170 159L128 180L86 159Z", INK, 7)
	s += _p("M72 126Q128 77 184 126Q128 193 72 126Z", "d4ffff")
	s += _oval(128, 129, 27, 29, "ice")
	s += _p("M128 101Q153 129 128 157Q103 129 128 101Z", INK)
	s += _oval(118, 120, 8, 8, CREAM)
	s += _p("M107 176L128 158L149 176L128 201Z", "gold", 7)
	s += _pair(_p("M83 91L106 79L91 104L71 117Z", "e5fdff"))
	return s


static func _demon() -> String:
	# 赤角魔王：鬃毛从双角之间喷出，宽颚和熔岩巨爪围着张开的炉口。
	var spike := "M96 104C49 128 22 74 48 33Q55 54 77 55L107 88Z"
	var talon := "M26 137L11 109L54 120L75 145L78 189L58 214L33 190L17 156Z"
	var mane := "M47 100L33 64L75 76Q84 32 115 28L112 50Q140 32 147 10Q178 28 176 72L218 59L204 104L213 169L174 219L128 244L82 219L43 169Z"
	var s := _p(mane, "none", 12, "ff914d")
	s += _pair(_p(spike, "none", 17, "ffb14b") + _p(talon, "none", 14, "ff674c"))
	s += _p(mane, "lava", 9)
	s += _p("M82 90Q83 65 103 51L105 69Q132 57 148 29Q164 50 168 89L128 122Z", "gold")
	s += _p("M106 74L133 62L146 47L148 85L127 99Z", CREAM)
	var horn := _p(spike, "lava", 8)
	horn += _p("M48 52Q60 69 77 64L87 77Q51 82 48 52Z", "ffde60")
	horn += _p("M52 85L68 67M76 97L93 83", "none", 5, "a92a44")
	s += _pair(horn)
	s += _p("M55 99L81 74L128 90L175 74L201 99L231 78L222 119L196 146L202 165L176 197L128 223L80 197L54 165L60 146L34 119L25 78Z", "lava", 8)
	s += _p("M49 87Q79 87 128 96Q177 87 207 87L180 148L181 188L146 210H110L75 188L76 148Z", INK, 8)
	s += _pair(_p("M38 66L82 75L123 109L99 102L57 87Z", "ff4431", 5) + _p("M51 75L81 80L100 94Z", "ffac39"))
	s += _pair(_p("M54 87L118 111Q103 145 66 120Z", "gold", 5)
			+ _p("M59 91L110 111L75 110Z", CREAM) + _oval(91, 111, 6, 15, INK))
	s += _pair(_p("M49 134L81 142L73 164L97 155L83 185Z", "lava", 6))
	s += _p("M105 86L128 66L151 86L128 116Z", "lava", 6)
	s += _p("M117 87L128 75L139 87L128 103Z", "fff376")
	s += _p("M86 140L113 132L128 139L143 132L170 140L176 178L153 208H103L80 178Z", INK, 6)
	s += _p("M89 177Q128 143 167 177L146 200H110Z", "lava")
	s += _p("M104 185Q122 191 133 162Q134 180 149 179L140 197H115Z", "ffcd38")
	s += _pair(_p("M76 128L101 141L84 172Z M104 143L124 145L113 158Z M88 186L103 170L108 204Z", CREAM, 4))
	s += _p("M76 195L104 202L128 216L152 202L180 195L159 227L128 242L97 227Z", "lava", 7)
	s += _p("M107 216L128 226L149 216L128 238Z", "gold")
	var claw := _p(talon, "lava", 8)
	claw += _p("M19 116L42 129L35 137Z", "ffdf62")
	claw += _p("M23 154L43 138L70 151L77 179L52 193L28 178Z", "b72b42", 6)
	claw += _p("M28 161L43 151L51 169L68 156", "none", 7, "ffb13e")
	claw += _p("M28 168L48 181L34 193Z M53 182L74 173L58 216Z", "gold", 5)
	return s + _pair(claw)
