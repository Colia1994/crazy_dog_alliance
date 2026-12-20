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
godot --headless --fixed-fps 60 --script res://tests/encounter_ui.gd
godot --headless --fixed-fps 60 --script res://tests/pressure.gd
godot --headless --fixed-fps 60 --script res://tests/build_items.gd
godot --headless --fixed-fps 60 --script res://tests/build_shop_ui.gd
godot --headless --fixed-fps 60 --script res://tests/upgrade_choices.gd
godot --headless --fixed-fps 60 --script res://tests/builds.gd
```

- `rewards` 用 256 个种子抽样，检查品质、角色禁用、合成、锁定、四选一和连续升级。
- `waves` 检查各波出怪、四边分布、持续接触伤害、清场、施法与首领预警。
- `visuals` 检查战斗信息位置、血条与倒计时，以及受击特效的数量和回收。
- `integration` 从菜单启动，检查角色、射程、受伤、材料、升级、购买和结算。该脚本会放置测试掉落物、跳波并模拟首领超时和击杀。
- `ranged_gear` 和 `close_gear` 通过实际碰撞检查散射、弹跳、双向突刺、击退、减速和电弧目标数量。
- `supply_ui` 检查合成报价、锁定、材料不足、装备详情及卖出确认。
- `armory` 检查 11 个角色的武器池、鼠标与快捷键，开局、商店与实战数值，另测铆钉枪穿透、冲击钻方向。
- `elites` 检查场内起手、预判冲锋、三印、连续施法的次序、暂停和击杀打断。
- `boss_skills` 检查半血换招、锁定路线、冲锋终点、环震内圈、十字交点只受一次伤害和硬直反击。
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
- `duel` 平时绕场，遇到精英或首领就对准目标，阿金保持 225 像素距离，其他角色靠近至 72 像素。根据地面预警侧移、进出环震或斜移避让十字。
- `hold` 前 19 波和 `duel` 一致，第 20 波松开移动键，保留自动攻击。

脚本通过移动输入和界面按钮操作，不改属性、敌人、金钱或波长。策略会优先买入匹配武器和输出类道具。日志的 `WAVE` 记录波末状态，`SKILL` 记录精英或首领的技能提示、出场秒数和剩余生命，`RUN` 内的 `hits_by_wave` 和 `encounters` 记录各波实际受击和遭遇战结果。结算后能正常返回主菜单即正常退出，输赢以 `victory` 为准。复测时固定引擎版本、帧率、种子、角色和策略。不同的操作会改变击杀、拾取、属性与后续可选商品，种子只控制随机过程。

## 流派与商店复测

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

## 精英与首领平衡记录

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
