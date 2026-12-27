# godot --headless --fixed-fps 60 --script res://tests/round_cost.gd -- well_rounded 218 miss 20 fist hybrid toys
# 整局真实买入与波间交互。用相邻 process_frame 的墙钟间隔，按操作开始时的页面归类。
# 计入自动操作、日志与引擎调度。不包含真机 GPU 耗时，也不由固定步长换算帧率。
extends "res://tests/rooftop_runs.gd"

const State := GameEnums.GameState
var _gm
var _last_us := 0
var _previous_state := State.MENU
var _previous_wave := 0
var _timings := {}
var _first_chest := {}


func _run() -> void:
	_gm = root.get_node("GameManager")
	# 先于操作脚本的 await process_frame 安装。一次点击和随后一帧的界面更新归到一起。
	process_frame.connect(_measure)
	await super._run()


func _measure() -> void:
	var now := Time.get_ticks_usec()
	if _previous_wave > 0 and _previous_state >= State.WAVE_ACTIVE and _previous_state < State.RESULT:
		if not _timings.has(_previous_wave):
			_timings[_previous_wave] = {}
		var bucket: Dictionary = _timings[_previous_wave]
		if not bucket.has(_previous_state):
			bucket[_previous_state] = PackedInt64Array()
		bucket[_previous_state].append(now - _last_us)
	_previous_wave = _gm.current_wave
	_previous_state = _gm.current_state
	_last_us = now


func _pick_small_chest(game) -> int:
	if _first_chest.is_empty():
		# _measure 先于自动点击执行。最后一个间隔包含首次展示，尚未计入选取奖励。
		var wave: int = _gm.current_wave
		var samples: PackedInt64Array = _timings.get(wave, {}).get(State.WAVE_END, PackedInt64Array())
		if samples.is_empty():
			push_error("No wave-end timing for the first chest in wave %d" % wave)
		else:
			_first_chest = {"wave":wave, "index":samples.size() - 1, "reveal_us":samples[-1]}
	return super._pick_small_chest(game)


func _report_loadout(game) -> void:
	process_frame.disconnect(_measure)
	super._report_loadout(game)
	print("ROUND_CHEST ", JSON.stringify(_first_chest))
	var stats := []
	for wave in _timings:
		for state in _timings[wave]:
			var samples: PackedInt64Array = _timings[wave][state]
			samples.sort()
			var n := samples.size()
			# 微秒为整数。按 1/60 与 1/30 秒的上界分组，单次卡顿不会被分位数掩盖。
			# 计数在本局采样结束后完成。两组有包含关系，不相加。
			stats.append({"wave":wave, "phase":State.keys()[state], "n":n,
				"median_us":samples[n / 2], "p95_us":samples[ceili(n * 0.95) - 1],
				"p99_us":samples[ceili(n * 0.99) - 1], "max_us":samples[-1],
				"over_16666_us":n - samples.bsearch(16667), "over_33333_us":n - samples.bsearch(33334)})
	print("ROUND_COST ", JSON.stringify(stats))
