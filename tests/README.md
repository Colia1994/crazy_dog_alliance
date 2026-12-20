# 暴走汪星人试玩与回归

从包含 `project.godot` 的目录运行。使用 Godot 4.6，首次在新检出中运行脚本前，先导入资源并生成脚本类缓存。

```sh
godot --headless --import
godot --headless --fixed-fps 60 --script res://tests/rewards.gd
godot --headless --fixed-fps 60 --script res://tests/waves.gd
godot --headless --fixed-fps 60 --script res://tests/visuals.gd
godot --headless --fixed-fps 60 --script res://tests/integration.gd
godot --headless --fixed-fps 60 --script res://tests/ranged_gear.gd
godot --headless --fixed-fps 60 --script res://tests/close_gear.gd
godot --headless --fixed-fps 60 --script res://tests/supply_ui.gd
godot --headless --fixed-fps 60 --script res://tests/armory.gd
godot --headless --fixed-fps 60 --script res://tests/elites.gd
godot --headless --fixed-fps 60 --script res://tests/boss_skills.gd
godot --headless --fixed-fps 60 --script res://tests/ember_seal.gd
godot --headless --fixed-fps 60 --script res://tests/encounter_ui.gd
godot --headless --fixed-fps 60 --script res://tests/pressure.gd
godot --headless --fixed-fps 60 --script res://tests/build_items.gd
godot --headless --fixed-fps 60 --script res://tests/build_shop_ui.gd
godot --headless --fixed-fps 60 --script res://tests/upgrade_choices.gd
godot --headless --fixed-fps 60 --script res://tests/builds.gd
python3 -B tests/test_compare_boss.py
```

- `rewards` 用 256 个种子抽样，检查品质、角色禁用、合成、锁定、四选一和连续升级。
- `waves` 检查各波出怪、四边分布、持续接触伤害、清场、施法与首领预警。
- `visuals` 检查战斗信息位置、血条与倒计时，以及受击特效的数量和回收。
- `integration` 从菜单启动，检查角色、射程、受伤、材料、升级、购买和结算。该脚本会放置测试掉落物、跳波并模拟首领超时和击杀。
- `ranged_gear` 和 `close_gear` 通过实际碰撞检查散射、弹跳、双向突刺、击退、减速和电弧目标数量。
- `supply_ui` 检查合成报价、锁定、材料不足、装备详情及卖出确认。
- `armory` 检查 11 个角色的武器池、鼠标与快捷键，开局、商店与实战数值，另测铆钉枪穿透、冲击钻方向。
- `elites` 检查场内起手、预判冲锋、三印、后期追印、波次强化、暂停和击杀打断。
- `boss_skills` 检查熔印落点、预警互斥、半血换招、冲锋终点、环震内圈、两段地裂各结算一次及硬直反击。
- `ember_seal` 覆盖世界坐标、八次脉冲时点、热度重置、圈缘、护甲、无敌和取消。
- `test_compare_boss.py` 验证日志缺失、败局计入、策略与位移、配对分歧、未结算、旧版兼容和 CSV 导出。
- `encounter_ui` 检查血条、技能提示、阶段切换、文字边界和战后恢复材料与击杀。
- `pressure` 检查 20 波的刷怪预算、精英替换、实际掉落、普通波存活过关与首领超时失败。
- `build_items` 核对 12 件专属道具与 20 件通用道具，包括价格、图标、叠加上限、常驻和配对效果。
- `build_shop_ui` 检查 B 键、背包翻页、售出提示、焦点和控件边界。
- `upgrade_choices` 使用 512 个种子核对匹配权重、保留品质、换组限次、属性上限、连续升级和按键响应。
- `builds` 通过真实商店按钮验证买入、合成、卖出、恢复、持有上限、混搭加成，以及道具池耗尽后的补位。

## 复测平衡

```sh
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- ranger 12345 idle
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- ranger 12345 move
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- well_rounded 12345 hunt
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- ranger 12345 move 20 shotgun
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- well_rounded 9721 duel
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- well_rounded 9721 hold
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- mage 12345 duel 20 frost_bell
```

从左至右为角色 ID、正整数种子、走位方式。第四个参数指定结束波次，1 到 19 会在该波商店停止，默认 20 打到结算。第五个参数指定武器 ID，省略时直接使用角色的默认武器。手动试玩时在选角页填同一种子，选同一角色和初始武器。留空可随机开局，暂停和结算页可查看本局种子。

- `idle` 原地不动。
- `move` 按椭圆路线持续移动。
- `hunt` 平时绕场，首领战贴近攻击，直线冲锋时侧移。
- `duel` 平时绕场，遇到精英或首领就对准目标，阿金保持 225 像素距离，其他角色靠近至 72 像素。根据地面预警侧移、避开祭司追印和熔印、进出环震，遇到地裂先斜移再返回原来的横线。
- `hold` 前 19 波和 `duel` 一致，第 20 波松开移动键，保留自动攻击。

脚本通过移动输入和界面按钮操作，不改属性、敌人、金钱或波长。策略会优先买入匹配武器和输出类道具。日志的 `WAVE` 记录波末状态，`SKILL` 记录精英或首领的技能提示、出场秒数和剩余生命，`RUN` 内的 `hits_by_wave` 和 `encounters` 记录各波实际受击和遭遇战结果。结算后能正常返回主菜单即正常退出，输赢以 `victory` 为准。复测时固定引擎版本、帧率、种子、角色和策略。不同的操作会改变击杀、拾取、属性与后续可选商品，种子只控制随机过程。

## 首领战走位对照

默认难度，Godot 4.6.3，60 帧。脚本 `build_runs.gd` 的五种开局和购物策略见下节。对每个种子和流派分别运行两次完整对局，前 19 波都用 `duel`。进入第 20 波时先松开方向键，`hold` 保持原地自动攻击，`duel` 继续根据可见预警移动。前 19 波失败的对局也计入通关率分母。全程不动的 `idle` 另列，避免把第 6 波阵亡记成首领击杀。

```sh
(
  set -e
  logs=$(mktemp -d)
  echo "$logs"
  run_boss_pair() {
    for mode in duel hold; do
      file="$logs/arena-$1-$seed-$mode-$2.out"
      godot --headless --fixed-fps 60 --quit-after 105000 --script res://tests/build_runs.gd -- \
        "$1" "$seed" "$mode" 20 "$2" "$3" >"$file" 2>&1
    done
  }
  seeds=""
  for seed in 218 9741 12345 9721 101 777 49333 2456 81771 35003; do
    seeds="${seeds:+$seeds,}$seed"
    run_boss_pair well_rounded twin_fang melee
    run_boss_pair ranger pistol ranged
    run_boss_pair mage frost_bell element
    run_boss_pair engineer tesla_coil engineering
    run_boss_pair well_rounded wrench hybrid
  done
  python3 -B tests/compare_boss.py "$logs" --prefix arena --seeds "$seeds" --csv "$logs/arena.csv"
)
```

`WAVE` 核对各波商店前的击杀、生命、等级、材料、受击次数与武器数，`BUILD` 核对装备、道具和属性，`ENTRY` 核对首领及玩家的初始位置、生命、材料、等级和战斗随机数状态。最大位移是相对首领波入场点的最远直线距离。只读日志时使用 Python 标准库，无需依赖 Godot。旧版没有 `ENTRY` 和实测位移，按现有字段校验。

### 实跑结果

默认难度下的主测试共 50 对，100 局全部抵达首领战。表中站桩用时为落败局的中位秒数，走位用时为胜局的中位秒数。受击为第 20 波实际扣血次数的每局均值。

| 流派 | 站桩通关 | 走位通关 | 站桩用时 | 走位用时 | 站桩受击 | 走位受击 |
| --- | --- | --- | --- | --- | --- | --- |
| 近战 | 0/10 | 10/10 | 4.20 | 13.65 | 4.00 | 0.30 |
| 远程 | 0/10 | 10/10 | 4.05 | 16.55 | 3.70 | 0.20 |
| 元素 | 0/10 | 10/10 | 4.15 | 17.25 | 3.00 | 0.70 |
| 工程 | 0/10 | 10/10 | 3.70 | 15.50 | 4.20 | 0.40 |
| 近战＋工程 | 0/10 | 10/10 | 4.20 | 20.80 | 3.90 | 0.60 |
| 合计 | 0/50 | 50/50 | 4.10 | 16.90 | 3.76 | 0.44 |

- 用旧版 `dcd155d` 单独复跑 218、9741，五条路线的首领站桩和主动走位各通关 10/10。新版中相同两组站桩 0/10、主动走位 10/10。两版的精英数值与技能不同，跨版本不假设具体掉落和装备完全一致。
- 新版另用 218、9741、12345、2456 各跑五条 `idle` 路线，全程原地攻击共通关 0/20。17 局在第 6 波阵亡，1 局在第 10 波阵亡。阿金的 218、12345 两局抵达首领战后阵亡。
- 种子 218 中，大黄以扳手开局，进入首领战时装备两把近战、四把工程武器。站桩 4.2 秒阵亡，主动走位 18.3 秒击杀首领，期间受击一次。两种策略分别用图形模式重放，结算字段与无窗口结果一致。
- 本次只比较默认难度与这五条构筑。走位脚本逐帧读取已显示的预警，不模拟真人反应延迟。不同路线共享种子，小样本通关率不能外推成全体玩家胜率。

### 后期变化

- 第 16、18、19 波精英生命分别增加 15%、25%、30%，基础接触伤害各多 1。16、19 波的霜火祭司在三印后锁定一次新位置，预警 0.95 秒，半径 64。精英数量与掉落不变。
- 赤角魔王生命从 35,776 调至 62,608，保留 90 秒时限、接触 6 点、冲锋 8 点和 1 秒反击窗口。首领进入场内后，冲锋前的追击阶段可在玩家脚下放置固定熔印。已有施法预警或未熄灭的熔印时跳过本轮落点。
- 熔印半径 88，预警 1.1 秒，之后每 0.6 秒结算一次，共 8 次。默认难度下连续留圈的原始伤害依次为 6、12、18、24、30、30、30、30。离圈立即清除累积，重新进入从第一档开始。保留闪避、护甲、无敌和回复机制。只判断位置，不读取玩家按键。
- 半血后保留已锁定的预警，下一招优先地裂。十字和斜裂共用中心，各预警 1.05 秒，每段最多命中一次。第一段斜向避开，第二段在青色箭头处回到原十字线。角色基础移速每秒 200，三种预警都留出了从中心走出危险区的时间。

## 流派与商店复测（历史版本 `dcd155d`）

`build_runs.gd` 继承上述输入与走位，第六个参数指定购买和升级策略。单系只买对应伤害加成的武器，混搭买近战与工程，每系最多四把。先买武器，再选匹配道具和通用的输出、生存道具。每波最多看八批商品，材料不足时提前离开。升级按属性权重乘以品质系数评分，低于 14 分时尝试免费换组。实际结果写入 `BUILD` 和 `RUN`。旧版对照只移入这两个测试脚本，沿用旧版游戏逻辑，不支持换组。

```sh
for seed in 12345 9721 101 777 2026 66537 404 6701; do
  godot --headless --fixed-fps 60 --script res://tests/build_runs.gd -- well_rounded "$seed" duel 20 twin_fang melee
  godot --headless --fixed-fps 60 --script res://tests/build_runs.gd -- ranger "$seed" duel 20 pistol ranged
  godot --headless --fixed-fps 60 --script res://tests/build_runs.gd -- mage "$seed" duel 20 frost_bell element
  godot --headless --fixed-fps 60 --script res://tests/build_runs.gd -- engineer "$seed" duel 20 tesla_coil engineering
  godot --headless --fixed-fps 60 --script res://tests/build_runs.gd -- well_rounded "$seed" duel 20 wrench hybrid
done
```

Godot 4.6.3，默认难度，60 帧。旧版 `8240d01` 和本轮各 40 局，均通关。下表按旧版 → 本轮记录。凑齐四把取首次拥有至少四把武器时的商店波次中位数，混搭按两系合计。首领用时取中位数。受击和满阶武器数为每局均值。

| 角色与路线 | 凑齐四把 | 首领用时（秒） | 全局受击 | 结算 T4 武器 |
| --- | --- | --- | --- | --- |
| 大黄 · 近战 | 3.5 → 3.5 | 10.65 → 9.40 | 4.88 → 9.00 | 6.00 → 4.88 |
| 阿金 · 远程 | 3 → 3 | 11.40 → 9.10 | 3.38 → 4.75 | 5.75 → 4.25 |
| 旺财 · 元素 | 5.5 → 4 | 11.40 → 9.65 | 3.75 → 2.88 | 4.75 → 5.38 |
| 铁锤 · 工程 | 5.5 → 4 | 9.95 → 9.90 | 3.50 → 4.25 | 5.13 → 4.75 |
| 大黄 · 近战与工程 | 3 → 3 | 11.65 → 12.05 | 5.38 → 7.63 | 5.63 → 4.38 |

- 同时拿齐六把 T4 的对局从 29/40 降到 17/40，单局最多购买的瞄准镜从 12 件降到 3 件。前三波仍优先提供低阶武器。多槽角色满槽后每批至多尝试一次新合成，需抽到足够品质。单槽角色保留合成机会。
- 调参时另用大黄统一起步，种子 101、777、2026、66537 各跑五条路线。未加混搭伤害时，混搭的首领用时中位数 12.25 秒，另外四系 8.95 至 10.05 秒。此组有与主样本重复的开局。
- 本轮四个单系都以六把对应武器结算。混搭加成只影响至少两系各两把的装备，因此为该路线另跑了八局替换表中结果。加成前后混搭首领用时中位数 12.50 → 12.05 秒，平均受击 8.88 → 7.63 次。最终四局为近战 2 + 工程 4，四局为近战 3 + 工程 3。用 12345、777 在主工作区重放，结算与对应测试一致。
- 铁锤以 `rivet_gun` 或 `impact_drill` 起步，使用 `duel` 与种子 17、347、1001、8119。各通关 4/4，首领用时中位数分别为 10.3 和 11.25 秒。两组允许在商店补充其他工程武器。
- 用 218、9741 覆盖上表五种开局，将 `duel` 换成 `hold`。前 19 波主动走位，第 20 波停止移动并保持自动攻击。新旧版本都通关 10/10。本轮站桩时首领战受击 0 至 5 次。这组高输出搭配依然可以跳过主动躲招，首领数值本轮未改动。

这些测试固定了购买偏好与走位，能比较装备获取和战斗节奏。角色基础属性和武器射程存在差异，脚本通关率不能代替玩家胜率。

## 精英与首领平衡记录（历史版本 `8240d01`）

默认难度下，雷角铁卫在第 10、14、18 波出现，霜火祭司在第 12、16、19 波出现。两者替换第二组的一只疾风蝠。击杀可得 22 材料与 6 经验，超时撤场不给奖励。第 11 至 19 波各有三段刷怪高峰，出怪总预算沿用原值。第 15 波起每两名焰术师有一名预判走位。

第 20 波限时 90 秒。赤角魔王的生命由 5,366 调至 35,776，接触伤害由 10 调至 6，冲锋由 12 调至 8。环震与十字地裂各有 1.05 秒预警，命中造成 6 点伤害，技能结束有 1 秒反击时间。半血时保留已锁定的技能，下一次起手优先地裂。

### 历史固定种子实跑（流派改动前，`8240d01`）

Godot 4.6.3，60 帧，默认难度。以下 8 种组合各跑 2 个种子和 2 种策略。原策略为阿金 `move`，其他角色 `hunt`。主动躲招统一用 `duel`。表中通关格为全局受击次数 / 首领战时长，落败格为阵亡波次。

| 角色与初始武器 | 武器 ID | 原策略 12345 | 原策略 9721 | 主动躲招 12345 | 主动躲招 9721 |
| --- | --- | --- | --- | --- | --- |
| 阿金 · 手枪 | `pistol` | 第 17 波败 | 10 / 61.2 秒 | 9 / 17.3 秒 | 4 / 15.7 秒 |
| 大黄 · 拳击 | `fist` | 23 / 19.3 秒 | 20 / 9.1 秒 | 14 / 20.2 秒 | 9 / 10.2 秒 |
| 阿金 · 霰弹枪 | `shotgun` | 第 17 波败 | 8 / 61.9 秒 | 第 18 波败 | 8 / 24.7 秒 |
| 阿金 · 弹力球 | `rubber_ball` | 第 18 波败 | 3 / 46.3 秒 | 6 / 23.8 秒 | 3 / 15.9 秒 |
| 大黄 · 犬牙双刃 | `twin_fang` | 26 / 25.7 秒 | 7 / 12.0 秒 | 11 / 21.6 秒 | 10 / 11.7 秒 |
| 大黄 · 护卫盾 | `riot_shield` | 19 / 19.5 秒 | 8 / 10.1 秒 | 14 / 25.0 秒 | 9 / 11.3 秒 |
| 旺财 · 冰霜铃 | `frost_bell` | 17 / 20.8 秒 | 第 19 波败 | 第 17 波败 | 13 / 17.1 秒 |
| 铁锤 · 电磁线圈 | `tesla_coil` | 11 / 21.7 秒 | 第 19 波败 | 12 / 25.3 秒 | 11 / 12.4 秒 |

- 原策略通关 11/16，主动躲招通关 14/16。7 场失利都在第 17 至 19 波。25 场进入首领战的对局都出现了二阶段十字地裂并通关。
- 另跑 4 局默认武器 `idle`。种子 12345 的阿金在第 9 波阵亡，大黄在第 6 波阵亡。种子 9721 两者均在第 6 波阵亡。
- 用 `hold` 追加 4 局对照，阿金与大黄均使用默认武器。前 19 波的逐波记录与 `duel` 一致。只在首领战站桩时，只有种子 9721 的大黄通关，另外三局在首领出场后 5.1、9.0 和 12.4 秒阵亡。
- 改动前的版本 `6a68490` 用相同种子和原策略复测。默认武器的阿金首领战耗时分别为 7.1 和 9.9 秒，大黄为 5.0 和 1.9 秒，四场首领战都没有受击。

脚本会在商店补充装备。两组种子用于检查走位、装备成型和阶段切换，不能推算玩家实际通关率。
