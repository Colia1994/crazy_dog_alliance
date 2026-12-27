# 暴走汪星人试玩与回归

从包含 `project.godot` 的目录运行。使用 Godot 4.6，首次在新检出中运行脚本前，先导入资源并生成脚本类缓存。

```sh
godot --headless --import
godot --headless --fixed-fps 60 --script res://tests/legendary_weapons.gd
godot --headless --fixed-fps 60 --script res://tests/legend_hits.gd
godot --headless --fixed-fps 60 --script res://tests/rooftop_items.gd
godot --headless --fixed-fps 60 --script res://tests/roof_weapon_art.gd
godot --headless --fixed-fps 60 --script res://tests/small_chest.gd
godot --headless --fixed-fps 60 --script res://tests/small_chest_ui.gd
godot --headless --fixed-fps 60 --script res://tests/wave_sweep.gd
godot --headless --fixed-fps 60 --script res://tests/dog_gear.gd
godot --headless --fixed-fps 60 --script res://tests/shop_purchase_tiers.gd
godot --headless --fixed-fps 60 --script res://tests/projectile_paths.gd
godot --headless --fixed-fps 60 --script res://tests/weapon_origins.gd
godot --headless --fixed-fps 60 --script res://tests/melee_paths.gd
godot --headless --fixed-fps 60 --script res://tests/late_combat.gd
godot --headless --fixed-fps 60 --script res://tests/boss_chest.gd
godot --headless --fixed-fps 60 --script res://tests/boss_chest_ui.gd
godot --headless --fixed-fps 60 --script res://tests/endless_waves.gd
godot --headless --fixed-fps 60 --script res://tests/endless_flow.gd
godot --headless --fixed-fps 60 --script res://tests/follow_map.gd
godot --headless --fixed-fps 60 --script res://tests/rooftop_pressure.gd
godot --headless --fixed-fps 60 --script res://tests/mobile_shop.gd
godot --headless --fixed-fps 60 --script res://tests/shop_readability.gd
godot --headless --fixed-fps 60 --script res://tests/shop_sky.gd
godot --headless --fixed-fps 60 --script res://tests/shop_merge.gd
godot --headless --fixed-fps 60 --script res://tests/crew_progress.gd
godot --headless --fixed-fps 60 --script res://tests/unlock_ui.gd
godot --headless --fixed-fps 60 --script res://tests/paw_strikes.gd
godot --headless --fixed-fps 60 --script res://tests/pick_flow.gd
godot --headless --fixed-fps 60 --script res://tests/result_flow.gd
godot --headless --fixed-fps 60 --script res://tests/intermission.gd
godot --headless --fixed-fps 60 --script res://tests/enemy_silhouettes.gd
godot --headless --fixed-fps 60 --script res://tests/enemy_readability.gd
godot --headless --fixed-fps 60 --script res://tests/weapon_cadence.gd
godot --headless --fixed-fps 60 --script res://tests/snack_trees.gd
godot --headless --fixed-fps 60 --script res://tests/shot_tracking.gd
godot --headless --fixed-fps 60 --script res://tests/melee_motion.gd
godot --headless --fixed-fps 60 --script res://tests/item_strikes.gd
godot --headless --fixed-fps 60 --script res://tests/parcel_descent.gd
godot --headless --fixed-fps 60 --script res://tests/owner_parcels.gd
godot --headless --fixed-fps 60 --script res://tests/snack_attacks.gd
godot --headless --fixed-fps 60 --script res://tests/snack_drops.gd
godot --headless --fixed-fps 60 --script res://tests/snack_tree_art.gd
godot --headless --fixed-fps 60 --script res://tests/keepsake.gd
godot --headless --fixed-fps 60 --script res://tests/keepsake_art.gd
godot --headless --fixed-fps 60 --script res://tests/keepsake_flow.gd
godot --headless --fixed-fps 60 --script res://tests/rewards.gd
godot --headless --fixed-fps 60 --script res://tests/waves.gd
godot --headless --fixed-fps 60 --script res://tests/visuals.gd
godot --headless --fixed-fps 60 --script res://tests/integration.gd
godot --headless --fixed-fps 60 --script res://tests/ranged_gear.gd
godot --headless --fixed-fps 60 --script res://tests/close_gear.gd
godot --headless --fixed-fps 60 --script res://tests/supply_ui.gd
godot --headless --fixed-fps 60 --script res://tests/armory.gd
godot --headless --fixed-fps 60 --script res://tests/roster.gd
godot --headless --fixed-fps 60 --script res://tests/dog_styles.gd
godot --headless --fixed-fps 60 --script res://tests/dog_motion.gd
godot --headless --fixed-fps 60 --script res://tests/title_art.gd
godot --headless --fixed-fps 60 --script res://tests/arena_motion.gd
godot --headless --fixed-fps 60 --script res://tests/canine_stride.gd
godot --headless --fixed-fps 60 --script res://tests/canine_rig.gd
godot --headless --fixed-fps 60 --script res://tests/canine_tail.gd
godot --headless --fixed-fps 60 --script res://tests/canine_footing.gd
godot --headless --fixed-fps 60 --script res://tests/paw_ground.gd
godot --headless --fixed-fps 60 --script res://tests/demo_stride.gd
godot --headless --fixed-fps 60 --script res://tests/weapon_readability.gd
godot --headless --fixed-fps 60 --script res://tests/schnauzer.gd
godot --headless --fixed-fps 60 --script res://tests/arena_art.gd
godot --headless --fixed-fps 60 --script res://tests/edge_pickups.gd
godot --headless --fixed-fps 60 --script res://tests/item_links.gd
godot --headless --fixed-fps 60 --script res://tests/attribute_panel.gd
godot --headless --fixed-fps 60 --script res://tests/loadout_details.gd
godot --headless --fixed-fps 60 --script res://tests/enemy_art.gd
godot --headless --fixed-fps 60 --script res://tests/attack_art.gd
godot --headless --fixed-fps 60 --script res://tests/impact_feedback.gd
godot --headless --fixed-fps 60 --script res://tests/weapon_art.gd
godot --headless --fixed-fps 60 --script res://tests/item_art.gd
godot --headless --fixed-fps 60 --script res://tests/shop_guide.gd
godot --headless --fixed-fps 60 --script res://tests/pause_items.gd
godot --headless --fixed-fps 60 --script res://tests/pause_phone.gd
godot --headless --fixed-fps 60 --script res://tests/soundtrack.gd
godot --headless --fixed-fps 60 --script res://tests/elites.gd
godot --headless --fixed-fps 60 --script res://tests/boss_skills.gd
godot --headless --fixed-fps 60 --script res://tests/boss_guard.gd
godot --headless --fixed-fps 60 --script res://tests/ember_seal.gd
godot --headless --fixed-fps 60 --script res://tests/encounter_ui.gd
godot --headless --fixed-fps 60 --script res://tests/pressure.gd
godot --headless --fixed-fps 60 --script res://tests/build_items.gd
godot --headless --fixed-fps 60 --script res://tests/build_shop_ui.gd
godot --headless --fixed-fps 60 --script res://tests/upgrade_choices.gd
godot --headless --fixed-fps 60 --script res://tests/builds.gd
godot --headless --fixed-fps 60 --script res://tests/reaction.gd
godot --headless --fixed-fps 60 --script res://tests/warnings.gd
python3 -B tests/test_compare_boss.py
```

- `legendary_weapons` 对照四个流派各 1000 个种子。第 8 波结束起，幸运 ≥20、对应属性 ≥8 才能刷出 T4 传说专武。另测开局禁选、角色限制、武器满槽、锁定后失去属性以及首领宝箱隔离。
- `legend_hits` 复核月牙刃半血增伤、雷云灯选取最近六只并减速、星轨弩穿透后转向、机关犬炮二次爆炸，以及磁力钩末端增伤。`projectile_paths`、`weapon_origins` 和 `melee_paths` 检查实际出手位置、射程与碰撞。
- `rooftop_items`、`dog_gear` 检查道具上限、流派配对、幸运代价和穿戴位置。`shop_purchase_tiers` 验证同名同阶合成、不同阶保留两把和满槽拦截。
- `wave_sweep`、`small_chest` 和 `small_chest_ui` 检查波末回收及免费三选一。精英击杀必掉小宝箱，主人空投拆封后有 8% 概率掉箱。检查地上漏捡、同波两箱、领取、放弃和商店随机序列隔离。
- `late_combat` 检查首杀掉落、远处休眠、贴身伤害与受击。`frame_cost.gd` 单独测第 19 波，保留原来至少 30 次击杀的检查。可在 `--script res://tests/frame_cost.gd` 后追加 `-- high-damage`，仅在压测中增加 150% 伤害以覆盖密集击杀和生成掉落。相同配置下交替跑两版，无窗口耗时只衡量逻辑开销。
- `crew_progress` 用临时存档验证 4 个解锁条件、败局、重复通关、重读和两次写入合并。逐只检查 64 组首波商店、专属武器购买与合成。
- `unlock_ui` 检查锁定卡的鼠标与键盘预览、随机选择、回车保护、解锁后出战和武器记忆。初始 12 位可用，16 位都能预览。
- `paw_strikes` 检查爪击和雪绒爪的抬爪、命中、收爪、暂停及高速重复攻击，另测减速、弹簧击退和首领免控。飞盘穿弹、雪球溅射边界由 `ranged_gear` 覆盖。
- `pick_flow`、`result_flow`、`intermission` 检查选角预览、结算重开、暂停和连续升级。商店点商品上的锁可保留，再点一次取消。点武器数量可合并或卖出，点道具栏可查看全部道具和联动，点「全部属性」查看数值来源。
- `follow_map`、`rooftop_pressure` 检查跟随镜头、小天台、靠墙出生距离、屏外技能限制、围堵和俯冲。第 9 波遇到飞贼鸦锁线时横向闪避，遇到辣椒鸽预判时转向。第 5 波起的桶甲浣熊抵消 65% 击退，远程属性弹丸直击它时造成 1.5 倍伤害。
- `mobile_shop`、`shop_merge` 检查触摸锁定、折叠的武器和道具、合并确认与套装变动。保留购买同名同阶武器自动合成的规则。
- `shop_readability` 在 667×375 下检查同品质武器和道具的底色与轮廓、文字边界、按钮和价格栏。购买后重抽同一格，确认图标和可点击区域跟着类别切换。`shop_sky` 检查四种屏幕下的背景覆盖和触控穿透。
- `enemy_silhouettes`、`enemy_readability` 检查怪物轮廓、大小、碰撞半径和攻击预警。
- `weapon_cadence` 用 12 秒连续攻击对照面板秒伤。换目标、暂停、超出射程都不应积累额外攻击。
- `snack_trees` 检查 40 个种子的空投种类、位置、时机，以及实战开包、拾取、战后清理和随机序列隔离。`snack_attacks` 覆盖武器索敌与命中，`snack_drops` 覆盖红心果和金骨饼干结算，`snack_tree_art` 检查图标与贴图缓存。
- `keepsake`、`keepsake_art`、`keepsake_flow` 检查 16 件专属道具的条件、插画和加成。覆盖选角、暂停、升级、购入、合成、出售与重开。
- `rewards` 用 256 个种子抽样，检查品质、角色禁用、合成、锁定、四选一和连续升级。
- `waves` 检查各波出怪、四边分布、持续接触伤害、清场、施法与首领预警。
- `visuals` 检查战斗信息位置、血条与倒计时，以及受击特效的数量和回收。
- `integration` 从菜单启动，检查角色、射程、受伤、材料、升级、购买和结算。该脚本会放置测试掉落物、跳波并模拟首领超时和击杀。
- `ranged_gear` 和 `close_gear` 通过实际碰撞检查散射、弹跳、双向突刺、击退、减速和电弧目标数量。
- `supply_ui` 检查合成报价、锁定、材料不足、装备详情及卖出确认。
- `schnauzer` 检查胡椒连续两次嗅闻、默认左轮、14 点初始生命、暴击率加成、120 拾取半径、与小青蛙叠加和换局重置。
- `arena_art`、`enemy_art`、`attack_art` 检查天台边界、敌人剪影和原有尺寸、攻击贴图、预警层级及命中方向。
- `impact_feedback` 从实际命中检查暴击与普攻分开显示、受击后复位、无敌时不重复弹字、掉落物显示尺寸及清理。
- `roster` 和 `dog_styles` 检查 16 位队员的打法、限制、外形、选角切换和战斗贴图，绘图不消耗游戏随机数。
- `dog_motion` 检查 16 位队员的 32 套待机和跑步动作、循环衔接、眨眼和不同帧率下的表现。
- `title_art` 和 `arena_motion` 检查主菜单、武器演示和战斗的角色色、动作与贴图，复核 30、60、120 帧下的步幅、四爪落点、转身、脚印、碰撞和受击反馈。
- `canine_stride`、`canine_rig` 和 `canine_tail` 检查小跑与奔跑的落爪次序、支撑期滑步、肘膝弯曲方向、连续转弯时的重心、尾巴轮廓和贴图复用。
- `canine_footing` 按 30、60、120 帧模拟绕圈、变速、反向和急停出爪，核对连续承重时同一脚掌的世界坐标和原地转向的后脚支点。`paw_ground` 检查天台脚印和水纹是否跟随实际落脚。
- `breed_faces` 和 `breed_coats` 检查侧面、斜面、正面、毛色和待机抬爪。`demo_stride` 核对武器演示的上步和收势，`weapon_readability` 复核多武器收纳、出手方向和枪口位置。
- `weapon_art` 和 `item_art` 检查 35 把武器、56 件商店道具的插画尺寸、唯一性、透明边距和缩放贴图。
- `edge_pickups` 覆盖四边、四角的 18 次击杀。检查落点、回弹、磁吸、波末回收和随机数消耗，`integration` 还检查角色走到各边线时的可见范围。
- `item_links` 逐件比较买入和持有时的道具贡献，包括武器秒伤与射程、叠加、代价、条件和上限。理论秒伤按单发命中计算，不计穿透、弹跳、溅射或同时命中多个目标。
- `attribute_panel` 和 `loadout_details` 检查 16 项属性的实际数值和来源，以及商店、背包、暂停页的鼠标与键盘操作、焦点恢复和防误购。
- `shop_guide` 逐件检查道具卡排版，另测减益、属性上限、配对激活、分类筛选、叠加和刷新。
- `pause_items` 检查暂停页的武器流派、道具效果、套装状态、滚动和返回。
- `pause_phone` 在 667×375、844×390 和 1024×768 下检查满装备暂停、卷卷远射计数、借用玩具、重开确认和右上角避让。胶囊为空或旋转后坐标超出顶部区域时，生命和材料回到原位。
- `soundtrack` 在无声驱动中显式启动音乐，检查选曲、切换、返回小节、M 键和全局随机数。其余无窗口测试默认跳过播放。
- `armory` 检查 16 个角色的武器池、鼠标与快捷键，开局、商店与实战数值，另测铆钉枪穿透、冲击钻方向。
- `elites` 检查场内起手、预判冲锋、三印、后期追印、波次强化、暂停和击杀打断。
- `boss_skills` 检查熔印落点、预警互斥、半血换招、冲锋终点、环震内圈、两段地裂各结算一次及硬直反击。
- `boss_guard` 检查满血致命重击、护甲与闪避、同波回满、非满血、保命后的撤离时间，以及贴身、精英和后续灼烧都不能触发保命。
- `ember_seal` 覆盖世界坐标、八次脉冲时点、满热续燃、末段误入、出圈散热、护甲、无敌和取消。
- `reaction` 检查采样、延迟、转向失误、逐帧重放、不同种子的差异，以及操作和全局随机数之间的隔离。
- `warnings` 逐个检查首领的五类预警、漏看后的移动、持续燃烧地面的避让、重复采样与随机数隔离。
- `test_compare_boss.py` 验证日志缺失、败局计入、策略与位移、配对分歧、未结算、旧版兼容、逐次预警与总数核对、输出分布和 CSV 导出。
- `encounter_ui` 检查血条、技能提示、阶段切换、文字边界和战后恢复材料与击杀。
- `pressure` 检查 20 波的刷怪预算、精英替换、实际掉落、普通波存活过关与首领超时失败。
- `build_items` 核对 12 件流派道具与 20 件通用道具，包括价格、图标、叠加上限、常驻和配对效果。
- `build_shop_ui` 检查 B 键、背包翻页、售出提示、焦点和控件边界。
- `upgrade_choices` 使用 512 个种子核对匹配权重、保留品质、换组限次、属性上限、连续升级和按键响应。
- `builds` 通过真实商店按钮验证买入、合成、卖出、恢复、持有上限、混搭加成，以及道具池耗尽后的补位。

## 混搭、元素和后期负载

两系各装备至少两把武器时，伤害增加 30%。远程和元素各两把时另加 2 点护甲。三系各两把不会重复增加伤害，拆掉远程或元素的一对只撤销对应的套装效果与额外护甲。元素两件、六件各加 1 点回复。背包、买入预览、合并与卖出确认、属性来源应与实际数值一致。

```sh
for test in builds attribute_panel shop_readability element_pair_text shop_locked_reroll item_preview_cost \
    melee_order shot_contact_order melee_burst_cost feedback_budget burst_draw_cost strike_draw_cost \
    encounter_warmup pickup_shape chest_preparation
do
    godot --headless --fixed-fps 60 --script "res://tests/$test.gd" || exit 1
done
```

`chest_preparation` 检查仅在有宝箱的回收动画中分帧准备隐藏面板，未开箱时不抽奖、不响应输入、不发声。还覆盖跳过回收、切换对局、首领胜利和超时。

原生 Godot 加载导出包可以检查资源差异。要测微信包自带的 WebAssembly 引擎，按[离线运行说明](../tools/wechat/README.md)使用 `bench.cjs`。例如给两版分别传相同的 `--role gunner --seed 1422502`，从选角跑到结算，按 `ROUND_COST` 比较双方均进入的第 15～19 波。计时应单进程交替跑两版，避免与批量平衡模拟争用 CPU。

`ROUND_COST` 对每波、每阶段给出样本数、耗时分位数和最大值。`over_16666_us` 与 `over_33333_us` 分别统计相邻显示帧间隔超过 1/60 秒和 1/30 秒的次数，第二项已计入第一项。计数在采样结束后完成。相邻间隔包含测试输入、引擎和本机调度，不代表手机掉帧次数。

## 主人玩具、天台变招和手机结算

在仓库根目录用固定物理步运行。无窗口模式验证逻辑、输入与控件布局，不能测量微信真机的绘制帧率。

```sh
for test in pack_life canine_preview impact_signature owner_toys toy_trial toy_ui chest_hints level_impact level_touch \
    crow_return rolling_raccoon roof_watch last_blow seed_retry enemy_pose_cost enemy_pursuit contact_cost \
    orbit_cost late_cost frame_pacing feedback_settings
do
    godot --headless --fixed-fps 60 --script "res://tests/$test.gd" || exit 1
done
godot --headless --fixed-fps 60 --quit-after 105000 --script res://tests/rooftop_runs.gd -- \
    schnauzer 1 miss 20 "" ranged toys
godot --headless --fixed-fps 60 --quit-after 105000 --script res://tests/rooftop_runs.gd -- \
    hunter 218 miss 20 "" element toys snipe
godot --headless --fixed-fps 60 --script res://tests/shop_effort.gd
godot --headless --fixed-fps 60 --quit-after 105000 --script res://tests/rooftop_runs.gd -- \
    well_rounded 218 miss 20 fist hybrid toys one-reroll
```

给 `rooftop_runs.gd` 的 `toys` 或 `toys snipe` 之后追加 `first-shelf`（只买首屏）或 `one-reroll`（每波最多刷新一次，仍可买刷新后的商品）。这两档用 `SHOP` 记录进店数、实际刷新数和成功购买数，不限制升级重选。省略参数沿用原购买策略和日志。`shop_effort.gd` 用充足材料和固定货架验证三档策略。

- `canine_preview` 通过选角页右侧大头像试跑 16 只狗，检查转身、停步、取消和只预览未解锁角色。
- 卷卷暂停页和 `SNIPER` 日志按波次记录弹丸直击与远射增伤次数。穿透弹按命中的目标逐个计算，空投和溅射不计。第八个参数 `snipe` 仅将卷卷首领战的常规目标距离从 72 改成 300 像素，仍按同一策略躲技能。省略该参数可与原有样本比较。
- `owner_toys` 和 `toy_ui` 覆盖小宝箱的限选、轮换、试用动画、暂停和跨波清理。实战脚本第七个参数省略时选第一格，传 `toys` 时选首件开出的玩具，传 `return_disc`、`treat_ball` 或 `tug_rope` 时只拿指定玩具。未出现时不会强行发放。`fetch_disc` 是边牧武器。
- `toy_trial` 检查第 2～7 波的首次双份空投。主动捡到主奖后可试到本波结束，波末回收不触发试用。未消耗后续宝箱次数。日志中的 `TRIAL` 只记录成功试用的波次和玩具。
- `TOY` 记录正式领取波次、命中、实际扣血与首领承伤。飞盘记录出手次数，球记录掉落、捡到和实际触发治疗的次数，拉绳只统计真正弹回的次数。选择玩具会放弃一个常规道具，后续配装也可能变化。
- `roof_watch`、`crow_return` 和 `rolling_raccoon` 检查第 9、13、17 波及无尽的招式顺序、屏外取消、沿线命中和侧移避让。`last_blow` 核对结算提示，`RUN.last_blow` 只在实际死亡时记录招式。`seed_retry` 比较同种子重试时的随机流、初始武器与首个出生点。
- 在战斗或波末商店打开「暂停 → 设置」，查看对应波次的平均帧率与超过 50 毫秒的帧数。按游戏主循环实际间隔统计，跳过暂停与后台时间，每波清零，不写入存档。仅伤害数字档位保存在本机 `user://combat_display.cfg`。
- `frame_pacing` 检查自动模式的切换和重点数字。连续两个约 1 秒的窗口各有至少 3 帧且至少 25% 的帧超过 25 毫秒时精简。连续三个窗口平均不超过 20 毫秒、慢帧比例不超过 10% 才恢复。精简模式最多同时新开 6 组普通数字，已出现的数字正常结束，暴击、击杀、重击、首领、精英、玩家受伤以及火花仍保留。
- `godot --headless --fixed-fps 60 --script res://tests/frame_pacing.gd -- cost` 比较同一帧 32 个命中点的两档绘制脚本耗时。追加 `reverse` 可反转顺序。无窗口结果不含真机 GPU 提交和显示延迟。
- `pack_life`、`impact_signature`、`level_touch`、`level_impact` 和 `chest_hints` 覆盖犬种动作、密集打击、触屏取消、强化数值及配装收益。四个 `cost` 专项分别测敌人姿势、命中反馈、武器冷却与溅射。另请查看「战斗性能复测」中的整帧负载。

## 天台小队

```sh
godot --headless --fixed-fps 60 --script res://tests/crew_identity_ui.gd
godot --headless --fixed-fps 60 --script res://tests/crew_traits.gd
godot --headless --script res://tests/crew_portraits.gd -- /tmp/dogs.png
godot --headless --fixed-fps 60 --script res://tests/breed_faces.gd
godot --headless --script res://tests/breed_coats.gd
godot --headless --script res://tests/canine_tail.gd
python3 -B tests/test_crew_compare.py
```

选角检查包括 16 个推荐起手、手选武器后的提示、锁定预览和手机横屏卡片。战斗检查覆盖命中距离、霜冻追击、工程击退、移动加成、拾取回血、波次成长上限和商店重算。

轮廓图从左到右为选角立绘、无配饰头像、正面、斜前方、侧面、斜背面和背面。每组缩至 32×32，任意两只的剪影至少相差 32 个像素。这只检查轮廓，仍需对照动作看耳根、领巾、尾根和足底。`breed_faces` 检查口鼻和眉色，以及小雪在 30、60、120 帧下歪头抬爪、停止和起跑。`breed_coats` 和 `canine_tail` 检查躯干图集、花色和尾部。

以下是画稿取舍。链接用于核对犬种特征，着色、表情和步态也有角色化处理。小雪的造型另参考主人提供的形象，原图不随游戏分发。

| 队员 | 犬种参考 | 缩图与动作复查重点 |
|---|---|---|
| 大黄 | [中华田园犬](https://news.sicau.edu.cn/info/1133/79056.htm) | 黄毛、立耳和上翘的弯尾 |
| 拆拆 | [哈士奇](https://images.akc.org/pdf/breeds/standards/SiberianHusky.pdf) | 双眼异色、浅面罩、灰背和蓬尾 |
| 坦克 | [斗牛犬](https://images.akc.org/pdf/breeds/standards/Bulldog.pdf) | 扁鼻、额纹、宽下颌和低垂短尾 |
| 闪电 | [灵缇](https://images.akc.org/pdf/breeds/standards/Greyhound.pdf) | 后折耳、细长吻、深胸收腹，腾空时背线舒展 |
| 豆豆 | [吉娃娃](https://images.akc.org/pdf/breeds/standards/Chihuahua.pdf) | 圆额、大眼、宽耳和小胸围 |
| 阿金 | [金毛](https://images.akc.org/pdf/breeds/standards/GoldenRetriever.pdf) | 垂耳、宽吻、胸前长毛与羽状尾 |
| 卷卷 | [贵宾犬](https://images.akc.org/pdf/breeds/standards/Poodle.pdf) | 卷曲耳毛和躯干毛，尾端修成球形 |
| 旺财 | [柯基](https://images.akc.org/pdf/breeds/standards/PembrokeWelshCorgi.pdf) | 大立耳、橘白脸、短腿快步 |
| 铁锤 | [罗威纳](https://images.akc.org/pdf/breeds/standards/Rottweiler.pdf) | 黑底棕眉点、棕颊、宽方头和厚胸 |
| 毛毛、奶糖 | [萨摩耶](https://images.akc.org/pdf/breeds/standards/Samoyed.pdf) | 毛毛抿嘴微笑、尾尖轻卷，奶糖张嘴笑、颈毛与背卷尾更饱满 |
| 黑风 | [德国牧羊犬](https://images.akc.org/pdf/breeds/standards/GermanShepherdDog.pdf) | 立耳、深色口鼻、黑鞍和低尾 |
| 胡椒、小雪 | [迷你雪纳瑞](https://images.akc.org/pdf/breeds/standards/MiniatureSchnauzer.pdf) | 胡椒留银灰方胡和浅尾尖，小雪有奶白眉、暖棕圆胡、白胸白袜与短黑尾 |
| 追风 | [边境牧羊犬](https://www.royalkennelclub.com/breed-standards/pastoral/border-collie/) | 半立耳、额头白斑、白颈、低尾白尖 |
| 豆卷 | [腊肠犬](https://www.royalkennelclub.com/breed-standards/hound/dachshund-long-haired/) | 低长躯干、长吻、大垂耳和短步幅 |

用下文的 `rooftop_runs.gd` 分别为两版生成日志。武器参数传空字符串使用各自推荐起手。阿金、胡椒、追风走 ranged，卷卷、旺财、奶糖走 element，铁锤和豆卷走 engineering，其余走 melee。按角色、种子、策略各存一份完整的标准输出为 `.txt`，两个目录分别传给 `python3 -B tests/crew_compare.py BASE CANDIDATE`。本轮使用 218、8119、9721、12345、48119 的 miss 和 347 的 duel。每组固定流派与操作策略，角色与武器一同调整，不能从通关数单独推断某一项被动的强度。

## 手机横屏的天台难度复测

用 `rooftop_runs.gd` 固定 844×390 窗口，避免无窗口运行时的默认正方形视野影响刷怪。以下命令以近战为例。替换最后一行即可切换种子、操作方式和流派。

```sh
godot --headless --fixed-fps 60 --quit-after 105000 --script res://tests/rooftop_runs.gd -- \
  well_rounded 218 miss 20 twin_fang melee
```

| 流派 | 角色 | 初始武器 | 选购策略 |
|---|---|---|---|
| 近战 | well_rounded | twin_fang | melee |
| 远程 | ranger | pistol | ranged |
| 元素 | mage | frost_bell | element |
| 工程 | engineer | tesla_coil | engineering |
| 混搭 | well_rounded | wrench | hybrid |

配对种子用 218、9721、12345、48119、73643、92581，额外样本用 1093、60468。`miss` 在普通波绕行，精英和首领出现后主动走位，只有首领战加入 14～22 帧延迟、10% 方向失误和 25% 预警漏看。`idle` 全程站桩。两种模式都走实际商店和升级流程，使用临时进度。

`LOADOUT` 记录进入第 9、15 和 20 波时的装备与理论秒伤，未计算命中率、穿透和群伤收益。`HURT` 记录第 2～19 波有效扣血，最低血量按零截断。`RUN` 中 `hits_by_wave` 用于比较各波压力，`encounters` 的第 20 波记录用于识别抵达首领，只有 `settled` 为真才统计 `victory`。自动走位结果仅供对照，不能据此推断玩家的通关率。

### 天台版首轮结果

普通难度，使用上表五种开局。配对旧版为 `5ec45ff` 的固定镜头日志，后两行都使用跟随镜头、同一套怪物和商店。每行 6 个种子 × 5 种开局。最后两行只调整首领基础生命。

| 版本 | 第 9 波受伤局 | 第 9～19 波平均受击 | 到达首领 | 通关 |
|---|---:|---:|---:|---:|
| 旧版 | 13/30 | 9.03 | 30/30 | 22/30 |
| 大天台，首领生命 87,204 | 21/30 | 14.67 | 29/30 | 21/30 |
| 大天台，首领生命 117,390 | 21/30 | 14.67 | 29/30 | 14/30 |

计入额外两组种子，39/40 到达首领，18/40 通关。近战、远程、元素、工程、混搭分别通关 2、3、3、6、4 局，每组 8 局。压力从第 9 波开始上升，淘汰仍集中在首领战。种子 218、9721 的五种开局站桩全在第 6～8 波倒下，同样开局主动走位通关 5/10。另测爪击开局，坦克的小天台和大黄的大天台各两局都到达首领，均未通关。

按每个流派进入第 9 波的理论秒伤排序，最高两局合计 10 局，第 9～12 波平均受击 3.1 次，通关 6 局。其余 30 局平均受击 4.0 次，通关 12 局。若改用秒伤乘以护甲和闪避折算的有效生命排序，前组通关 4/10，后组 14/30。高输出组在中期占优，单个面板分数不足以预测最终胜负。

## 金骨宝箱和无尽挑战

第 20 波击败首领就结算主线通关和角色解锁。点战报上的「开启金骨宝箱」，从三件不同的 T3～T4 奖励中免费选一件。每箱保底一件传说道具。武器栏有空位时优先提供契合现有流派的传说武器，满栏时可将一把未满级武器升到 T4，满栏且全部传说时改出三件道具。返回战报再开箱不会刷新奖励。

领取后先处理待选升级，再进商店。点「无尽第 21 波」保留当前配装继续战斗。此后每五波有一场 90 秒首领战，击败首领可再开一箱。中途失败或超时保留主线胜利，只记录已经守住的波次。最高波次与已解锁角色同存于本机 `user://crew.cfg`，重新开局不会继承装备。

四个脚本分别覆盖奖励池和随机数隔离、手机横屏卡片与防连点、循环阵容与刷怪上限、从击败首领到整备再出发的场景流程。`endless_flow.gd` 加速波次及击杀以验证交互。以下命令从第 1 波开始实战，沿用上文的 `miss` 操作策略。最后的目标波次仅限制测试时长。

```sh
godot --headless --fixed-fps 60 --quit-after 155000 --script res://tests/rooftop_runs.gd -- \
  engineer 1093 miss 35 tesla_coil engineering
```

目标波次大于 20 时，脚本在每场胜利后选宝箱第一件，优先拿武器或升阶。达到目标波次后停在战报或商店。`RUN.victory` 只表示主线通关，`cleared` 为实际守住的最高波次，`chests` 只列已经领取的奖励。用 `encounters` 中的 `defeated` 和 `time` 统计单场首领战。

### 无尽耐久对照

从上文 40 局中选出已通关的 18 套开局，分别从第 1 波重新跑两遍。两版的前 20 波逐波受击数、第 20 波首领战结果和首箱领取内容一致。令 d 为超出 20 的波数，初版生命倍率为 `sqrt(1 + 0.10d)`，调整后为 `1 + 0.05d + 0.006d²`。其余规则不变。

| 首领波 | 初版击败 / 到达 | 调整后击败 / 到达 | 两版均获胜的开局 | 同一批胜局的击败耗时中位数（初版 → 调整后） |
|---|---:|---:|---:|---:|
| 20 | 18/18 | 18/18 | 18 | 35.05 → 35.05 秒 |
| 25 | 16/18 | 16/18 | 16 | 26.50 → 29.65 秒 |
| 30 | 16/16 | 15/16 | 15 | 20.60 → 27.80 秒 |
| 35 | 15/16 | 14/15 | 13 | 16.80 → 31.10 秒 |

调整后，近战 1/2、远程 3/3、元素 2/3、工程 4/6、混搭 4/4 守住第 35 波。样本只包含此前通关的开局，适合观察装备成长后的战斗时长，不能用来估计玩家通关率或给流派排名。

另用同一命令将帧数上限调到 `--quit-after 340000`，对局参数改为 `engineer 218 miss 60 tesla_coil engineering`。这套工程流从第 20 至 55 波共领取 8 次奖励，第 60 波用时 50.2 秒击败首领，测试停在该波战报。此局只验证连续挑战流程，未计入上表。

## 弹道和道具追击

- `shot_tracking` 对 8 种武器各测左右横移和两档速度（122 / 308 像素每秒），另测贴脸开火、收枪、急转与反弹后的新方向。`melee_motion` 检查交替爪击、锤击落点、旋转和收势。
- `item_strikes` 检查同系武器每命中 4～6 次触发一次追击，配套道具缩短为 3～5 次。每系单独冷却 0.65 秒，期间不计数。追击取触发伤害的一部分，单个目标上限为波次加 4，不触发暴击、吸血或连锁追击。

| 武器系别 | 触发道具 | 提前一击 | 追击 |
| --- | --- | --- | --- |
| 近战 | 拳带 | 爪钉 | 命中处追加追爪，36%，最多 2 只 |
| 远程 | 曳光弹 | 测风袋 | 优先折向附近另一只，单体时折回，52% |
| 元素 | 火种瓶 | 闪电发卡 | 稍后在命中点焰爆，29%，最多 3 只 |
| 工程 | 黄铜齿轮 | 太阳能板 | 向命中点磁吸，25%，最多 3 只 |

## 主人空投试玩

第一波必出材料包。此后每六个普通波把两个材料包、两个爱心包、一个金骨包和一次空档打乱。每组有一次双包合投，材料包附赠 2 点回复，或爱心包附赠 3 份材料，合投也只抽一次小宝箱。无尽模式保留这套规则，首领波跳过。

空投先显示爪印落点，1.45 秒后落地。停在 68 像素内 0.55 秒可以拆封，走远后进度消退。进入 135 像素内且没有更近的敌人时，武器也会瞄准包裹，仍受射程限制。路过的弹丸可以打包裹，不消耗穿透和反弹次数。包裹不触发暴击、吸血、追击或击杀奖励。用 `owner_parcels` 验证 512 组种子、双包合投、开包去重、离屏指引及无尽波次，用 `parcel_descent` 验证风摆与触地。

| 包裹图章 | 掉落 | 波末处理 |
| --- | --- | --- |
| 绿色爪币 | 4～7 材料 | 自动回收 |
| 粉色爱心 | 红心果回复 3～5 点生命 | 未捡消失 |
| 金色骨头 | 捡起饼干同时获得 9～13 材料和 2～4 经验 | 未捡消失 |

`playthrough.gd` 的 `RUN.snacks` 记录空投数 `appeared`、开包数 `broken`、饼干掉落数 `biscuits` 和捡到的饼干数 `picked`。原有自动走位不会特意去找空投，比较种子时可以观察顺路捡到的奖励。

## 战斗性能复测

检查帧率对战斗的影响时运行 `python3 -B tests/compare_cadence.py`。复测微信导出包可追加 `--pack build/wechat/engine/godot.zip`。
脚本固定第 19 波的移动输入、补怪数量与 720 个物理步，让近战＋工程、纯元素、霰弹、远程＋元素、奶糖雪球、元素＋工程分别在 30、60、120 帧下运行。
逐步比较角色位置与生命、击杀、暴击与掉落随机状态、敌人、弹道和拾取记录的摘要，发现差异会报告首次出现的物理步。
这一项不计帧耗时，也不验证真实触摸采样、倒计时和自然刷怪的跨设备一致性。下方整帧计时继续使用单独的场景。

整波对照用 `python3 -B tests/compare_wave_clock.py`，同样支持 `--pack build/wechat/engine/godot.zip`。默认种子 12345，可指定 `--seed 12345 218 38021` 同步核对多个种子。输出的 `path` 为整波逐步记录的摘要，便于核对源码和导出包。
固定六件武器、路线和额外生命，让第 9、19 波自然刷怪，在 30、60、120 帧下核对 3000、3600 个物理步、击杀、材料和随机状态。此处固定配装只用来对时，不能推算通关率。
`spawn_space.gd` 检查移动过的容器中敌人出生时的位置和碰撞体。`parcel_deadline.gd` 检查空投在第 33 步开包、最后一步走开、中途暂停、压线到账及回收结算。

```sh
godot --headless --fixed-fps 60 --script res://tests/spawn_space.gd
for hz in 30 60 120; do
  godot --headless --fixed-fps "$hz" --script res://tests/parcel_deadline.gd || exit 1
done
godot --headless --fixed-fps 60 --script res://tests/drop_sleep.gd
godot --headless --fixed-fps 60 --script res://tests/drop_idle_cost.gd
godot --headless --fixed-fps 60 --script res://tests/enemy_cost.gd
godot --headless --fixed-fps 60 --script res://tests/frame_cost.gd -- high-damage followup
godot --headless --fixed-fps 60 --script res://tests/volley_cost.gd
godot --headless --fixed-fps 60 --script res://tests/impact_stability.gd -- cost
godot --headless --fixed-fps 60 --script res://tests/impact_pacing.gd
godot --headless --fixed-fps 60 --script res://tests/hud_clarity.gd
godot --headless --fixed-fps 60 --script res://tests/menu_legibility.gd
godot --headless --fixed-fps 60 --main-pack "$PWD/build/wechat/engine/godot.zip" --script "$PWD/tests/frame_cost.gd" -- high-damage followup phone
godot --fixed-fps 60 --disable-vsync --resolution 1280x720 --script res://tests/battle_batch.gd
godot --fixed-fps 60 --disable-vsync --resolution 1280x720 --script res://tests/projectile_batch.gd
godot --fixed-fps 60 --disable-vsync --resolution 1280x720 --script res://tests/impact_cost.gd
godot --fixed-fps 60 --disable-vsync --audio-driver Dummy --resolution 1280x720 --script res://tests/frame_cost.gd -- high-damage followup
```

整帧脚本在第 19 波使用微信版的静态地板，维持 63 只怪物，初始放置 256 个掉落，六把三级霰弹枪同步开火。脚本增加测试角色的生命和攻速，自动走位，预热 120 帧后采样 600 帧。对比旧版时将同一份脚本拷进旧版测试目录，使用相同 Godot 版本和窗口设置交替运行。

无参数运行保留历史负载与至少 30 次击杀的判定。1.1.2 中这个负载只有 15 次击杀，会以状态码 1 退出。采集密集击杀耗时请让两版都带上 `high-damage`，单独记录无参数结果。

`phone` 按 844 × 390、DPR 3 在常规微信设备对应的 2077 × 960 画布运行。`followup` 在霰弹组增加曳光弹和测风袋，其他组按对应流派增加追击道具。追加 `mixed`、`element`、`gunner`、`snow`、`gadget` 可分别测试近战配工程、纯元素、远程配元素、奶糖雪球减速、元素配工程。均使用固定配装和测试属性。

新旧版对照保留击杀与剩余血量。更换弹丸复用方式可能改变密集敌群的碰撞位置和后续目标，同版本的物理轨迹用 `python3 tests/compare_cadence.py` 对比三档显示频率。固定靶用 `volley_cost.gd` 测直射弹，用 `area_volley.gd` 核对溅射、穿透、弹跳、首次命中步和换枪。对比扩展回收前的版本时给后者追加 `-- baseline`。

固定 60 帧仅用于控制模拟步长。输出包括实际帧间隔的中位数、P95、P99（微秒），以及每帧绘制调用和图元数量的中位数。加 `--headless` 可单独观察逻辑成本，此时绘制计数为 0。桌面数据不能换算成微信真机帧率。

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
- `duel` 平时绕场，遇到精英或首领就对准目标，阿金和追风保持 225 像素距离，其他角色靠近至 72 像素。根据地面预警侧移、避开祭司追印和熔印、进出环震，遇到地裂先斜移再返回原来的横线。
- `hold` 前 19 波和 `duel` 一致，第 20 波松开移动键，保留自动攻击。
- `react` 前 19 波同 `duel`。第 20 波每 9 帧采样一次当前走位意图，等待 14 至 22 帧才按下对应方向键。60 帧下平均指令延迟约 300 毫秒，看到新预警还可能多等 0 至 8 帧才采样。两条指令的执行顺序不会颠倒。
- `slip` 在相同延迟下，每个可以转向的决策有 10% 概率尝试沿用旧方向、松键或按反。只有方向确实改变才算一次失误。失误后锁住按键 27 至 45 帧，直到锁定结束后下一条指令到达才会修正。
- `miss` 在 `slip` 上叠加漏看。首领每次熔印、冲锋、环震、十字地裂和余震预警各有 25% 概率漏看。按种子、技能种类和该技能的施放序号决定，整段提示只判一次。漏看时继续保持攻击距离，冲锋开始或熔印燃烧后仍会避让。`CUE` 逐次记录预警开始帧、种类、序号和漏看标志，`RUN.reaction` 汇总 `cues` 和 `missed`。
- `stress` 压力组同样每 9 帧采样一次，延迟 27 至 35 帧（450 至 583 毫秒），尝试失误的概率 15%，锁定 45 至 72 帧（750 至 1200 毫秒）。

四种模拟只操作测试脚本的虚拟按键，均使用 `_duel_move`。时间、失误率和漏看率是测试假设，未采集真人数据，也未模拟学习过程。反应时间、按错键和漏看使用独立随机流，不消耗战斗或商店随机数。

脚本通过移动输入和界面按钮操作，不改属性、敌人、金钱或波长。策略会优先买入匹配武器和输出类道具。日志的 `WAVE` 记录波末状态，`SKILL` 记录精英或首领的技能提示、出场秒数和剩余生命，`RUN` 内的 `hits_by_wave` 和 `encounters` 记录各波实际受击和遭遇战结果。结算后能正常返回主菜单即正常退出，输赢以 `victory` 为准。复测时固定引擎版本、帧率、种子、角色和策略。不同的操作会改变击杀、拾取、属性与后续可选商品，种子只控制随机过程。

## 通关解锁与专属武器

用胡椒、阿金、旺财、铁锤击败第 20 波首领，分别解锁小雪、追风、奶糖、豆卷。玩家进度保存在本机的 `user://crew.cfg`。无窗口回归和 `playthrough.gd` 图形重放使用临时进度。模拟器预置四个前置角色的通关状态，不会产生玩家存档。原来的 `fist`、`hammer`、`pistol` 对应爪击、骨头锤和网球枪，原来的种子和武器 ID 仍可重放。

以下脚本用同一对种子比较新队员的走位与首领战停步。汇总时校验角色、武器、前 19 波、配装和首领入场状态。只跑漏看组时可把循环和汇总的模式都改为 `miss`，并扩展种子列表。

```sh
(
  set -e
  logs=$(mktemp -d)
  echo "$logs"
  compare_recruit() {
    for seed in 218 9721; do
      for mode in miss hold; do
        file="$logs/crew-$1-$seed-$mode-$2.out"
        godot --headless --fixed-fps 60 --quit-after 105000 --log-file "$file.log" \
          --script res://tests/build_runs.gd -- "$1" "$seed" "$mode" 20 "$2" "$3" >"$file" 2>&1
      done
    done
  }
  compare_recruit xiaoxue snow_claw melee
  compare_recruit collie fetch_disc ranged
  compare_recruit samoyed snowball element
  compare_recruit dachshund spring_bone engineering
  python3 -B tests/compare_boss.py "$logs" --recruits --prefix crew --seeds 218,9721 --modes miss,hold --csv "$logs/crew.csv"
)
```

### 新队员回归结果

Godot 4.6.3，60 帧，默认难度。种子为 218、751、9721、12345、421、2401、601、4868、3067、36277、99173、16387。前 19 波由脚本走位并按流派购物，首领战使用 `miss`。48 局均进入首领战，脚本漏看 118 次预警，共出现 370 次预警。秒伤为首领损失生命除以实际战斗时长，败局也计入平均值。

| 队员 | 初始武器 | 通关 | 首领平均秒伤 | 胜局平均耗时 | 失败种子 |
|---|---|---:|---:|---:|---|
| 小雪 | 雪绒爪 | 10/12 | 3499 | 18.1 秒 | 9721、421 |
| 追风 | 追风飞盘 | 9/12 | 3253 | 19.1 秒 | 12345、421、99173 |
| 奶糖 | 奶油雪球 | 10/12 | 3176 | 20.9 秒 | 12345、601 |
| 豆卷 | 弹簧骨 | 10/12 | 3527 | 17.9 秒 | 12345、3067 |

- 种子 218、9721 的 8 组对照，走位通过 7 局，第 20 波停步通过 0 局。组内前 19 波记录、配装和入场数据一致。
- 追风的飞盘只提高 T2 至 T4 远程伤害倍率。前四组种子平均首领秒伤由 3331 升至 3623，仍通过 3 局，失败种子由 9721 换成 12345。
- 豆卷初版移速 -4%，12 局通过 6 局。仅增加 2 点生命仍通过 6 局，保留初始生命、恢复普通移动速度后通过 10 局。改走位会改变拾取、购物和受击，无法把变化完全归因于避开某个技能。
- 这些种子参与了调参。自动操作用于检查不同构筑的相对表现，不能据此推算真人通关率。

## 首领战走位对照

默认难度，Godot 4.6.3，60 帧。脚本 `build_runs.gd` 的五种开局和购物策略见下文。本轮主对照用 36 个种子，前 24 个沿用上轮，最后 12 个新增。每种子每个流派跑两次完整对局，前 19 波都用 `duel`。进入第 20 波时先松开方向键，再启用 `slip` 或 `miss`。前 19 波失败的对局也计入通关率分母。全程不动的 `idle` 仅用于单独试玩。

```sh
(
  set -e
  logs=$(mktemp -d)
  echo "$logs"
  run_boss_modes() {
    for mode in slip miss; do
      file="$logs/arena-$1-$seed-$mode-$2.out"
      godot --headless --fixed-fps 60 --quit-after 105000 --script res://tests/build_runs.gd -- \
        "$1" "$seed" "$mode" 20 "$2" "$3" >"$file" 2>&1
    done
  }
  seeds=""
  for seed in 218 9741 12345 9721 1171 3067 5987 8753 12113 15991 22621 31991 40507 51827 60373 77167 257 4337 10009 17891 29363 49157 69847 90107 521 2287 6481 11027 13789 20161 27329 34267 46511 57241 79301 95971; do
    seeds="${seeds:+$seeds,}$seed"
    run_boss_modes well_rounded twin_fang melee
    run_boss_modes ranger pistol ranged
    run_boss_modes mage frost_bell element
    run_boss_modes engineer tesla_coil engineering
    run_boss_modes well_rounded wrench hybrid
  done
  python3 -B tests/compare_boss.py "$logs" --prefix arena --modes slip,miss --seeds "$seeds" --csv "$logs/arena.csv"
)
```

`WAVE` 核对各波商店前的击杀、生命、等级、材料、受击次数与武器数，`BUILD` 核对装备、道具和属性，`ENTRY` 核对首领及玩家的初始位置、生命、材料、等级和战斗随机数状态。最大位移是相对首领波入场点的最远直线距离。只读日志时使用 Python 标准库，无需依赖 Godot。部分早期日志没有 `ENTRY` 和实测位移，按现有字段校验。

日志中的 `HIT` 给出受击秒数、护甲与保命结算后的伤害、剩余血量和当时界面提示。提示仅供定位画面，多个伤害来源可能同时存在。`RUN.boss_guard` 表示是否实际触发保命，旧日志缺失时留空，汇总只统计有该字段且进入首领战的局。`RUN.reaction` 中的 `decisions` 和 `delay_frames` 统计到达的指令数与等待的总帧数，包含锁定期间被忽略的指令。`errors` 统计实际触发的失误次数。有效 DPS 按首领初始与剩余生命差除以遭遇战秒数计算，包含败局和接敌时间，未到达首领的局不参与 DPS。时间记录到 0.1 秒。

### 纯工程、混搭与满血保命（`83e5861` → `39f2a43`）

- 混搭仍要求两系各至少两件，伤害加成从 50 降至 30 个百分点。副系偏好、商店权重和升级策略未改。
- 工程第六件额外加 1 点护甲。与磁通核心配对的护甲合计显示为 +3。卖出第六件只损失 +1，合成不增加件数，4+2 混搭不能获得这项加成。
- 首领战每波只有一次满血保命，适用于所有角色。生命上限大于 1 时，熔印首爆、冲锋、环震、地裂或余震在闪避和护甲结算后仍足以击倒角色，保留 1 点生命并获得 0.8 秒无敌。普通受击仍为 0.38 秒。非满血、接触、精英和后续灼烧不触发，回满也不能重置已用的次数。保命后原地停留仍会积热。

#### 完整 20 波对照

旧版 360 局中，前 24 组复用上轮的 240 条等效日志，新增 12 组补跑 120 局。新版 360 局全部重跑。另外对照一档混搭和两档工程参数，各 72 局，共核对 936 局。所有完整对局均抵达首领。版本内两种走位逐对核对 `WAVE`、`BUILD`、`ENTRY`。单系只购买该系武器，混搭只买近战与工程且每系最多四件，两项加成互斥，按对应路线取实测日志。最终代码另用图形模式回放远程 3067 与工程 218 的漏看组，入场、配装和结算与无窗口测试相同。

各列为旧版 → 新版，每格通关数的分母为 36，DPS 为首领战均值，含败局。每场胜负影响 2.78 个百分点，模拟结果不能直接推断真人胜率。

| 路线 | 常规失误通关 | 叠加漏看通关 | 常规 DPS | 漏看 DPS |
| --- | --- | --- | --- | --- |
| 近战 | 31 → 31 | 31 → 31 | 4067 → 4067 | 4209 → 4209 |
| 远程 | 33 → 33 | 27 → 27 | 3869 → 3907 | 3848 → 3875 |
| 元素 | 29 → 29 | 25 → 25 | 3857 → 3857 | 3862 → 3862 |
| 工程 | 27 → 28 | 25 → 28 | 4075 → 4176 | 4142 → 4275 |
| 混搭 | 32 → 28 | 31 → 28 | 4302 → 3678 | 4288 → 3755 |

- 混搭加 40 个百分点时两组均为 31 胜，漏看组与旧版持平。选用 30 后，两组各 28 胜，36 个种子的首次成型波次逐一不变，中位数 3.5 波，P90 为 5 波。代价是平均 DPS 在五条路线中最低，漏看组波动系数从 26.5% 降到 22.4%。新增 12 组的通关数从 10、9 降到 7、8。
- 工程六件加 2 和 3 点护甲在 36 组中逐局同胜负，常规 29 胜、漏看 32 胜，漏看通关率居五条路线之首。选择 +1，两组均为 28 胜。新增 12 个种子里，常规仍为 8 胜，漏看从 7 胜升至 8 胜。工程平均护甲从 12.1 变为 13.1。与旧版逐局对照，常规组多赢 1 局，漏看组多赢 3 局。
- 工程新版从常规切换到漏看，4 局负转胜、4 局胜转负。漏看会改变移动路线，不必然导致受击。例如 51827 号两场入场状态相同，常规组在 3.0 秒承受首爆，漏看组在同一时点没有吃到这次伤害。这个现象属于脚本走位的局限。

#### 低生命远程单独复核

主对照中只有 3067 号阿金触发保命，两种操作各一次。12 生命、6 护甲，首爆原始 18 点，护甲后 13.24 点。原本两场均在 3.1 秒被直接击倒。新版实际扣 11 点，留 1 点，随后仍在 6.6 秒和 6.7 秒倒下。其余远程局的胜负不变。

另取这套配装的 `BUILD` 与 `ENTRY`，固定双方位置、最终属性和战斗随机数状态，武器从零冷却开始。直接进入第 20 波，仅改变操作种子。36 组 × 两种操作，每版 72 局，另各跑一次站桩。常规组首击倒下由 15 局降至 0 局，通关 6 → 11。漏看组首击倒下由 16 局降至 0 局，通关 6 → 7。两版站桩均失败。这 146 局首领战不并入完整对局。

### 首领重击与混搭成型（游戏 `1ca60a8`，统计脚本 `33e3828`）

首领仍有 62,608 点生命、90 秒时限、6 点接触伤害和 1 秒硬直。开场追击调整至 2.35 秒。冲锋前接近到 145 像素或剩余追击约 1.15 秒时，若能完整预警且没有其他施法冲突，锁定一次脚下熔印。首爆后误入火场仍从 3 点开始。高热、散热、闪避、无敌和吸血照常结算。

| 技能 | 预警 | 默认难度原始伤害（旧 → 新） | 躲法 |
| --- | --- | --- | --- |
| 熔印 | 1.1 秒 | 首爆 3 → 18 | 在首爆前离开半径 108 的火圈。护甲减伤后仍足以致死时，圈内显示红色警告 |
| 冲锋 | 0.8 秒 | 8 → 16 | 蓄力时侧移。冲锋速度 760，预警与扫掠半径均为 46，未改变铁卫 |
| 环震 | 1.05 秒 | 6 → 16 | 移入内圈或离开外圈 |
| 十字地裂 | 1.05 秒 | 6 → 14 | 斜向离开两条轴线 |
| 斜裂余震 | 再给 1.05 秒 | 6 → 16 | 回到原十字的横线或竖线，远离交点 |

`boss_skills` 在固定起点按基础移速测试，五种技能各等待 30 帧再向安全区移动，均能躲开。不同位置、复合攻击、误操作和边界阻挡会改变结果。

#### 混搭副系

- 已有多系、还缺两对且有空槽时，首件武器的原有偏好区间（随机数低于 0.68）优先推荐能补单件系的武器。不会把同阶合成算作补件。保留原锁定、价格、品质、禁用和随机探索规则。
- 只装备同系至少两把、仍有两个空位时，按 B 选择副系偏好。下一批首件武器更容易来自该系。可切换或取消，不改变当前报价。获得外系、槽位不足、主系不足两把都会清除选择。
- `BUILD.four_after` 是首次装备至少四把的商店波次，`mixed_after` 是首次两系各至少两把的波次。混搭脚本末尾可加 `target`，按 UI 选择所缺的一系。`picked_after` 记录实际首次点选波次。0 表示未达成或未点选，旧日志缺失值留空。统计按种子去重。

在上面的复测循环内，紧接默认混搭的调用加入以下命令即可追加副系测试。循环结束后在同一个子 shell 内执行最后一行汇总。

```sh
for mode in slip miss; do
  godot --headless --fixed-fps 60 --quit-after 105000 --script res://tests/build_runs.gd -- \
    well_rounded "$seed" "$mode" 20 wrench hybrid target >"$logs/pick-well_rounded-$seed-$mode-wrench.out" 2>&1
done
# 在外层种子循环结束后执行
python3 -B tests/compare_boss.py "$logs" --prefix pick --modes slip,miss --build hybrid --seeds "$seeds"
```

#### 24 个种子的完整对局

主对照 480 局，基线 `c5c8894` 和新版默认购物各 240 局。基线复用上一轮相同代码的 128 条单系日志，另复跑混搭和新增种子。要在旧版补成型记录，仅移入本轮 `tests/build_runs.gd`，省略 `target`。新版另测 48 局可选副系、40 局走位对照，总计 568 局。所有对局抵达第 20 波。两种操作策略的前 19 波、装备与首领入场状态逐对一致。单系跨版本的前 19 波、装备及入场也一致。默认组在添加可选 UI 及致命提醒前运行，最终代码复跑 3067、12345 的 20 局，装备、入场、扣血数值与结算逐局一致。

| 路线 | 常规失误通关（旧 → 新） | 叠加漏看通关（旧 → 新） | 新版常规 DPS | 漏看 DPS（旧 → 新） |
| --- | --- | --- | --- | --- |
| 近战 | 24 → 20 | 24 → 21 | 4018 | 3952 → 4149 |
| 远程 | 23 → 23 | 23 → 19 | 3837 | 3668 → 3850 |
| 元素 | 24 → 21 | 23 → 19 | 4025 | 3773 → 4013 |
| 工程 | 24 → 19 | 24 → 18 | 4101 | 4050 → 4171 |
| 混搭 | 24 → 22 | 24 → 22 | 4443 | 3934 → 4456 |
| 合计 / 均值 | 119 → 105 | 118 → 99 | 4085 | 3875 → 4128 |

- 每条路线每种策略 24 局。前 8 组用于筛选参数。排除它们后，常规通关从 80/80 降至 73/80，漏看从 78/80 降至 70/80。其中最后 8 组为新增种子，新版常规 35/40，漏看 32/40。DPS 包含败局，首领追击时间、贴身输出机会和提前阵亡都会影响结果。
- 新版漏看 159/775 次，94 局至少一次。相对常规失误，10 局由胜转负，4 局由负转胜，95 局同胜、11 局同败。工程和近战也有偶然获益，混搭无胜负变化。相同种子和施放序号共享判定。自动走位对照无法推算真人通关率。
- 看第一次漏看的对应技能，按预警帧、命中时间和护甲前伤害推断，常规组受击 22/94，漏看组 35/94。十字地裂 1/20 → 11/20，熔印 15/45 → 9/45，自动移动有时能直接离开熔印。种子 3067 的阿金只有 12 生命、6 护甲，两组均被首爆击杀。图形重放验证了红色警告。种子 12345 的旺财常规 16.5 秒通关，漏看冲锋后 4.4 秒阵亡。
- 同 24 个混搭种子，第 4 波结束时已成型的数量为旧版 13、新版默认 16、新版允许选副系 24。平均成型波次依次为 4.29、3.96、3.17，P90 为 5、5、4。允许选副系的 24 组里实际点选 18 组，常规与漏看均通关 22/24，平均 DPS 为 4208 和 4289。漏看 DPS 波动系数从新版默认 24.7% 降至 20.5%，旧版为 20.2%。
- 另对 218、9721、10009、49157 跑 `duel,hold`。首领即时走位 20/20，胜局中位 13.4 秒。首领站桩 0/20，阵亡中位 5.3 秒。

### 远程、工程与漏看预警复测（历史版本 `33b5450`）

本组使用上面种子列表的前 16 个。

基线 `ec7c4bf` 与本轮各 160 局。旧版沿用原游戏代码，复制本轮的 `tests/playthrough.gd`、`tests/reaction_input.gd` 以使用相同输入。两版各用上述 16 个种子跑五条路线、两种走位。320 局全部进入首领战，版本内 160 对的 `WAVE`、`BUILD`、`ENTRY` 逐项一致。跨版本允许战斗和购买结果随伤害改变。

阿金的伤害加成从 25% 调为 10%，保留 50% 射程加成。七把使用远程伤害的武器，属性倍率调为原来的 90%，基础伤害不动。铆钉枪各阶工程倍率由统一 65% 调为 65%、65%、75%、85%。前四个种子另试过全阶 85%，混搭常规失误组击杀时间中位数为 20.70 秒，只改高阶为 17.15 秒。试验局不纳入下表。

表内均为旧版 → 本轮。DPS 含败局。P25 取含端点线性插值的下四分位数，CV 为总体标准差除以均值，较低表示相对波动较小。

| 路线 | 常规失误通关 | 常规平均 DPS | 叠加漏看通关 | 漏看平均 DPS | 漏看 P25 | 漏看 CV |
| --- | --- | --- | --- | --- | --- | --- |
| 近战 | 16/16 → 16/16 | 3640 → 3640 | 16/16 → 16/16 | 3753 → 3753 | 2837 → 2837 | 24.4% → 24.4% |
| 远程 | 16/16 → 15/16 | 4488 → 3701 | 16/16 → 16/16 | 4472 → 3686 | 4067 → 2920 | 15.3% → 22.3% |
| 元素 | 16/16 → 16/16 | 3765 → 3765 | 16/16 → 16/16 | 3675 → 3675 | 2915 → 2915 | 27.6% → 27.6% |
| 工程 | 16/16 → 16/16 | 3783 → 4134 | 16/16 → 16/16 | 3623 → 4020 | 2902 → 3483 | 27.3% → 23.2% |
| 近战＋工程 | 16/16 → 16/16 | 3673 → 3812 | 16/16 → 16/16 | 3742 → 3746 | 3393 → 3336 | 14.7% → 18.5% |

- 漏看组各路线最高均值相对最低均值的优势从 23.4% 缩至 9.4%。工程升至第一，远程场均受击 2.94 次，其他四条路线为 4.81 至 5.12 次。工程在常规失误组的 P25 从 2880 提至 3483，CV 从 28.6% 降至 25.6%。混搭和远程在漏看组的相对波动有所增加。
- 排除调参的前四个种子后，余下 12 组漏看策略中远程平均 DPS 从 4315 降至 3440，工程从 3599 提至 4020，工程 P25 从 2803 提至 3483，CV 从 29.2% 降至 25.3%。两版两种策略在这 12 组均全胜。
- 新版漏看组 80 局中 70 局至少漏看一次，共漏看 139/627 次。相同种子与技能序号共享判定，去重为 34/155。与常规失误组相比，漏看后 26 局受击增加、23 局减少、31 局持平。未漏看的 10 局在两种操作下的时长、最大位移、受击、生命和操作统计相同。
- 种子 9721 的阿金以 12 点生命入场，常规失误组受击三次，11.5 秒阵亡。漏看组忽略了开场的熔印、冲锋和环震预警，受击一次，12.6 秒击杀。两局图形重放与无窗口的逐波、装备、入场、预警、技能、受击和结算日志一致。漏看可能改变路径而恰巧避开技能。策略胜率接近满分，不能据此推断真人胜率或漏看有益。

#### 固定装备复算

取旧版 `slip` 的 80 条 `BUILD`，每条补充唯一字符串 `id`（例如 `ranged-218`），组成 JSON 数组。用相同的 `tests/fixed_gear.gd` 在两版各算一次，先隔离武器系数变化。快照已包含人物被动。新版再用一份只将阿金的 `stats["3"]` 减 15 的副本，加入角色改动。

```sh
godot --headless --script res://tests/fixed_gear.gd -- /path/to/gear.json
godot --headless --script res://tests/fixed_gear.gd -- /path/to/ranger.json
```

`FIXED.dps` 按单目标计算，霰弹只中一粒，`dps_max` 按三粒全中，不含弹跳补伤、追击与落空。远程平均理论 DPS 从 5871 降到 5497，计入角色调整后为 5030。工程从 5880 提至 6081，16 套中有 13 套携带铆钉枪。工程理论 CV 由 15.3% 升至 15.6%。实战低位改善还受到走位和掉落的影响，未装备高阶铆钉枪的组合没有直接增强。

### 反应与失误复测（历史版本 `ec7c4bf`）

复现这组记录时将上述命令中的种子改为 `218 9741 12345 9721 5371 8093 14257 19331 27109 36277 48163 65537`，在循环和 `--modes` 两处改用 `duel`、`hold`、`react`、`slip`、`stress`。

留在首领熔印内时，八次脉冲的原始伤害依次为 3、6、12、24、30、30、30、30。第八次结算后仍满热才续燃，每 0.6 秒继续结算 30 点。闪避、无敌和护甲照常生效，出圈立即熄灭续燃。硬直最后 0.4 秒显示金色撤步提示，结束后 0.25 秒内首领不造成贴身伤害。其他敌人和地面技能不受影响。

两系各配两把武器的伤害加成从 12 调为 50 个百分点，与现有伤害加成相加。三系只算一次。扳手 T3、T4 的基础伤害由 19、28 调至 23、36，铆钉枪由 18、26 调至 22、34。低阶基础伤害、攻击间隔与属性系数不变。

默认难度，12 个种子，5 条路线。本轮 300 局，旧版 `1375007` 对照 120 局。复跑旧版时把本轮 `tests/playthrough.gd` 与 `tests/reaction_input.gd` 放进旧版的 `tests/`，仅跑 `react` 和 `slip`。所有对局均进入第 20 波，版本内同流派、同种子的各走位策略通过了前 19 波与入场状态核对。游戏版本之间允许装备和掉落不同。

| 流派 | 逐帧走位 | 仅延迟 | 常规失误 | 慢反应压力 | 站桩 | 常规失误平均 DPS | 常规失误胜局中位秒 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 近战 | 12/12 | 12/12 | 12/12 | 10/12 | 0/12 | 4508 → 4547 | 13.10 → 13.10 |
| 远程 | 12/12 | 12/12 | 12/12 | 11/12 | 0/12 | 5002 → 5007 | 13.00 → 12.95 |
| 元素 | 12/12 | 12/12 | 12/12 | 11/12 | 0/12 | 3676 → 3708 | 17.65 → 17.55 |
| 工程 | 12/12 | 12/12 | 12/12 | 11/12 | 0/12 | 3905 → 3912 | 15.00 → 15.75 |
| 近战＋工程 | 12/12 | 12/12 | 12/12 | 12/12 | 0/12 | 3172 → 3698 | 20.35 → 17.50 |
| 合计 | 60/60 | 60/60 | 60/60 | 55/60 | 0/60 | 4052 → 4174 | 14.85 → 14.90 |

最后两列为旧版 → 本轮。延迟和失误只作用于自动试玩，不影响玩家按键。

- 前四组确定混搭加成。使用常规失误策略，加成 36 时平均击杀 20.45 秒，加成 50 时为 17.93 秒。其余八组复验中，混搭胜局用时中位数由旧版 19.75 秒降至 15.40 秒。工程流在扩展组的平均 DPS 从 3974 降至 3875，高阶武器面板增强未稳定转化为实战提速。
- 仅延迟两版均通关 60/60。常规失误由 58/60 提升到 60/60，原两场败局为旺财 9741、27109。五条路线平均 DPS 的最大值与最小值之比从 1.58 降至 1.35。
- 种子 14257 的近战大黄在试调时曾站桩 13 秒击杀，满热续燃后在 7.2 秒阵亡。续燃改动后复跑全部站桩、压力组及 14257 的其余策略。其余 165 局走位记录未触发满热，沿用本轮续燃调整前的结果。图形模式复播了旺财 9741 的常规失误与大黄 14257 的站桩，受击和结算一致。
- 压力组每局平均受击 4.85 次。失败样本为近战 218、近战 9721、远程 9721、元素 9721、工程 36277。各路线共享种子，每条只有 12 个样本，脚本结果不能代替真人胜率。

### 站桩与逐帧走位（历史版本 `1375007`）

下表复测使用 218、9741、12345、9721、101、777、49333、2456、81771、35003 十个种子。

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

### 后期变化（历史版本 `1375007`）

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
