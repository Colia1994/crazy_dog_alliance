# godot --headless --fixed-fps 60 --script res://tests/targeted_runs.gd -- well_rounded 218 miss 4 fist hybrid toys one-reroll
# TARGET 记录实际点选的波次和属性系。未触发时 wave=0、family=-1，保留该局作对照。
extends "res://tests/rooftop_runs.gd"

var _wave := 0
var _family := -1
var _valid := true


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 7 or args[6] != "toys" or BUILDS.get(args[5], []).size() != 2:
		push_error("Use a two-family build followed by toys")
		quit(2)
		return
	super._initialize()
	choose_secondary = true


func _shop(game, gm) -> void:
	if shop_visits == 0:
		game.shop_ui.mix_requested.connect(_record_mix.bind(game, gm))
	await super._shop(game, gm)


func _record_mix(family: int, game, gm) -> void:
	# 购入第一把外系武器就会清除偏好，只能在本次点击被商店处理后立即核对。
	_valid = _valid and _wave == 0 and gm.current_wave > 0 \
			and family in families and game.shop_manager.mix_target == family
	_wave = gm.current_wave
	_family = family


func _report_loadout(game) -> void:
	super._report_loadout(game)
	print("TARGET ", JSON.stringify({"wave":_wave, "family":_family}, "", false))
	if not _valid or picked_after != _wave:
		push_error("Invalid secondary selection, picked_after=%d wave=%d family=%d" % [picked_after, _wave, _family])
		# 父驱动在输出 RUN 后也会设置退出码。保持校验失败为最终结果。
		quit.call_deferred(1)
