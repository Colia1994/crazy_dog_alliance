# 暴走汪星人 · 微信小游戏本地测试

在仓库根目录使用 Godot 4.6.3、Python 3、Node 和微信开发者工具。首次构建需要联网获取 [Godot Mini Game](https://github.com/AnranS/godot_for_minigame) 和 Noto Sans SC。字体脚本会按项目用字裁剪，改文案后重新执行。

```sh
python3 -m venv build/font-env
build/font-env/bin/pip install fonttools==4.60.1
build/font-env/bin/python tools/wechat/font.py
bash tools/wechat/build.sh
/Applications/wechatwebdevtools.app/Contents/MacOS/cli open --project "$PWD/build/wechat"
```

CLI 未开启时可在开发者工具的「小游戏」中导入 `build/wechat`。首次导入时将游客占位标识切换为「测试号」，选择「不使用云服务」。后续构建复用本地配置中的 AppID。指定自己的小游戏时，构建前设置环境变量 `WX_APPID`。无需 AppSecret。构建不会上传代码。

在战场上按住并拖动即可移动，松开停止。键盘仍支持 WASD。

微信包使用裁剪后的 Noto Sans SC Medium。常规设备画布短边目标为 960 像素，性能等级 1～10 的设备保留 720，像素总量上限为 2160 × 960。触摸和安全区仍按逻辑坐标计算。构建脚本会测试画布、旋转和触摸，实际机型帧率还需在微信内确认。

可在后台直接验证导出包的字体、战斗提示和主人空投结算及道具追击，不需要打开游戏窗口。

```sh
for test in phone_layout encounter_ui snack_trees owner_parcels item_strikes; do
  godot --headless --fixed-fps 60 --main-pack "$PWD/build/wechat-release/engine/godot.zip" --script "$PWD/tests/$test.gd" || exit 1
done
```

正式账号用 `bash tools/wechat/build.sh --release` 更新 `build/wechat-release`，首次需指定 WX_APPID。静态场地性能对照使用 `Godot --resolution 1280x720 --script res://tests/floor_cost.gd`，需要图形窗口。

### 离线复测微信包

在项目根目录用 Node 运行，每次跑一个进程。本机验证版本为 Node 25.8。默认读取 `build/wechat`，可用 `--pack` 指定绝对路径或相对仓库根目录的微信导出目录。只运行可信本地包，脚本会执行包内的 Godot JS 和 WebAssembly。

```sh
node --single-threaded tools/wechat/bench.cjs --role mixed
node --single-threaded tools/wechat/bench.cjs --role gunner --trace
node --single-threaded tools/wechat/bench.cjs --pack build/wechat-release --role pellet --trace
node --single-threaded tools/wechat/bench.cjs --role element --seed 1422502
node --single-threaded tools/wechat/bench.cjs --role fireclaw --seed 1422502
node --single-threaded tools/wechat/bench.cjs --role element --cadence 30
node --single-threaded tools/wechat/bench.cjs --wave 19 --seed 12345 --cadence 120
```

- 不传种子时，`frame_cost` 在第 19 波固定负载下跑 720 步。近战＋工程用 `mixed`，纯元素用 `element`，霰弹用 `pellet`，远程＋元素用 `gunner`，雪球溅射减速用 `snow`，元素＋工程用 `gadget`。默认统计预热后的 600 帧，加 `--trace` 只核对轨迹。
- `--role` 配合 1 至 9 位正整数种子时，`round_cost` 用 `miss` 操作策略从选角玩到结算，最多 20 波。查看 `ROUND_COST` 的各波分段耗时和 `RUN` 的波次、胜负。提前战败也会正常结算。
  - `ROUND_CHEST` 单独记录首个小宝箱首次可见的帧间隔。用 `wave` 找到对应波次的 `WAVE_END`，`index` 是该阶段按时间顺序从 0 起算的帧序号，`reveal_us` 是这帧的墙钟间隔（微秒），包含同帧其他工作。整局未开小宝箱时输出 `{}`。
  - 纯元素可以用大黄 `element`、卷卷 `juanjuan`、旺财 `mage` 和奶糖 `snow`。
  - 大黄的六种混搭对应近战工程 `mixed`、近战远程 `sling`、近战元素 `fireclaw`、远程工程 `tools`、远程元素 `gunner` 和元素工程 `gadget`。
  - 近战工程换扳手起手用 `reverse`。远程元素可以改用大黄的网球枪 `gunStart`、奶糖的奶油雪球 `samoyedMix` 和阿金的网球枪 `rangerMix`。
- 用 `--cadence` 分别指定 30、60、120 Hz，固定物理步为 60 Hz，按物理步输入，不计时。选 `--role` 时不传种子，`STEPS` 输出 720 步轨迹。选 `--wave 9` 或 `--wave 19` 时需指定种子并省略 `--role`，`WAVE_CLOCK` 输出自然刷怪到清场的轨迹和结算。两种方式都不能同时加 `--trace`。

每次 `--cadence` 运行只校验当前一档的步数、显示帧数（允许相差一帧）、轨迹摘要及计数。跨档复测时保持包、流派或波次与种子一致，对照 `CADENCE` 行的 `path` 和结算。摘要不同时可逐项对照 `history` 定位首个差异。

脚本通过内存中的临时启动配置加载仓库测试，不改导出包。两版均显式指定 `--display-driver headless --audio-driver Dummy`。曾在当前 Web 引擎接收某些测试参数组合时复现首个物理步前的对象槽错误。角色、种子等用例参数改由内存文件 `/tests/options.json` 传给测试脚本，启动后逐项比对引擎回传值与命令行输入。

脚本核对输入文件摘要、测试结果和进程退出码。已知的 WorkerThreadPool 清理错误只在测试结束后单独告警。固定 60 Hz 用于模拟，耗时包含 Node 调度和测试操作，未运行微信客户端、图形和音频设备，不能当作真机帧率。
