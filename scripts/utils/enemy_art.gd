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


# 彩色轮廓在创建图集时烘入重点部位，战斗期间没有额外描边开销。
static func _rim(path: String, fill: String, width: int, rim: String) -> String:
	return _p(path, "none", width + 7, rim) + _p(path, fill, width)


# 原图统一朝左。每类各有一种向前探出的形状，横向翻转后也能看出追击方向。
static func _mouse() -> String:
	# 偷粮鼠叼着饼干飞扑，远耳压低，近耳和绕身的尾巴向后扬起。
	var tail := "M167 186C244 211 249 131 216 124Q184 117 195 146"
	var s := _p(tail, "none", 26) + _p(tail, "ff8b82", 11)
	s += _p("M81 138L138 93Q209 91 203 171L225 198L191 193L182 176L134 183L102 207L58 221L68 197Z", "green", 8)
	s += _p("M157 142L221 223L190 221L185 239L141 181", "lava", 7)
	s += _p("M151 159L197 201L192 210Z", "ffab5f")
	s += _rim("M87 100L21 67Q2 11 56 27Q88 33 99 71Z", "green", 7, "b3ea67")
	s += _p("M41 77Q9 34 49 41Q73 42 79 84Z", "ff8f80", 5)
	s += _rim("M120 104Q131 29 186 21C254 12 235 107 157 118Z", "green", 8, "b3ea67")
	s += _p("M142 93Q154 38 196 39Q220 41 204 67Q188 100 142 93Z", "ff8f80", 6)
	s += _p("M164 66Q178 44 194 50", "none", 6, "ffd1ac")
	s += _p("M15 149L48 102Q50 75 96 63L80 44L129 54L157 41L147 81L183 93L163 109L183 115L138 146L96 173L45 180Z", "green", 8)
	s += _p("M52 101Q65 71 112 72L103 58L138 63L135 73Z", "eeff9d")
	s += _p("M23 146L85 121L140 126L107 165L68 177L38 169Z", "fff1bd")
	s += _p("M40 104L58 91L77 119L67 132L38 133Z M69 120L167 80L146 128L104 153Z", INK, 5)
	s += _p("M48 107L62 122L47 121Z M84 121L142 98Q126 147 84 121Z", CREAM)
	s += _oval(106, 120, 7, 11, INK)
	s += _p("M13 144L28 130L51 137L30 156Z M116 146L153 133L139 145L166 147L113 159Z", INK, 5)
	s += _p("M17 143L29 133L44 139L27 146Z", "ffa6ab")
	s += _p("M50 161Q85 155 110 156L97 192L63 179Z", INK, 5)
	# 齿痕轮廓留出缺口，缩小后仍能看出战利品。
	s += _rim("M77 211Q70 169 121 167Q142 167 155 183L144 191L151 207L139 211L143 225Q94 253 77 211Z", "gold", 6, "ffb344")
	s += _p("M53 164L95 160L84 190L62 186Z", CREAM, 5)
	s += _oval(103, 208, 8, 8, "913943") + _oval(126, 188, 6, 6, "913943")
	s += _p("M170 155L151 187L129 188L115 218L134 211L139 222L167 210L190 163", "green", 6)
	s += _p("M136 195L121 217M153 195L139 216M166 195L158 208", "none", 6, CREAM)
	return s


static func _crow() -> String:
	# 飞贼鸦左翼朝下压，右翼后掠，头、喙、钢爪排成俯冲斜线。
	var s := _rim("M93 113C62 75 37 53 18 16Q7 67 18 99L14 94L19 147L14 139Q19 189 88 169Z", "blue", 8, "83ceff")
	s += _p("M17 41L60 99L48 166L21 152L39 153L16 108L43 127L24 91Z", "ice")
	s += _p("M116 99L244 74L228 111L245 98L231 141L242 135L217 173L111 149Z", "blue", 7)
	s += _p("M121 123L236 87L207 124L237 113L208 143L222 151L176 160Z", "ice")
	s += _rim("M124 113Q143 47 195 44L244 13Q241 68 200 77L243 53Q228 118 157 113Z", "blue", 8, "83ceff")
	s += _p("M143 88Q165 53 202 50L237 31L209 70L173 69L169 85L151 93Z M154 99L235 68L214 91L190 101Z", "ice")
	s += _p("M176 61L225 38L200 57Z", CREAM)
	s += _p("M162 147L159 190L137 188L105 217L136 204L125 230L160 213L176 202L187 146Z", "gold", 6)
	s += _p("M103 91L169 91Q188 124 171 175L189 175Q132 198 93 170L62 135Z", "blue", 7)
	s += _p("M112 121L161 111L178 136L221 132L192 156L216 172L148 158L112 169Z", "lava", 6)
	s += _p("M150 132L205 139L166 145Z", "ff9c56")
	s += _p("M43 153L51 99L84 76L66 49L111 61L143 26L137 65L177 53L160 94L182 102L153 129L142 163L118 163L83 189Z", "blue", 8)
	s += _p("M57 108L97 78L84 62L120 71L132 51L126 82Z", ICE)
	s += _p("M46 141L52 94L86 123L161 88L134 138L146 135L106 159L59 159Z", INK, 5)
	s += _p("M58 112L74 131L55 136Z M90 129L135 110Q123 150 90 129Z", "fffaa0")
	s += _oval(108, 126, 5, 8, "ff583f")
	s += _p("M18 214L47 159L82 130L127 158L107 188L67 192L50 214L47 190Z", "gold", 7)
	s += _p("M39 186L60 153L82 142L106 157L81 155Z", CREAM)
	s += _p("M48 188L101 171L113 177", "none", 6)
	return s


static func _raccoon() -> String:
	# 桶甲浣熊肩扛带铆钉的整片桶壁，左侧露出面罩与爪，右侧翘起环纹尾。
	var s := _rim("M171 117Q166 57 226 26L221 49L241 43Q254 105 218 145Z", "steel", 7, "d593ff")
	s += _p("M185 66L207 43L244 61L242 85Z M179 86L238 106L226 129L172 106Z", INK)
	s += _p("M22 136L13 52L72 75L154 26L175 88L201 104L158 166L58 184Z", "steel", 8)
	s += _p("M25 74L53 90L29 103Z M124 70L147 47L150 79Z", INK)
	s += _p("M34 111L59 65L126 57L161 86L181 118L160 119L168 138L101 176L27 155L38 134L13 137Z", "steel", 6)
	s += _p("M33 105L61 102L82 121L121 88L160 98L139 151L83 171L28 148Z", CREAM)
	s += _p("M29 115L43 93L77 113L63 146L24 140L41 132Z M76 114L121 81L158 119L135 116L145 137L94 148Z", INK, 6)
	s += _p("M37 113L67 123Q39 138 37 113Z M88 117L135 104Q123 140 88 117Z", "gold")
	s += _oval(108, 117, 5, 9, INK)
	s += _p("M43 136L75 119L111 136L87 159L45 153Z", CREAM, 5)
	s += _p("M58 137L89 133L73 146Z", INK, 4)
	s += _rim("M32 88L54 37L84 29L86 14L121 17L127 34L170 45L176 76Z", "plum", 7, "d593ff")
	s += _p("M14 75L122 47L169 57L169 76L123 69L16 96Z", "steel", 6)
	s += _p("M38 77L119 57M66 46L86 40", "none", 6, CREAM)
	s += _p("M23 151L120 160L211 114L229 193L143 236L34 226Z", "plum", 8)
	s += _p("M129 163L146 230L219 193L204 131Z", "ae5aff")
	s += _p("M64 179L68 206M99 177L106 211M164 156L174 193M186 145L196 177", "none", 11, "512987")
	s += _p("M60 178L64 202M95 179L101 203M161 153L169 187M183 145L190 176", "none", 5, "ffbaff")
	s += _rim("M28 210L136 218L225 171L231 193L143 240L31 231Z", "steel", 6, "d593ff")
	s += _p("M12 148L116 158L217 109L229 126L126 180L15 170Z", "steel", 7)
	s += _p("M30 159L112 167M125 165L209 126", "none", 6, CREAM)
	s += _p("M108 160L134 151L154 213L130 229Z", "gold", 6)
	s += _p("M155 149L165 115L192 94L229 104L244 139L228 136L229 158L208 151L205 168L186 151Z", "plum", 7)
	s += _p("M164 147L166 121L183 114L187 158L173 149L151 179Z M190 124L206 116L216 143L195 139Z M215 114L227 116L238 133Z", CREAM, 5)
	return s


static func _pigeon() -> String:
	# 辣椒鸽张喙起跳，背上的火辣椒向后翘，围巾和翼尖沿斜线往下甩。
	var s := _p("M105 173L215 189L246 214L211 211L229 238L158 222L129 193Z", "lava", 7)
	s += _p("M172 200L216 226L164 212Z", "ffba58")
	s += _p("M107 194L94 226L52 212L70 238L106 235L134 203Z", "gold", 6)
	s += _rim("M155 161Q135 97 192 81C257 70 260 172 170 223L144 219Z", "lava", 8, "ff9361")
	s += _p("M154 112L164 79L186 71Q179 30 214 26L228 47Q207 45 205 70L236 72L244 101L205 89L193 112L185 95Z", "green", 6)
	s += _p("M217 110Q235 125 205 165M205 63L210 46", "none", 7, "ffe7ad")
	s += _rim("M45 91Q39 58 80 32L72 14L116 22L146 12L135 40L169 39L145 68L126 127Q160 125 187 177Q157 221 105 217Q33 202 57 148L82 116Z", "gold", 7, "ffa648")
	s += _p("M74 167Q71 206 124 210Q42 211 67 151Z M62 64L92 36L82 22L111 31L94 46Z", CREAM)
	s += _p("M44 90L11 137L38 124L66 146L79 112Z", "lava", 6)
	s += _p("M24 120L46 69L64 82L62 107Z", "gold", 6)
	s += _p("M44 69L66 54L153 66L129 102L144 100L93 132L59 110Z", INK, 6)
	s += _p("M61 83L124 71Q82 135 61 83Z", CREAM)
	s += _oval(81, 89, 11, 15, INK)
	s += _p("M80 67L133 45L116 62Z", CREAM)
	s += _p("M63 114L111 122L147 89L159 109L148 140L94 173L50 145Z", "lava", 6)
	s += _p("M67 138L104 145L139 121L101 155Z", "ffb84a")
	s += _p("M120 155Q176 158 191 110L201 143Q185 182 160 185L179 196L148 209L94 190Z", "gold", 7)
	s += _p("M118 171L158 164L139 180L163 180L128 191L109 185Z", CREAM)
	return s


static func _king() -> String:
	# 侧爬的蟹王用一只大钳护住侧翼，另一只钳子正探向地面。
	var s := _p("M79 160L54 159L12 229L60 201L50 243L100 195L165 184L217 233L210 196L244 210L204 154Z", "teal", 7)
	s += _p("M82 175L36 201L57 176Z M158 158L210 183L189 159Z", ICE)
	s += _p("M35 144L60 85L140 61L204 130L165 178L80 203Z", "teal", 8)
	s += _rim("M31 102L19 26L63 57L78 12L109 45L157 18L147 91Z", "gold", 7, "ffc350")
	s += _p("M35 78L131 62L126 77L36 91Z M34 52L52 69L38 70Z", CREAM)
	s += _p("M62 60L80 33L98 57L82 75Z", "lava", 5)
	s += _p("M31 99L72 113L162 81L144 126L125 145L66 158L40 131Z", INK, 5)
	s += _p("M43 111L67 122L58 132L47 130Z M85 120L137 102L110 134L97 135Z", "ff4963")
	s += _p("M96 120L124 110L101 127Z", "ffe09c")
	s += _p("M53 146Q92 157 137 133L116 173L81 182Z", INK, 7)
	s += _p("M58 152L75 156L73 168Z M84 156L98 152L92 169Z M103 152L132 140L109 171Z", CREAM)
	s += _p("M25 128L38 176L54 145Q80 189 47 208Q7 221 11 176Z", "teal", 7)
	s += _p("M19 177L24 152L32 181L52 162L48 183L35 194Z", ICE)
	s += _rim("M141 140L174 83L170 22Q204 36 209 98L244 45L241 127Q227 170 192 180L168 204L133 181Z", "teal", 8, "83fcff")
	s += _p("M151 142L185 95L178 43L191 67L204 123L237 78L228 128L194 151L204 130L170 143Z", ICE)
	s += _p("M141 132L206 171L185 194L129 159Z", "gold", 6)
	s += _p("M154 161L177 151L186 175L165 179Z", "lava", 5)
	return s


static func _ram() -> String:
	# 雷角铁卫压低重心，钢蹄蹬地、右肩推进器和额角指向同一条冲锋线。
	var horn := "M125 135C78 32 202 -13 230 78C258 164 141 191 154 113Q162 78 185 110Q171 68 145 100L145 132Z"
	var s := _p("M105 97L90 32L53 26L23 57L19 98L36 135Z", "gold", 7)
	s += _p("M81 37L49 48L32 79L42 47Z", CREAM)
	s += _p("M96 93L179 65L219 120L244 131L217 159L223 193L184 215L146 196L93 215L65 184Z", "lava", 8)
	s += _p("M177 151L245 97L220 140L242 138L206 179Z", "gold", 6)
	s += _p("M152 170L205 165L239 215L202 225L180 204L174 217L144 207Z", "steel", 7)
	s += _p("M202 179L224 207L197 195L178 181Z", CREAM)
	s += _p("M80 169L140 181L114 239L44 225Z", "steel", 7)
	s += _p("M75 186L119 209L111 226L63 208Z", "lava", 5)
	s += _p("M42 91L99 53L162 88L156 168L120 200L43 179L21 139Z", "steel", 8)
	s += _p("M28 124L61 133L139 92L130 149L84 171L38 161Z", INK, 8)
	s += _p("M30 133L56 143L43 151Z M74 139L127 114L109 145L82 155Z", ICE)
	s += _p("M65 126L63 88L107 69L91 98L127 82Z", CREAM)
	s += _p("M41 142L72 143L60 89L12 49L25 108Z", "gold", 7)
	s += _p("M23 68L51 93L43 95L57 125L34 99L42 97Z", CREAM)
	s += _rim("M18 165L62 147L104 175L74 212L27 198Z", "steel", 7, "ffba68")
	s += _p("M29 168L62 155L87 171L58 181Z", CREAM)
	s += _p("M32 179L43 185L40 195Z M60 187L80 178L69 197Z", INK, 4)
	s += _p(horn, "none", 16, "ffca54") + _p(horn, "gold", 9)
	s += _p("M121 95C122 23 211 17 220 84Q187 28 145 69L132 114Z", "fff9ae")
	s += _p("M141 45L153 68M181 34L175 59M223 82L205 87M221 120L202 111M184 146L184 135", "none", 6, "ad5535")
	s += _p("M101 149L145 123L176 166L142 199L113 170Z", "lava", 6)
	s += _p("M115 152L143 136L135 155L161 146L133 182L137 162Z", "gold")
	return s


static func _oracle() -> String:
	# 霜火祭司在风里扯开斗篷，三枚浮冰与三印术呼应。法杖和独眼朝向同一侧。
	var cloak := "M132 49Q145 118 211 111L191 133L239 127L210 153L242 171Q214 204 157 186L193 210Q167 222 128 208L92 238L105 188L62 204L81 144Z"
	var s := _p(cloak, "none", 15, ICE) + _p(cloak, "blue", 8)
	s += _p("M139 143L197 130L156 152L217 147L188 163L227 171Q184 185 146 174L174 203L119 189L106 211L114 158Z", "ice")
	s += _p("M140 160L174 167L154 168L161 185Z M191 172L208 166L213 170Z", CREAM)
	s += _p("M60 144L54 112L111 52L151 59L165 104L173 149L150 184L105 201L94 171Z", "plum", 7)
	s += _p("M49 114L86 76L159 79L145 137L102 171L64 150Z", INK, 6)
	s += _p("M62 118Q95 86 140 105Q109 171 62 118Z", "ice", 4, ICE)
	s += _p("M86 106Q110 114 96 142Q72 137 86 106Z", INK)
	s += _oval(87, 113, 7, 7, CREAM)
	s += _p("M32 107L71 66L129 46L213 55L182 68L207 84L149 91L139 79L82 94L61 109Z", "plum", 6)
	s += _p("M51 97L102 62L163 59L129 68L171 78L103 78Z", "ice")
	s += _p("M77 153L105 149L134 136L105 174Z", "gold", 6)
	s += _p("M14 76L26 110L54 101L52 73Q90 117 50 135L60 229L40 228L31 137Q3 124 14 76Z", "gold", 6)
	s += _p("M43 158L73 133L89 170L58 188L30 173L64 167Z", "ice", 6)
	for point: Vector2 in [Vector2(34,60), Vector2(104,38), Vector2(179,33)]:
		s += '<g transform="translate(%d %d)">' % [point.x, point.y]
		s += _p("M0 -23L18 0L0 22L-18 0Z", "ice", 6)
		s += _p("M0 -16L0 11L-11 1Z", CREAM) + '</g>'
	return s


static func _demon() -> String:
	# 赤角魔王侧身跨出火圈，张口喷焰；远爪蹬地、近爪扬起，双角前后错开。
	var fire := "M52 147Q34 109 76 63L97 23L117 51L154 12L153 43L211 28L187 75L232 62L212 113L244 152L210 185L176 219L107 201Z"
	var s := _p(fire, "none", 15, "ff9d51") + _p(fire, "lava", 8)
	s += _p("M86 89L145 36L137 64L197 40L159 95L208 81L191 117L219 122L223 161L149 192L107 128Z", "gold")
	s += _p("M161 153L192 137L211 169L196 211L151 231L121 226L137 192Z", "lava", 7)
	s += _p("M139 177L182 207L160 226L115 193Z", INK, 5)
	s += _p("M76 131L38 146L14 186L32 219L75 199L93 162Z", "lava", 6)
	s += _rim("M20 179L11 216L36 187L25 229L54 199L54 219L76 179Z", "gold", 5, "ff993e")
	s += _rim("M64 96Q14 82 24 24L50 53L84 58L99 96Z", "lava", 7, "ff9841")
	s += _p("M32 45L52 62L78 66L63 77Z", "gold")
	s += _p("M45 74L94 59L147 77L188 109L161 161L135 185L93 209L62 166L29 122Z", "lava", 7)
	s += _p("M24 78L67 92L142 63L123 107L171 101L136 137L118 174L59 190L23 151L57 124Z", INK, 7)
	s += _p("M40 94L61 106L58 116L43 111Z M76 104L128 82Q115 131 76 104Z", "gold")
	s += _p("M84 103L119 91L106 104Z M44 99L55 107L47 105Z", CREAM)
	s += _p("M98 101L103 93L104 113Z", INK, 3)
	s += _p("M16 124L64 108L86 121L129 115L78 141L39 148Z", "lava", 6)
	s += _p("M24 124L54 119L39 135Z", INK, 4)
	s += _p("M39 151Q62 182 96 141L126 132L97 178L66 200Z", INK, 7)
	s += _p("M51 149L80 137L68 174Z M84 137L106 126L95 145Z M83 194L110 163L109 186Z", CREAM, 4)
	s += _p("M10 158L41 171L33 146L63 170L80 164L59 189L34 198Z", "gold", 5)
	s += _p("M19 168L45 182L42 164L60 176L47 190Z", CREAM)
	s += _p("M106 88L146 55Q176 48 181 20Q208 66 140 100Z", "lava", 6)
	s += _p("M124 84L162 56L182 38Q175 70 124 84Z", "gold")
	s += _p("M104 170L138 130L190 139L220 115L243 172L195 206L166 197L145 223L113 236L69 242L94 216L61 222Z", "lava", 7)
	s += _p("M189 119L204 152L225 130L219 176L193 178L168 158Z", "gold", 6)
	s += _p("M120 150L141 125L180 139L176 179L146 198L103 187Z", INK, 6)
	s += _p("M130 150L144 136L168 144L160 174L147 182L121 174Z", "lava")
	s += _p("M138 171L148 145L155 163L146 177Z", "gold")
	s += _p("M92 168L119 160L168 187L169 205L133 227L95 226L59 205Z", "lava", 6)
	s += _rim("M69 177L93 188L44 222L54 196Z M101 186L126 196L70 239L83 208Z M139 195L161 210L113 241Z", "gold", 5, "ff993e")
	s += _p("M73 190L79 192L59 208Z M107 199L114 202L87 226Z M137 211L142 215L125 229Z", CREAM)
	return s
