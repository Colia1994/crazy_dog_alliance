extends SceneTree

const Style := preload("res://scripts/combat/impact_style.gd")

func _initialize() -> void:
	var db := ItemDatabase.new()
	root.add_child.call_deferred(db)
	await process_frame
	var heavy := []
	for weapon in db.get_all_weapons():
		if Style.is_heavy(weapon.id):
			heavy.append(weapon.id)
	heavy.sort()
	var expected := ["hammer", "riot_shield", "rocket_launcher", "shotgun", "spring_bone"]
	var ok := heavy == expected and not Style.is_heavy("")
	print("Heavy impact sources: ", heavy)
	quit(int(not ok))
