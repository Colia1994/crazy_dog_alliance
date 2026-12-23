# godot --headless --fixed-fps 60 --script res://tests/entry_audio.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	var gm := root.get_node("GameManager")
	var sound := root.get_node("Soundtrack")
	sound.prepare_effects()
	sound.prepare_street()
	_check(sound.get_child_count() == 0, "headless runs stay silent")
	sound._start(true)
	var menu: AudioStreamPlayer = sound._active
	var spare: AudioStreamPlayer = sound._players[0] if menu == sound._players[1] else sound._players[1]
	for player in sound._players:
		_check(player.playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "stream both long music tracks")
	sound.set_effects_percent(0)
	sound.tap()
	sound.play_sample()
	_check(not sound._tap.playing and not sound._attacks, "effects mute before warmup")
	sound.set_effects_percent(50)
	sound.toggle()
	sound.play_sample()
	sound.prepare_street()
	_check(not sound._attacks and not spare.stream, "early master mute")
	sound.toggle()
	sound.set_music_percent(0)
	sound.prepare_street()
	_check(not spare.stream, "zero music skips preload")
	sound.play_sample()
	var attacks = sound._attacks
	_check(attacks._cursor == 1 and attacks._volume == 0.5, "early preview uses live volume")
	sound.prepare_effects()
	_check(sound._attacks == attacks and sound._contacts._volume == 0.5, "reuse preview mixer")

	sound.set_music_percent(60)
	var count := sound.get_child_count()
	sound.prepare_street()
	var street := spare.stream
	sound.prepare_street()
	_check(street and street == spare.stream and not spare.playing and sound._active == menu,
			"only warm the idle player")
	for i in 2:
		gm.change_state(GameEnums.GameState.CHARACTER_SELECT)
		sound.prepare_street()
		gm.start_new_game(null, 0, 12, "fist")
		gm.sync_wave(1)
		_check(sound._active == spare and spare.playing and spare.stream == street,
				"first run and restart reuse street")
		gm.change_state(GameEnums.GameState.MENU)
		await create_timer(sound.FADE_SECONDS + 0.1).timeout
	gm.change_state(GameEnums.GameState.BOSS)
	await create_timer(sound.FADE_SECONDS + 0.1).timeout
	gm.change_state(GameEnums.GameState.MENU)
	sound.prepare_street()
	_check(spare.playing and spare.stream.resource_path == sound.OVERDRIVE, "keep outgoing music")
	await create_timer(sound.FADE_SECONDS + 0.1).timeout
	sound.prepare_street()
	_check(not spare.playing and spare.stream == street and sound.get_child_count() == count,
			"reuse the stopped boss player without another voice")
	sound.toggle()
	await create_timer(sound.FADE_SECONDS + 0.1).timeout
	OS.delay_msec(150)
	await process_frame
	print("Entry audio failures: ", failures)
	quit(int(failures > 0))
