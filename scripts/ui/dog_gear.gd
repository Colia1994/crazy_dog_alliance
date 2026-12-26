extends RefCounted

# 每件饰物只在首次穿戴时生成一张带 mipmap 的透明贴图，复用商店的配色。
# 画布 96×96。靴底在第 76 行，背带在第 75 行，帽檐低于耳尖但高于眉毛。
const Art = preload("res://scripts/utils/item_art.gd")
enum { HEAD, PACK, BODY, TAG, FRONT, REAR }
const SLOTS := {
	"crown":HEAD, "clover":HEAD, "little_frog":HEAD, "dangerous_bunny":HEAD,
	"scope":HEAD, "hawk_lens":HEAD, "focus":HEAD,
	"fertilizer":PACK, "coffee":PACK, "book":PACK, "piggy_bank":PACK, "missile":PACK,
	"metal_detector":PACK, "pocket_dynamo":PACK, "aurora_lamp":PACK, "drum_mag":PACK,
	"leather_vest":BODY, "exoskeleton":BODY, "tracer_round":BODY, "bandage":BODY,
	"wolf_medal":TAG, "dog_bone":TAG, "coupon":TAG, "flux_core":TAG,
	"frost_prism":TAG, "brass_gear":TAG, "ember_flask":TAG,
	"bloody_hand":FRONT, "hand_wrap":FRONT, "iron_bracer":FRONT, "adrenaline":FRONT,
	"running_shoes":REAR,
	"wish_tag":TAG, "snack_tin":PACK, "pinwheel":HEAD, "reel_leash":PACK, "paw_wax":REAR,
	"lucky_bell":TAG, "rain_cape":BODY, "roof_garden":PACK, "start_whistle":TAG, "spotlight":HEAD,
	"swallow_kite":PACK, "rain_boots":REAR, "warm_snood":TAG, "turbo_fan":PACK,
	"moon_brooch":TAG, "rescue_harness":BODY,
	"tug_ring":TAG, "paw_spikes":FRONT, "pigeon_feather":HEAD, "wind_sock":PACK,
	"dew_drop":TAG, "static_pin":HEAD, "copper_wire":PACK, "roof_solar":BODY,
}
static var _cache := {}
var worn := {}
var textures := {}


func fit(items: Array) -> void:
	worn.clear()
	textures.clear()
	var toy := ""
	for item in items:
		var id: String = item.id if item is ItemData else str(item)
		if Art.TOYS.has(id):
			toy = id
		elif SLOTS.has(id):
			worn[SLOTS[id]] = id
	if not toy.is_empty():
		worn[TAG] = toy
	for slot in worn:
		var id: String = worn[slot]
		if not _cache.has(id):
			_cache[id] = Art.create(id) if id == toy else _make(id)
		textures[slot] = _cache[id]


func draw_on(rig: Node2D, slot: int, at: Vector2, angle: float, side: float, span: Vector2, shade := false) -> void:
	if not textures.has(slot):
		return
	rig.draw_set_transform(at, angle, Vector2(side, 1))
	rig.draw_texture_rect(textures[slot], Rect2(-span * 0.5, span), false,
			Color("aaa0bb") if shade else Color.WHITE)
	rig.draw_set_transform(Vector2.ZERO)


static func _p(d: String, color := "url(#ink)", weight := 6) -> String:
	return Art.path(d, color, weight)


static func _make(id: String) -> Texture2D:
	var ink := "#281d37"
	var trim := "#fff2cc"
	var gold := "#ffd254"
	var ice := "#70fcff"
	var s := ""
	match id:
		"running_shoes":
			s = _p("M9 24L39 16L56 39Q92 38 91 67L83 76H8Z")
			s += _p("M7 58Q52 65 90 55L90 72Q78 83 7 78Z",trim,5)
			s += _p("M16 28L31 39L52 37L29 51Z",gold,3)
		"paw_wax":
			s = _p("M13 18L45 27L53 41L77 44L86 64L79 77H10Z")
			s += _p("M8 59L85 62V78H8ZM16 31H41L32 48Z",trim,4)
		"bloody_hand":
			s = _p("M8 49L5 17L47 10L50 27L60 13L68 29L83 23L81 42Q100 78 65 80H19Q3 79 8 49Z")
			s += _p("M45 72Q21 71 44 40Q69 72 45 72",trim,4)
		"iron_bracer":
			s = _p("M14 14H78L68 74H25Z") + _p("M9 9H83V26H9ZM16 59H77V76H16Z",trim,5)
			s += _p("M46 25L64 41L46 58L30 41Z",ice,4)
		"hand_wrap":
			s = _p("M15 15H60L64 33Q91 36 87 73L18 77Z")
			s += _p("M10 16L62 28V44L10 32ZM12 49L70 36L78 50L15 67Z",trim,4)
		"adrenaline":
			s = _p("M11 9H70L73 71L10 75Z","#543361")
			s += _p("M20 21H76V61H20Z") + _p("M35 14H54V31H71V46H54V64H35V46H21V31H35Z",trim,2)
		"crown":
			s = _p("M6 23L32 43L48 8L65 43L90 23L80 79Q48 86 16 79Z")
			s += _p("M16 63Q48 72 80 63V78Q48 89 16 78Z",gold,4)
			s += _p("M48 39L61 55L48 70L35 55Z","#ff355d",4)
		"scope", "hawk_lens":
			# 两种护目镜都推到额前，保留眼神和雪纳瑞的白眉。
			s = _p("M4 35L48 29L92 35V56L48 50L4 56Z",ink,3)
			if id == "scope":
				s += _p("M8 46Q8 25 27 25Q46 25 46 45Q46 65 27 65Q8 65 8 46ZM50 45Q50 25 69 25Q88 25 88 45Q88 65 69 65Q50 65 50 45Z")
				s += Art.path("M17 44L27 34M59 44L69 34","none",6,trim)
			else:
				s += _p("M5 24L47 31L91 24L80 59L57 63L47 53L37 63L16 59Z")
				s += _p("M20 36L40 41L27 51ZM76 36L56 41L69 51Z",ink,0)
		"focus":
			s = _p("M6 49L48 41L90 49L82 70L48 64L14 70Z")
			s += _p("M19 50L48 14L77 50L48 82Z") + _p("M29 50Q48 26 67 50Q48 74 29 50Z",trim,4)
			s += _p("M48 39L55 50L48 61L41 50Z",ink,0)
		"missile":
			s = _p("M13 71L22 50L51 52L73 63L65 84H16Z","#5a526e")
			s += _p("M8 44L22 26L44 30Q70 12 90 23Q86 52 61 59L48 78L28 68Z")
			s += _p("M24 35L36 30L52 58L35 65Z",trim,4)
			s += _p("M18 51L26 66L5 73Z",gold,3) + _p("M61 29L72 38L64 46L52 37Z",ice,4)
		"leather_vest":
			s = _p("M10 15L61 9L85 22L77 76L58 87L22 79Z")
			s += _p("M22 14L40 10L52 80L33 78ZM14 39L81 35L78 56L18 57Z","#713942",4)
			s += _p("M32 32H58V61H32Z",gold,4)
		"exoskeleton":
			s = _p("M8 19L25 8L76 10L91 29L74 45L70 76L45 88L16 74Z")
			s += _p("M8 19L33 10L46 29L70 11L88 27L70 54L46 67L20 49Z","#5360a6",5)
			s += _p("M46 23L65 45L47 66L27 45Z",ice,5)
		"tracer_round":
			s = _p("M5 50L70 13L89 39L23 83Z","#614059")
			for x in [5,28,51]:
				s += '<g transform="translate(%d %d)">' % [x, 33 - x / 2]
				s += _p("M3 20L6 4L18 14L33 39L18 49Z","url(#ink)",4) + '</g>'
		"bandage":
			s = _p("M8 24L66 9L90 65L28 84Z",trim)
			s += _p("M17 16L76 70M14 49L67 22","none",4)
			s += _p("M38 21H54V37H70V53H54V69H38V53H22V37H38Z","#fc5464",3)
		"dog_bone":
			s = _p("M22 34Q41 12 40 37H58Q60 12 77 34Q105 41 80 53Q85 78 60 67L56 58H38Q22 85 13 61Q-4 47 13 38Z",trim)
		_:
			# 纪念物沿用原物件外轮廓，去掉细线并加宽描边，按佩戴部位补上底座。
			var art: Array = Art.IDS[id]
			s = _p(art[1])
			if id in ["dangerous_bunny","little_frog","piggy_bank","pocket_dynamo","coffee","metal_detector",
					"lucky_bell","copper_wire","roof_solar","rain_boots","reel_leash","tug_ring"]:
				s += _p(art[2],"none",5)
			s += _p(art[3], "#" + art[5] if art.size() > 5 else trim, 4)
	if SLOTS[id] == PACK:
		s = _p("M12 59H75V86H12Z","#713b49") + s + _p("M20 67H78V81H20Z",gold,4)
	elif SLOTS[id] == TAG:
		s = _p("M8 11L47 44L88 11H63L47 23L31 11Z",gold,5) + s
	elif id in ["little_frog","dangerous_bunny","clover"]:
		s += _p("M13 66H83L80 83H16Z",gold,5)
	return Art.render(id, Art.IDS[id][0], s)
