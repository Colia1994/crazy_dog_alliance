extends RefCounted

# 正式玩具只从小宝箱领取。首组双份包裹可试到本波结束，不占用本局的玩具位。
# 不改变商店、首领宝箱、传说门槛和原有道具的抽样权重。
# 追风飞盘（fetch_disc）是边牧的武器，命中要照常计入吸血与远程追击。
const DISC := "return_disc"
const BALL := "treat_ball"
const ROPE := "tug_rope"
const IDS := [DISC, BALL, ROPE]
const DISC_STEP := 420.0
const BALL_PERIOD := 5.0
const HEAL := 2
const ROPE_SPAN := 180.0
const ROPE_PERIOD := 2.6
const METER_STEPS := 24
const TRIAL_HINT := {DISC:"本波·跑动扔盘", BALL:"本波·捡球回血", ROPE:"本波·拉绳牵敌"}


static func carrying(items: Array) -> bool:
	for item in items:
		if item.id in IDS:
			return true
	return false


static func damage(id: String, wave: int) -> int:
	var base := mini(40, wave) + 4
	match id:
		ROPE: return base * 2
		BALL: return base
		_: return ceili(base * 0.75)


static func make(id: String) -> ItemData:
	var item := ItemData.new()
	item.id = id
	item.category = "输出"
	item.max_stack = 1
	item.base_price = 0
	item.tier = ItemData.ItemTier.TIER_2
	match id:
		DISC:
			item.display_name = "回旋飞盘"
			item.description = "跑动蓄力，飞盘自动往返。\n侧移能改变回程路线。"
		BALL:
			item.display_name = "漏食球"
			item.category = "生存"
			item.description = "命中掉球，跑近就滚向你。\n捡到回 %d 点血，震退周围敌人。" % HEAL
		ROPE:
			item.display_name = "回弹拉绳"
			item.description = "拖着绳结跑，绷紧后碰敌回弹。\n把追兵拉向绳结。"
		_:
			return null
	return item


# 同一种子前三次各见一种。拒领才会轮换，重绘同一箱不重抽。
static func pick_id(run_seed: int, seen: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["toy_box", run_seed])
	var start := rng.randi_range(0, 2)
	var step := rng.randi_range(1, 2)
	return IDS[(start + step * seen) % IDS.size()]


static func tip(id: String, wave: int) -> String:
	var power := damage(id, wave)
	match id:
		DISC: return "下波每程 %d 伤害 · 最多 3 只" % power
		BALL: return "下波震退 %d 伤害 · 每 %d 秒" % [power, BALL_PERIOD]
		ROPE: return "下波拉回 %d 伤害 · 最多 5 只" % power
	return ""


static func details(id: String) -> Array[String]:
	match id:
		DISC: return [
			"每跑 %d 像素，向附近敌人掷出飞盘。顶墙不蓄力。" % DISC_STEP,
			"去、回各命中至多 3 只。飞盘回来时向侧面跑，能扫到另一排敌人。",
			"每次伤害为（波次＋4）× 75%，向上取整。"]
		BALL: return [
			"武器命中时在落点留下球。每 %d 秒最多一次，球停留 4 秒。" % BALL_PERIOD,
			"朝球跑，它会滚向你。捡起回 %d 血，满血也能震退附近至多 4 只敌人。" % HEAL,
			"每只敌人受到波次＋4 点伤害。"]
		ROPE: return [
			"跑离绳结 %d 像素后拖着它跑。碰到敌人时，绳子才会弹回。" % ROPE_SPAN,
			"沿线和绳结附近最多拉 5 只。弹回后 %.1f 秒在脚下重新打结。" % ROPE_PERIOD,
			"每只敌人受到（波次＋4）× 2 点伤害。"]
	return []
