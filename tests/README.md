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
```

- `rewards` 用 256 个种子抽样，检查品质、角色禁用、合成、锁定、四选一和连续升级。
- `waves` 检查各波出怪、四边分布、持续接触伤害、清场、施法与首领预警。
- `visuals` 检查战斗信息位置、血条与倒计时，以及受击特效的数量和回收。
- `integration` 从菜单启动，检查角色、射程、受伤、材料、升级、购买和结算。该脚本会放置测试掉落物、跳波并模拟首领超时和击杀。
- `ranged_gear` 和 `close_gear` 通过实际碰撞检查散射、弹跳、双向突刺、击退、减速和电弧目标数量。
- `supply_ui` 检查合成报价、锁定、材料不足、装备详情及卖出确认。
- `armory` 检查 11 个角色的武器池、鼠标与快捷键，以及六把新武器从选择到进场和商店的数值一致性。
- `elites` 检查场内起手、预判冲锋、三印、连续施法的次序、暂停和击杀打断。
- `boss_skills` 检查半血换招、锁定路线、冲锋终点、环震内圈、十字交点只受一次伤害和硬直反击。
- `encounter_ui` 检查血条、技能提示、阶段切换、文字边界和战后恢复材料与击杀。
- `pressure` 检查 20 波的刷怪预算、精英替换、实际掉落、普通波存活过关与首领超时失败。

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

## 精英与首领平衡记录

默认难度下，雷角铁卫在第 10、14、18 波出现，霜火祭司在第 12、16、19 波出现。两者替换第二组的一只疾风蝠。击杀可得 22 材料与 6 经验，超时撤场不给奖励。第 11 至 19 波各有三段刷怪高峰，出怪总预算沿用原值。第 15 波起每两名焰术师有一名预判走位。

第 20 波限时 90 秒。赤角魔王的生命由 5,366 调至 35,776，接触伤害由 10 调至 6，冲锋由 12 调至 8。环震与十字地裂各有 1.05 秒预警，命中造成 6 点伤害，技能结束有 1 秒反击时间。半血时保留已锁定的技能，下一次起手优先地裂。

### 固定种子实跑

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
