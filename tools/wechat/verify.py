"""Validate the exported WeChat project before opening it in DevTools."""
import json
import sys
from pathlib import Path
from zipfile import ZipFile

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "build/wechat"
config = json.loads((root / "project.config.json").read_text())
game = json.loads((root / "game.json").read_text())
assert config["compileType"] == "game" and config["appid"]
local = json.loads((root / "project.private.config.json").read_text())
assert local.get("appid", config["appid"]) == config["appid"], "AppID mismatch"
assert game["deviceOrientation"] == "landscape"
assert (root / "engine/godot.wasm.br").stat().st_size > 0
for exported, source in [("logo.png", "wordmark.png"), ("rooftop.jpg", "rooftop.jpg")]:
    assert (root / "images" / exported).read_bytes() == Path(__file__).with_name(source).read_bytes(), exported
assert "images/rooftop.jpg" in (root / "js/loader.js").read_text()
with ZipFile(root / "engine/godot.zip") as pack:
    assert pack.testzip() is None
    names = set(pack.namelist())
    # Godot includes the native boot image even when texture import is skipped.
    assert [n for n in pack.namelist() if "boot.png" in n] == ["assets/boot.png"]
    assert pack.read("assets/boot.png") == (Path(__file__).resolve().parents[2] / "assets/boot.png").read_bytes()
    for entry in ["project.binary", "font.ttf.import", "scripts/ui/movement_stick.gdc",
                  "scenes/main/main_menu.tscn.remap", "scenes/main/game.tscn.remap"]:
        assert entry in names, entry
    for clip in (Path(__file__).resolve().parents[2] / "assets/audio").glob("*.wav"):
        assert "assets/audio/" + clip.name + ".import" in names, clip.name
        assert any(n.startswith(".godot/imported/" + clip.name + "-") and n.endswith(".sample")
                   for n in names), clip.name
    for song in ["street", "rooftop", "overdrive"]:
        assert any(path.startswith(".godot/imported/" + song + ".ogg-") for path in names)
    assert not any(path.startswith(("addons/", "tests/")) for path in names)
    print("Verified landscape game, launch artwork, scenes, joystick, font, weapon sounds and music")
