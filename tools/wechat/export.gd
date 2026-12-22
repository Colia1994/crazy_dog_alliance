extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var exporter = load("res://addons/godot_mini_game/exporter.gd").new()
	exporter.log_callback = func(message: String) -> void: print(message)
	var error = exporter.import_template_zip(args[0])
	if error != OK:
		push_error("Template import failed: " + error_string(error))
		quit(1)
		return
	error = await exporter.export_mini_game("wechat", args[2], "landscape", "CrazyDogAlliance", args[1])
	quit(0 if error == OK else 1)
