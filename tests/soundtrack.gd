extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/soundtrack.gd
const State := GameEnums.GameState
var failures := 0
var music


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _press_m() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_M
	event.pressed = true
	root.push_input(event)
	event.echo = true
	root.push_input(event)
	event.echo = false
	event.pressed = false
	root.push_input(event)


func _check_track(file: String) -> void:
	var player = music._active
	_check(player != null and player.playing and player.stream.loop
			and player.stream.resource_path.get_file() == file, "expected looping track " + file)


func _settle() -> void:
	await create_timer(music.FADE_SECONDS + 0.1).timeout
	for player in music._players:
		var active: bool = player == music._active
		_check(player.playing == active, "only the selected track is playing")
		_check(is_equal_approx(player.volume_linear, music.VOLUME if active else 0.0), "fade completed")


func _run() -> void:
	var gm = root.get_node("GameManager")
	music = root.get_node("Soundtrack")
	gm.go_to_main_menu()
	await scene_changed
	_check(current_scene._start_btn.has_focus(), "start retains default focus")
	_press_m()
	_check(not music.enabled and "关" in current_scene._music_btn.text and "M" in current_scene._music_btn.text,
			"shortcut toggles once and updates label")
	_check(current_scene._start_btn.has_focus(), "shortcut preserves keyboard focus")
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = current_scene._music_btn.get_global_rect().get_center()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click, true)
	_check(music.enabled and "开" in current_scene._music_btn.text, "menu switch enables music")
	_check(music._players.is_empty(), "headless runs skip automatic playback")
	var arrangements := {music.ROOFTOP: Vector2i(100, 24), music.STREET: Vector2i(128, 32),
			music.OVERDRIVE: Vector2i(150, 32)}
	for path in arrangements:
		_check(ResourceLoader.exists(path), "missing track " + path)
		var track := load(path) as AudioStreamOggVorbis
		var chart: Vector2i = arrangements[path]
		_check(track and track.loop and track.loop_offset == 0 and track.bar_beats == 4
				and track.bpm == chart.x, "loop and tempo metadata " + path)
		# Ogg 封装的尾帧可能多出几个采样点。整轨必须能从最后一小节直接接回首拍。
		_check(track and absf(track.get_length() - chart.y * 240.0 / chart.x) < 0.001,
				"whole-bar loop " + path)
	if failures:
		quit(1)
		return

	# Opt in to the silent Dummy driver only in this test.
	seed(137)
	var expected := randi()
	seed(137)
	music._start()
	_check_track("rooftop.ogg")
	current_scene._music_btn.pressed.emit()
	music.tap()
	music.jingle()
	_check(not music._tap.playing and not music._tag.playing, "mute also suppresses UI clicks")
	_press_m()
	current_scene._music_btn.grab_focus()
	_check(not music._tap.playing, "focus alone is silent")
	current_scene._start_btn.grab_focus()
	music.tap()
	music.jingle()
	_check(music._tap.playing and music._tag.playing and music._tag.stream != music._tap.stream,
			"independent short wood tap and collar chime")
	_check(music._tap.stream.get_length() < 0.1 and music._tag.stream.get_length() < 0.25, "short tails")
	_check_track("rooftop.ogg")
	var playback = music._active.get_stream_playback()
	gm.change_state(State.CHARACTER_SELECT)
	_check(music._active.get_stream_playback() == playback, "character select keeps menu playback")
	playback = null
	gm.change_state(State.WAVE_ACTIVE)
	gm.sync_wave(1)
	_check_track("street.ogg")
	# Resume between waves on a musical downbeat, even after the shop has fully faded in.
	music._active.seek(6.0)
	await process_frame
	gm.change_state(State.SHOP)
	await _settle()
	var resume: float = music._resume_at.get(music.STREET, 0.0)
	_check(resume > 0 and is_zero_approx(fmod(resume, 1.875)), "128 BPM street resumes by bar")
	gm.change_state(State.WAVE_ACTIVE)
	_check_track("street.ogg")
	_check(absf(music._active.get_playback_position() - resume) < 0.25, "returns to previous music position")
	gm.sync_wave(20)
	_check_track("overdrive.ogg")
	gm.sync_wave(21)
	_check_track("street.ogg")
	gm.sync_wave(25)
	_check_track("overdrive.ogg")
	_check(randi() == expected, "music leaves gameplay RNG untouched")
	await _settle()
	paused = true
	gm.change_state(State.LEVEL_UP)
	_check_track("rooftop.ogg")
	await create_timer(music.FADE_SECONDS / 2).timeout
	for player in music._players:
		_check(player.playing and player.volume_linear > 0.0 and player.volume_linear < music.VOLUME,
				"both tracks crossfade during a paused upgrade")
	gm.change_state(State.SHOP)
	gm.change_state(State.WAVE_ACTIVE)
	gm.change_state(State.RESULT)
	await _settle()
	_check_track("rooftop.ogg")
	_press_m()
	await _settle()
	_check(not music.enabled and music._active == null, "M works while paused")
	gm.go_to_main_menu()
	await scene_changed
	_check("关" in current_scene._music_btn.text, "new scene remembers the setting")
	_press_m()
	await _settle()
	_check_track("rooftop.ogg")
	# The audio mixer runs in real time even when --fixed-fps advances the tree faster.
	music.toggle()
	await _settle()
	OS.delay_msec(150)
	await process_frame
	await process_frame
	print("Soundtrack checks failed: ", failures)
	quit(1 if failures else 0)
