# 暴走汪星人 · 微信小游戏本地测试

在仓库根目录使用 Godot 4.6.3、Python 3、Node 和微信开发者工具。首次构建需要联网获取 [Godot Mini Game](https://github.com/AnranS/godot_for_minigame) 和 Noto Sans SC。字体脚本会按项目用字裁剪，改文案后重新执行。

```sh
python3 -m venv build/font-env
build/font-env/bin/pip install fonttools==4.60.1
build/font-env/bin/python tools/wechat/font.py
bash tools/wechat/build.sh
/Applications/wechatwebdevtools.app/Contents/MacOS/cli open --project "$PWD/build/wechat"
```

CLI 未开启时可在开发者工具的「小游戏」中导入 `build/wechat`。默认使用游客标识，仅用于本地调试。指定自己的小游戏时，构建前设置环境变量 `WX_APPID`。无需 AppSecret。构建不会上传代码。

在战场上按住并拖动即可移动，松开停止。键盘仍支持 WASD。
