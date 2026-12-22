#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
root="$PWD"
cache="$root/.wx-build"
out="$root/build/wechat"
if [[ "${1:-}" == "--release" ]]; then
  out="$root/build/wechat-release"
  if [[ ! -f "$out/project.config.json" && -z "${WX_APPID:-}" ]]; then
    echo "Set WX_APPID for the first release build" >&2
    exit 1
  fi
fi
# Preserve the test ID selected by DevTools across local rebuilds.
if [[ -z "${WX_APPID:-}" && -f "$out/project.config.json" ]]; then
  WX_APPID=$(node -p 'require(process.argv[1]).appid || ""' "$out/project.config.json")
fi
godot=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
repo=https://github.com/AnranS/godot_for_minigame
mkdir -p "$cache" build
touch build/.gdignore
if [[ ! -d "$cache/plugin/.git" ]]; then
  git init -q "$cache/plugin"
  git -C "$cache/plugin" fetch --depth 1 "$repo.git" 7167d4261b5281f75bb4c8006cb7801911e984d0
  git -C "$cache/plugin" checkout -q --detach FETCH_HEAD
fi
template="$cache/template.zip"
if [[ ! -f "$template" ]]; then
  curl -fLS --retry 2 "$repo/releases/download/template-4.6.3-stable-emsdk-4.0.3-2d-full-release-abi-1-r2/godot_minigame_template_4.6.3-stable_emsdk-4.0.3_2d-full_release_abi-1_r2.zip" -o "$template.tmp"
  mv "$template.tmp" "$template"
fi
echo "f2517248261e6bc5c8e82a81a351b80907699e1aad393ead3b00cf68b96c7a2a  $template" | shasum -a 256 -c -
stage=$(mktemp -d "$cache/game.XXXXXX")
work=$(mktemp -d "$cache/export.XXXXXX")
trap 'rm -rf "$stage" "$work"' EXIT
live="$out"
out="$work/wechat"
cp -R project.godot scripts scenes assets "$stage/"
cp tools/wechat/preset.cfg "$stage/export_presets.cfg"
cp -R "$cache/plugin/addons" "$stage/"
cp build/wx-font/{font.ttf,OFL.txt} "$stage/"
"$godot" --headless --path "$stage" --log-file "$cache/import.log" --import
printf '\n[gui]\ntheme/custom_font="res://font.ttf"\n' >> "$stage/project.godot"
"$godot" --headless --path "$stage" --log-file "$cache/export.log" --script "$root/tools/wechat/export.gd" -- "$template" "$out" "${WX_APPID:-touristappid}"
cp build/wx-font/OFL.txt "$out/"
cp tools/wechat/wordmark.png "$out/images/logo.png"
cp tools/wechat/rooftop.jpg "$out/images/rooftop.jpg"
node tools/wechat/splash.cjs "$out/js/loader.js"
node --input-type=module --check < "$out/js/loader.js"
node tools/wechat/splash.test.cjs "$out/js/loader.js"
cp "$cache/plugin/LICENSE" "$out/ADAPTER_LICENSE.txt"
unzip -p "$template" GODOT_COPYRIGHT.txt > "$out/GODOT_COPYRIGHT.txt"
node tools/wechat/webgl.cjs "$out/adapter.js"
node tools/wechat/screen.test.cjs "$out/adapter.js"
node tools/wechat/audio.cjs "$out/adapter.js"
node --input-type=module --check < "$out/adapter.js"
python3 tools/wechat/verify.py "$out"
node --check "$out/game.js"
du -sh "$out"

# DevTools edits its own settings. Keep those out of the exporter-owned directory.
mkdir -p "$live"
rsync -a --exclude='project*.config.json' --exclude='.godot-mini-game-export.json' "$out/" "$live/"
for config in project.config.json project.private.config.json; do
  if [[ ! -f "$live/$config" ]]; then cp "$out/$config" "$live/"; fi
done
if [[ -n "${WX_APPID:-}" ]]; then
  node - "$live/project.config.json" "$WX_APPID" <<'JS'
const fs = require('node:fs');
const [file, appid] = process.argv.slice(2);
const local = require('node:path').join(require('node:path').dirname(file), 'project.private.config.json');
for (const target of [file, local]) {
  const config = require(target);
  if (config.appid === appid) continue;
  config.appid = appid;
  if (target === file) config.isGameTourist = false;
  fs.writeFileSync(target, JSON.stringify(config, null, 2));
}
JS
fi
python3 tools/wechat/verify.py "$live"
