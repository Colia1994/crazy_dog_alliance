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
		"basic": art = _mouse()
		"fast": art = _crow()
		"tank": art = _raccoon()
		"ranged": art = _pigeon()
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


# 天台上抢零食的四种小动物。外轮廓和主要配色在 16 像素下也要能区分。
static func _mouse() -> String:
	var ear := _oval(59, 72, 45, 48, "green", 9)
	ear += _oval(60, 74, 29, 31, "ff8f80", 7)
	ear += _p("M44 78Q42 59 62 58", "none", 7, "ffcdab")
	var s := _pair(ear)
	# 细尾绕过饼干，捧食的两只小手在嘴边。
	s += _p("M162 212C221 249 259 186 219 166", "none", 22)
	s += _p("M162 212C221 249 259 186 219 166", "none", 10, "ffa394")
	s += _oval(126, 190, 60, 43, "green", 9)
	s += _pair(_oval(88, 225, 20, 12, "ffaba0", 7))
	s += _p("M92 70L92 44L121 59Q136 37 164 40L153 59Q197 69 207 116C235 157 207 194 130 193C56 194 20 166 49 117Q55 84 92 70Z", "green", 9)
	s += _p("M69 98Q78 80 101 78M114 75L118 74", "none", 9, "edffa9")
	s += _p("M51 147Q60 114 105 136Q124 143 148 136Q194 114 205 147Q204 185 128 188Q53 186 51 147Z", "fff3be")
	var eye := _p("M69 95L117 111Q102 151 80 132Q71 123 69 95Z", INK, 5)
	eye += _oval(88, 113, 6, 6, "ffffff")
	s += _pair(eye + _p("M68 146L29 137M65 157L31 168", "none", 7))
	s += _oval(128, 153, 32, 21, INK)
	s += _p("M110 133Q128 122 146 133Q146 146 128 150Q110 146 110 133Z", "ff7282", 6)
	s += _p("M101 184C109 162 155 167 164 188Q151 191 161 203Q147 204 156 219C125 249 77 217 101 184Z", "gold", 7)
	s += _p("M107 153L149 153L145 177Q128 181 111 177Z", CREAM, 5)
	s += _p("M128 154V175", "none", 5)
	s += _oval(116, 206, 7, 7, "ac4e31") + _oval(137, 193, 6, 6, "ac4e31") + _oval(138, 216, 5, 5, "ac4e31")
	s += _pair(_oval(87, 196, 15, 17, "ffac92", 7))
	s += _p("M187 176L194 165L207 176L197 186Z", "ffd65c", 4) + _oval(212, 194, 6, 6, "ffdf78")
	return s


static func _crow() -> String:
	# 展开的刀锋状飞羽、前探的黄喙和分离的尾羽构成俯冲姿态。
	var wing := _p("M98 108Q83 66 56 65Q32 63 11 35Q9 74 38 95L10 86Q13 119 40 137L18 133Q26 181 97 180Z", "blue", 10)
	wing += _p("M18 54Q32 69 55 72Q71 74 78 112Q34 97 18 54ZM19 96L52 109L72 137Q29 125 19 96ZM29 142L57 146L70 166Q35 160 29 142Z", "ice")
	wing += _p("M18 54Q33 70 53 72L55 83Q26 78 18 54Z", CREAM)
	var s := _pair(wing)
	s += _p("M97 160Q100 195 72 215L111 210L128 239L145 210L184 215Q156 196 159 160Z", "blue", 9)
	s += _p("M111 192L128 198L145 192L128 224Z", ICE)
	s += _p("M67 127Q55 91 114 65L97 43Q124 39 149 59L160 34Q176 43 173 78Q194 93 189 127L207 145L188 149L194 168L156 178L128 197L100 178L62 168L68 149L49 145Z", "blue", 9)
	s += _p("M74 122Q75 80 123 77Q104 85 87 122Z M145 72L162 52L157 76Z", ICE)
	s += _p("M65 95L128 120L191 95L181 147L191 156L151 175H105L65 156L75 147Z", INK)
	s += _pair(_p("M75 108L121 126Q77 158 75 108Z", CREAM) + _oval(103, 128, 7, 9, "e62e50"))
	s += _p("M94 148L128 125L162 148L153 169L128 198L103 169Z", "gold", 7)
	s += _p("M104 149L128 136L145 146L127 144L121 159Z", "fff9bd")
	s += _p("M104 164Q128 176 152 164", "none", 6)
	return s


static func _raccoon() -> String:
	# 竖筋、把手和桶盖保留垃圾桶的形状，黑眼罩一直延伸到两颊。
	var handle := _p("M55 146H12L16 206H57Z", "steel", 9)
	handle += _p("M24 159H53V191H27Z", INK)
	var s := _pair(handle)
	s += _p("M27 132H229L215 220Q202 235 128 235Q54 235 41 220Z", "plum", 10)
	s += _pair(_p("M61 163L68 209M98 164L102 216", "none", 11, "61268c"))
	s += _pair(_p("M55 166L62 205M94 165L97 213", "none", 6, "efb2ff"))
	s += _p("M32 213Q128 228 224 213L221 234Q128 251 35 234Z", "steel", 7)
	var ear := _p("M51 89Q30 74 37 28Q63 25 91 59Z", "steel", 9)
	ear += _p("M52 67L49 44L73 59Z", INK)
	s += _pair(ear)
	s += _p("M45 92L78 56H178L211 92L231 115L209 116L219 133Q128 180 37 133L47 116L25 115Z", "steel", 9)
	s += _p("M39 110L66 115L56 89Q98 90 128 125Q159 90 200 89L190 115L217 110Q208 147 128 149Q48 147 39 110Z", CREAM)
	s += _pair(_p("M59 82L77 74L114 88L127 117L96 102Z", CREAM))
	s += _pair(_p("M51 97L72 78Q119 87 126 124L100 143Q66 141 46 118L63 117Z", INK, 5))
	s += _pair(_p("M65 96L115 110Q80 143 65 96Z", "ffdf6b") + _oval(92, 111, 6, 8, INK))
	s += _oval(128, 132, 31, 19, CREAM)
	s += _p("M111 126Q128 118 145 126Q142 137 128 139Q114 137 111 126Z", INK, 4)
	s += _p("M19 139Q128 159 237 139V158Q128 179 19 158Z", "plum", 8)
	s += _p("M50 149Q128 164 206 149", "none", 9, "ffceff")
	s += _pair(_oval(68, 148, 17, 12, "steel", 6) + _p("M64 150L66 157M74 150L76 157", "none", 4))
	s += _p("M111 185L128 174L145 185L139 204H117Z", "gold", 5)
	var lid := _p("M101 48V20Q128 9 155 20V48Z", "steel", 8)
	lid += _p("M57 66L77 42Q128 29 179 42L199 66Z", "plum", 8)
	lid += _p("M43 62Q128 51 213 62V81Q128 69 43 81Z", "steel", 7)
	lid += _p("M67 67L117 64M132 64H153", "none", 6, CREAM)
	return '<g transform="translate(0 35) scale(1 .86)">' + s + '<g transform="rotate(-7 128 64)">' + lid + '</g></g>'


static func _pigeon() -> String:
	# 鸽子侧身抱着一枚弯辣椒，头顶的橙色冠羽和绿梗分别露出。
	var s := _p("M69 163L17 214L47 213L38 236L123 210Z", "lava", 8)
	s += _p("M54 198L101 169L67 202L52 203Z", "ffb146")
	s += _p("M108 204L98 231H69M154 204L151 234H128", "none", 19)
	s += _p("M108 204L98 231H69M154 204L151 234H128", "none", 9, "ff8833")
	s += _p("M46 86Q45 53 81 41L73 17Q97 15 118 37L136 17Q148 27 142 50Q170 74 154 114C238 171 179 235 109 219Q41 207 59 154L74 124Z", "gold", 9)
	s += _p("M60 76Q65 53 98 52M94 30L105 40", "none", 8, CREAM)
	s += _p("M68 106Q100 131 154 101L158 139L131 151L127 166L104 151L81 156L60 132Z", "lava", 8)
	s += _p("M76 126Q109 146 152 116L143 135L124 142L109 138L103 144Z", "ffb076")
	s += _p("M74 137Q58 208 144 210Q91 210 72 186Q56 166 74 137", CREAM)
	s += _p("M77 103L15 94L38 116L73 120", "lava", 8)
	s += _p("M68 75Q42 71 14 95L70 102Z", "gold", 7)
	s += _oval(102, 86, 38, 38, INK)
	s += _p("M70 70L130 88Q121 117 96 112Q68 109 70 70Z", CREAM)
	s += _oval(91, 91, 12, 15, INK) + _oval(96, 87, 5, 5, CREAM)
	s += _p("M171 98C141 116 204 166 132 204C203 210 246 155 235 120Q216 88 171 98Z", "lava", 9)
	s += _p("M160 106L178 89Q160 54 198 44L211 58Q185 65 198 88L224 91L235 110L205 105L192 120L185 104Z", "green", 7)
	s += _p("M196 123Q214 116 219 129M219 144L216 153", "none", 9, "ffe693")
	s += _p("M106 145Q138 177 175 146Q176 181 145 196L152 181Q121 211 92 177", "gold", 8)
	s += _p("M101 161L107 179M120 171L123 189", "none", 9, "a03e38")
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
