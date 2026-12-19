# 暴走汪星人试玩与回归

从包含 `project.godot` 的目录运行。使用 Godot 4.6，首次在新检出中运行脚本前，先导入资源并生成脚本类缓存。

```sh
godot --headless --import
godot --headless --fixed-fps 60 --script res://tests/rewards.gd
godot --headless --fixed-fps 60 --script res://tests/waves.gd
godot --headless --fixed-fps 60 --script res://tests/visuals.gd
godot --headless --fixed-fps 60 --script res://tests/integration.gd
```

- `rewards` 用 256 个种子抽样，检查品质、角色禁用、合成、锁定、四选一和连续升级。
- `waves` 检查各波出怪、四边分布、持续接触伤害、清场、施法与首领预警。
- `visuals` 检查战斗信息位置、血条与倒计时，以及受击特效的数量和回收。
- `integration` 从菜单启动，检查角色、射程、受伤、材料、升级、购买和结算。该脚本会放置测试掉落物、跳波并模拟首领超时和击杀。

## 复测平衡

```sh
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- ranger 12345 idle
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- ranger 12345 move
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd -- well_rounded 12345 hunt
```

从左至右为角色 ID、正整数种子、走位方式。末尾可再传 1 到 19 的波数，在该波商店停止。默认打到结算。手动试玩时在选角页填同一种子，选同一角色。留空可随机开局，暂停和结算页可查看本局种子。

- `idle` 原地不动。
- `move` 按椭圆路线持续移动。
- `hunt` 平时绕场，首领战贴近攻击，蓄力和冲锋时侧移。

脚本通过移动输入和界面按钮操作，不改属性、敌人、金钱或波长。策略会优先买入匹配武器和输出类道具。日志的 `WAVE` 记录波末状态，`RUN` 记录本局统计。结算后能正常返回主菜单即正常退出，输赢以 `victory` 为准。复测时固定引擎版本、帧率、种子、角色和策略。不同的操作会改变击杀、拾取、属性与后续可选商品，种子只控制随机过程。

## 对照记录

Godot 4.6.3，60 帧，默认难度。表中括号为全局受击次数，站桩列为阵亡波次。

| 种子 | 阿金站桩 | 阿金绕场 | 大黄站桩 | 大黄绕场并贴近首领 |
| --- | --- | --- | --- | --- |
| 12345 | 第 6 波 | 通关（3） | 第 6 波 | 通关（4） |
| 9721 | 第 6 波 | 通关（4） | 第 6 波 | 通关（8） |

相同输入复跑种子 12345 的阿金站桩与绕场，逐波记录和结算一致。其余九名角色用 12345 检查了前三波。以上结果仅覆盖脚本策略，玩家难度仍需真人试玩。
