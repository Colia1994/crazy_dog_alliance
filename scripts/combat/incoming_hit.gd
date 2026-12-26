extends RefCounted

# 从判定点传入招式。熔印和冲锋可以同时存在，不能事后从 HUD 文本推测。
static func apply(victim: Node2D, amount: float, move: StringName, guardable := false) -> void:
	if victim.has_method("take_enemy_hit"):
		victim.take_enemy_hit(amount, move, guardable)
	elif guardable and victim.has_method("take_boss_hit"):
		victim.take_boss_hit(amount)
	else:
		victim.take_damage(amount)
