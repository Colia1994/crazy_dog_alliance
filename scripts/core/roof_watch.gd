extends RefCounted

# 只在三场没有精英的普通波改变一小部分敌人的招式。无尽每场首领后的第二波再来一次。
enum Trick { NONE, RETURN, PEPPERS, BARREL }
const WAVES := [9, 13, 17]
const BANNERS := ["", "鸦群会折返", "侧移躲双圈", "当心滚桶"]
const HINTS := ["", "飞贼鸦会原路折返，躲开后别急着回头。", "辣椒鸽同时瞄准脚下和前方，往侧面躲。", "桶甲浣熊会翻滚，侧移后趁它停下反击。"]


static func pick(run_seed: int, wave: int) -> int:
	var i := WAVES.find(wave)
	if wave > WaveData.CAMPAIGN_WAVES:
		var depth := wave - WaveData.CAMPAIGN_WAVES
		if depth % WaveData.BOSS_INTERVAL != 2:
			return Trick.NONE
		@warning_ignore("integer_division")
		i = WAVES.size() + depth / WaveData.BOSS_INTERVAL
	if i < 0:
		return Trick.NONE
	# 每组三场各见一种，不向刷怪、战利品、商店借随机数。
	var rng := RandomNumberGenerator.new()
	@warning_ignore("integer_division")
	rng.seed = hash(["rooftop_watch", run_seed, i / 3])
	return 1 + (rng.randi_range(0, 2) + i * rng.randi_range(1, 2)) % 3
