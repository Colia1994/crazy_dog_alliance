extends AudioStreamPlayer

const ImpactStyle = preload("res://scripts/combat/impact_style.gd")
enum Cue { NONE, LIGHT, FINISH, FOLLOWUP, HEAVY, CRITICAL, HURT }
# 按同一帧内最高优先级只播一次。主角受伤可以抢占怪物受击，反过来不能。
const GAP_MS := [0, 82, 82, 93, 100, 100, 155]
const GAINS := [0.0, 0.072, 0.088, 0.093, 0.11, 0.119, 0.14]
const PITCHES := [1.0, 0.966, 1.028, 0.987]

var _clips: Array[AudioStreamWAV]
var _accents: Array[AudioStreamWAV]
var _accent := 0
var _pending := Cue.NONE
var _last := Cue.NONE
var _next_ms := 0
var _variation := 0
var _volume := 0.0


func _ready() -> void:
	playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	var light := _synthesize(Cue.LIGHT, 56)
	for f in ItemData.STRIKERS.size():
		_accents.append(_synthesize(Cue.FOLLOWUP, 78, f))
	_clips = [null, light, light, _accents[0], _synthesize(Cue.HEAVY, 85),
			_synthesize(Cue.CRITICAL, 93), _synthesize(Cue.HURT, 146)]


func set_volume(value: float) -> void:
	_volume = value
	volume_linear = GAINS[_last] * _volume
	if value <= 0.0:
		silence()


func silence() -> void:
	stop()
	_last = Cue.NONE
	_pending = Cue.NONE
	_next_ms = 0


func request(source: String, critical: bool, lethal: bool, player_hit: bool) -> void:
	var cue := Cue.LIGHT
	if player_hit:
		cue = Cue.HURT
	elif critical:
		cue = Cue.CRITICAL
	elif ImpactStyle.is_heavy(source):
		cue = Cue.HEAVY
	elif source in ItemData.STRIKERS:
		cue = Cue.FOLLOWUP
	elif lethal:
		cue = Cue.FINISH
	if cue <= _pending or (cue <= _last and Time.get_ticks_msec() < _next_ms):
		return
	if _pending == Cue.NONE:
		_flush.call_deferred()
	if cue == Cue.FOLLOWUP:
		_accent = ItemData.STRIKERS.find(source)
	_pending = cue


func _flush() -> void:
	if _pending == Cue.NONE:
		return
	_last = _pending
	_pending = Cue.NONE
	_next_ms = Time.get_ticks_msec() + GAP_MS[_last]
	stream = _accents[_accent] if _last == Cue.FOLLOWUP else _clips[_last]
	volume_linear = GAINS[_last] * _volume
	pitch_scale = 1.0 if _last == Cue.HURT else PITCHES[_variation]
	if _last == Cue.FINISH:
		pitch_scale *= 0.90
	_variation = (_variation + 1) % PITCHES.size()
	play()


# 一次合成短促的皮革拍击和低频鼓身。暴击带狗牌脆响，受伤使用独立下行双音。
static func _synthesize(cue: Cue, ms: int, family := -1) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 16000
	var count := ms * 16
	var data := PackedByteArray()
	data.resize(2 * count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1645
	var pitch := 204.0 if cue == Cue.LIGHT else 124.0
	var decay := 81.0 if cue == Cue.LIGHT else 47.0
	for i in count:
		var t := float(i) / clip.mix_rate
		var phase := TAU * pitch * t + 6.5 * (1.0 - exp(-193.0 * t))
		var value := (sin(phase) + 0.39 * sin(2.26 * phase)) * exp(-t * decay)
		value += 0.86 * rng.randf_range(-1.0, 1.0) * exp(-t * 158.0)
		if cue == Cue.FOLLOWUP:
			# 追爪的第二声、折射的高频短尾、焰爆的气声、磁吸的双齿啮合。
			match family:
				0:
					var dt := maxf(0, t - 0.022)
					value += 0.8 * sin(TAU * dt * 420) * exp(-dt * 84)
				1:
					value += 0.60 * sin(TAU * t * (1850 - t * 9200)) * exp(-t * 45)
				2:
					value += (0.8 * sin(TAU * t * 91) + rng.randf_range(-0.65, 0.65)) * exp(-t * 36)
				3:
					value += 0.38 * (sin(TAU * t * 665) + sin(TAU * t * 734)) * exp(-t * 38)
		elif cue == Cue.CRITICAL:
			value += 0.41 * (sin(TAU * 1520 * t) + 0.58 * sin(TAU * 2340 * t)) * exp(-34 * t)
		elif cue == Cue.HURT:
			var yelp := TAU * (605.0 - 1510.0 * t) * t
			value += (sin(yelp) + 0.37 * sin(yelp * 2.02)) * exp(-16 * t)
		var fade := minf(1.0, minf(i / 9.0, (count - 1 - i) / 96.0))
		data.encode_s16(2 * i, roundi(23100.0 * tanh(value) * fade))
	clip.data = data
	return clip
