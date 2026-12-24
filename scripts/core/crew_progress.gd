extends RefCounted

# 只存通关队员 ID 和无尽守关纪录。对局种子、装备及战斗状态均不跨局。
const SAVE_PATH := "user://crew.cfg"
var wins := {}
var best_wave := 0
var _path: String


func _init(path := "") -> void:
	_path = path
	_read()


func _read() -> void:
	if _path.is_empty() or not FileAccess.file_exists(_path):
		return
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return
	if file.has_section("wins"):
		for id in file.get_section_keys("wins"):
			if file.get_value("wins", id) == true:
				wins[id] = true
	var saved = file.get_value("endless", "best_wave", 0)
	if saved is int:
		best_wave = maxi(best_wave, saved)


func has_access(dog: CharacterData) -> bool:
	return dog != null and (dog.unlocked_by_default or wins.get(dog.unlock_after, false) == true)


func record(id: String) -> Error:
	if id.is_empty() or wins.has(id):
		return OK
	# 可能有两个试玩窗口同时打开，合并另一个窗口已经写入的通关记录。
	_read()
	wins[id] = true
	return _save()


func record_wave(cleared: int) -> Error:
	if cleared <= best_wave:
		return OK
	_read()
	if cleared <= best_wave:
		return OK
	best_wave = cleared
	return _save()


func _save() -> Error:
	if _path.is_empty():
		return OK
	var file := ConfigFile.new()
	for winner in wins:
		file.set_value("wins", winner, true)
	if best_wave > 0:
		file.set_value("endless", "best_wave", best_wave)
	var err := file.save(_path + ".tmp")
	if err != OK:
		return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(_path + ".tmp"),
			ProjectSettings.globalize_path(_path))
