class_name EconomyManager
extends Node

# EconomyManager - 纯数据追踪器，负责管理玩家持有的材料(金币)总量。
# 不依赖其他子系统；外部系统应连接信号或调用 add/spend 接口同步状态。

signal materials_changed(new_amount: int)
signal materials_earned(amount: int)
signal materials_spent(amount: int)

var _materials: int = 0


func _ready() -> void:
	pass


# 增加材料并发出信号。amount 必须为正数；非正数将被忽略。
func add_materials(amount: int) -> void:
	if amount <= 0:
		return
	_materials += amount
	materials_earned.emit(amount)
	materials_changed.emit(_materials)


# 尝试消费指定数量的材料。余额不足时返回 false 且不扣除。
func spend_materials(amount: int) -> bool:
	if amount <= 0:
		return true
	if _materials < amount:
		return false
	_materials -= amount
	materials_spent.emit(amount)
	materials_changed.emit(_materials)
	return true


# 当前材料余额。
func get_materials() -> int:
	return _materials


# 直接设定材料数(用于读档/调试)。
func set_materials(value: int) -> void:
	value = max(0, value)
	if value == _materials:
		return
	_materials = value
	materials_changed.emit(_materials)


# 波次结束时计算 Harvesting 加成额外材料。
# 设计文档: 额外材料 = harvesting_value(向下取整)。
func apply_harvesting_bonus(harvesting_value: float) -> int:
	var bonus: int = int(floor(max(0.0, harvesting_value)))
	if bonus > 0:
		add_materials(bonus)
	return bonus


# 重置经济(新游戏开始)。
func reset() -> void:
	if _materials != 0:
		_materials = 0
		materials_changed.emit(0)
