# godot --headless --fixed-fps 60 --script res://tests/weapon_mix.gd
extends SceneTree

const VOLLEY := ["fist", "hammer", "pistol", "shotgun", "tesla_coil", "frost_bell"]
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _playing(mix) -> int:
	var count := 0
	for voice in mix._voices:
		if voice.playing:
			count += 1
	return count


func _run() -> void:
	var music = root.get_node("Soundtrack")
	var db := ItemDatabase.new()
	root.add_child(db)
	var catalog := db.get_all_weapons()
	seed(639)
	var expected := randi()
	seed(639)
	music._start()
	var mix = music._attacks
	var clips := {}
	_check(mix._clips.size() == catalog.size(), "all weapon samples in pack")
	for weapon in catalog:
		var clip: AudioStreamWAV = mix._clips.get(weapon.id)
		_check(clip != null, "sample missing: " + weapon.id)
		if clip == null:
			continue
		_check(clip.format == AudioStreamWAV.FORMAT_16_BITS and not clip.stereo
				and clip.mix_rate == 24000 and clip.loop_mode == AudioStreamWAV.LOOP_DISABLED,
				"short mono PCM: " + weapon.id)
		var data := clip.data
		var pitch: float = mix.VARIANTS[weapon.id][1] if mix.VARIANTS.has(weapon.id) else 1.0
		var key := [hash(data), pitch]
		_check(not clips.has(key) and clip.get_length() > 0.04 and clip.get_length() < 0.31,
				"unique sample and pitch: " + weapon.id)
		clips[key] = true
		var peak := 0
		for i in range(0, data.size(), 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		_check(peak > 5000 and peak <= 27851 and data.decode_s16(0) == 0
				and data.decode_s16(data.size()-2) == 0, "peak and tails: " + weapon.id)
	if failures:
		quit(1)
		return
	music.set_effects_percent(100)
	for id in VOLLEY:
		music.play_attack(id)
	_check(_playing(mix) == 6, "six distinct transients overlap")
	var sum := 0.0
	for i in VOLLEY.size():
		var voice = mix._voices[i]
		_check(voice.stream == mix._clips[VOLLEY[i]], "correct instrument")
		sum += voice.volume_linear
	_check(sum * 0.85 < 0.63, "headroom at full effects volume")
	music.play_attack("shotgun")
	_check(_playing(mix) == 6, "duplicate shot suppressed")
	music.play_attack("knife")
	music.play_attack("rivet_gun")
	music.play_attack("spring_bone")
	_check(_playing(mix) == 8 and mix.get_child_count() == 8, "voice pool stays bounded")
	music.set_effects_percent(-3)
	music.tap()
	music.jingle()
	music.play_sample()
	_check(_playing(mix) == 0 and not music._tap.playing and not music._tag.playing, "mute effects")
	music.set_effects_percent(65)
	music.play_sample()
	music.play_attack("pistol")
	_check(_playing(mix) == 2, "sample does not suppress first actual shot")
	_check(expected == randi(), "audio never advances combat RNG")
	await create_timer(0.6).timeout
	var track = music._active.get_stream_playback()
	music.set_music_percent(0)
	_check(is_zero_approx(music._active.volume_linear), "zero music")
	root.get_node("GameManager").change_state(GameEnums.GameState.WAVE_ACTIVE)
	await create_timer(0.23).timeout
	music.set_music_percent(25)
	await create_timer(0.4).timeout
	_check(is_equal_approx(music._active.volume_linear, 0.045), "fade respects live slider")
	track = music._active.get_stream_playback()
	music.set_music_percent(108)
	_check(is_equal_approx(music._active.volume_linear, 0.18)
			and track == music._active.get_stream_playback(), "live volume without track restart")
	track = null
	# A separate temporary config keeps the player's own music and unlock settings intact.
	var path := OS.get_temp_dir().path_join("dog-sound-%s.cfg" % OS.get_process_id())
	music._settings_path = path
	music.toggle()
	music.play_attack("knife")
	_check(_playing(mix) == 0 and not music.enabled, "master mute")
	var copy = music.get_script().new()
	copy._settings_path = path
	copy._load_settings()
	_check(not copy.enabled and copy.music_percent == 100 and copy.effects_percent == 65,
			"volume and master switch round trip")
	copy.free()
	DirAccess.remove_absolute(path)
	await create_timer(0.6).timeout
	# The Dummy mixer releases streams on its real-time thread, independent of fixed FPS.
	OS.delay_msec(180)
	await process_frame
	await process_frame
	print("Weapon mix failures: ", failures, " / clips: ", clips.size())
	quit(int(failures > 0))
