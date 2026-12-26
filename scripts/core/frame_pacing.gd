extends RefCounted

# 每波复用一组计数。只在本机保留本波间隔，不采设备信息，也不保存逐帧数据。
enum Mode { AUTO, FULL, LIGHT }
const CONFIG := "user://combat_display.cfg"
const WINDOW_US := 1000000
const STALL_US := 50000
static var _mode := -1

var frames := 0
var elapsed_us := 0
var stalls := 0
var limited := false
var _last := -1
var _span := 0
var _samples := 0
var _slow := 0
var _strained := 0
var _smooth := 0


static func get_mode() -> int:
	if _mode < 0:
		_mode = Mode.AUTO
		if DisplayServer.get_name() != "headless" and FileAccess.file_exists(CONFIG):
			_mode = _read(CONFIG)
	return _mode


static func _read(path: String) -> int:
	var file := ConfigFile.new()
	if file.load(path) == OK:
		var value: Variant = file.get_value("combat", "numbers", Mode.AUTO)
		if typeof(value) == TYPE_INT and value >= Mode.AUTO and value <= Mode.LIGHT:
			return value
	return Mode.AUTO


static func set_mode(value: int) -> void:
	if value < Mode.AUTO or value > Mode.LIGHT or value == get_mode():
		return
	_mode = value
	if DisplayServer.get_name() != "headless":
		var file := ConfigFile.new()
		file.set_value("combat", "numbers", value)
		file.save(CONFIG)


func reset() -> void:
	frames = 0
	elapsed_us = 0
	stalls = 0
	limited = false
	interrupt()


func interrupt() -> void:
	# 暂停、切后台或回商店所用的时间不属于战斗帧。
	_last = -1
	_span = 0
	_samples = 0
	_slow = 0
	_strained = 0
	_smooth = 0


func sample(now: int) -> void:
	var gap := now - _last
	var start := _last < 0
	_last = now
	if start or gap <= 0:
		return
	frames += 1
	elapsed_us += gap
	if gap > STALL_US:
		stalls += 1
	_span += gap
	_samples += 1
	if gap > 25000:
		_slow += 1
	if _span < WINDOW_US:
		return
	# 连续两秒内各有至少四分之一帧慢于 40 Hz 才减量。单次卡顿和偶发长帧不触发。
	var strained := _slow >= 3 and _slow * 4 >= _samples
	var smooth := _slow * 10 <= _samples and _span <= _samples * 20000
	_strained = _strained + 1 if strained else 0
	_smooth = _smooth + 1 if smooth else 0
	if _strained >= 2:
		limited = true
	elif _smooth >= 3:
		limited = false
	_span = 0
	_samples = 0
	_slow = 0


func compact() -> bool:
	var choice := get_mode()
	return choice == Mode.LIGHT or (choice == Mode.AUTO and limited)


func summary(wave: int) -> String:
	var title := "第 %d 波" % wave
	if elapsed_us < WINDOW_US:
		return title + "数据采集中"
	return "%s平均 %d 帧/秒    超过 50 毫秒 %d 帧" % [title, roundi(1e6 * frames / elapsed_us), stalls]
