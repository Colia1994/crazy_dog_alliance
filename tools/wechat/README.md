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
