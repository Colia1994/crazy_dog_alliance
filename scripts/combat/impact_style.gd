extends RefCounted

# 根据出手动作区分轻重，不让后期攻击力增长把每次连射都变成重击。
static func is_heavy(source: String) -> bool:
	match source:
		"hammer", "riot_shield", "shotgun", "rocket_launcher", "spring_bone":
			return true
	return false


# 拔河绳收紧只强调声响和火星，不追加镜头震动或敌人受击停顿。
static func weighted_feedback(source: String) -> bool:
	return source == "tug_rope" or is_heavy(source)
