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
```

- `rewards` 用 256 个种子抽样，检查品质、角色禁用、合成、锁定、四选一和连续升级。
- `waves` 检查各波出怪、四边分布、持续接触伤害、清场、施法与首领预警。
- `visuals` 检查战斗信息位置、血条与倒计时，以及受击特效的数量和回收。
- `integration` 从菜单启动，检查角色、射程、受伤、材料、升级、购买和结算。该脚本会放置测试掉落物、跳波并模拟首领超时和击杀。
- `ranged_gear` 和 `close_gear` 通过实际碰撞检查散射、弹跳、双向突刺、击退、减速和电弧目标数量。
- `supply_ui` 检查合成报价、锁定、材料不足、装备详情及卖出确认。
- `armory` 检查 11 个角色的武器池、鼠标与快捷键，以及六把新武器从选择到进场和商店的数值一致性。

## 复测平衡

```sh
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- ranger 12345 idle
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- ranger 12345 move
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- well_rounded 12345 hunt
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- ranger 12345 move 20 shotgun
```

从左至右为角色 ID、正整数种子、走位方式。第四个参数指定结束波次，1 到 19 会在该波商店停止，默认 20 打到结算。第五个参数指定武器 ID，省略时直接使用角色的默认武器。手动试玩时在选角页填同一种子，选同一角色和初始武器。留空可随机开局，暂停和结算页可查看本局种子。

- `idle` 原地不动。
- `move` 按椭圆路线持续移动。
- `hunt` 平时绕场，首领战贴近攻击，蓄力和冲锋时侧移。

脚本通过移动输入和界面按钮操作，不改属性、敌人、金钱或波长。策略会优先买入匹配武器和输出类道具。日志的 `WAVE` 记录波末状态，`RUN` 记录本局统计。结算后能正常返回主菜单即正常退出，输赢以 `victory` 为准。复测时固定引擎版本、帧率、种子、角色和策略。不同的操作会改变击杀、拾取、属性与后续可选商品，种子只控制随机过程。

## 对照记录

Godot 4.6.3，60 帧，默认难度。表中括号为全局受击次数，站桩列为阵亡波次。

| 种子 | 阿金站桩 | 阿金绕场 | 大黄站桩 | 大黄绕场并贴近首领 |
| --- | --- | --- | --- | --- |
| 12345 | 第 9 波 | 通关（3） | 第 6 波 | 通关（5） |
| 9721 | 第 6 波 | 通关（7） | 第 6 波 | 通关（8） |

六把新武器分别作为初始武器，在相同两个种子下均通关。下表记录整局受击次数。

| 角色与走位 | 初始武器 | 武器 ID | 12345 | 9721 |
| --- | --- | --- | --- | --- |
| 阿金绕场 | 霰弹枪 | `shotgun` | 1 | 11 |
| 阿金绕场 | 弹力球 | `rubber_ball` | 1 | 1 |
| 大黄贴近首领 | 犬牙双刃 | `twin_fang` | 5 | 10 |
| 大黄贴近首领 | 护卫盾 | `riot_shield` | 4 | 10 |
| 旺财贴近首领 | 冰霜铃 | `frost_bell` | 1 | 17 |
| 铁锤贴近首领 | 电磁线圈 | `tesla_coil` | 1 | 10 |

两组种子仅用于回归。脚本在商店正常扩充装备，战斗结果受整套装备、升级和走位影响。
