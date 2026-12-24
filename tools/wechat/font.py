"""Run with Python 3 and fonttools==4.60.1. Ship font.ttf and OFL.txt together."""

import hashlib
from pathlib import Path
import subprocess

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / "build/wx-font"
SOURCE = "https://raw.githubusercontent.com/google/fonts/main/ofl/notosanssc/"


def fetch(name, remote, digest):
    dest = BUILD / name
    if not dest.exists() or hashlib.sha256(dest.read_bytes()).hexdigest() != digest:
        subprocess.run(["curl", "-fsSL", "--retry", "3", SOURCE + remote, "-o", dest], check=True)
        if hashlib.sha256(dest.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Check upstream file and license before updating {name}")
    return dest


def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    fetch("OFL.txt", "OFL.txt", "1c05c68c34f9708415aada51f17e1b0092d2cea709bf4a94cd38114f9e73d7d9")
    path = fetch("Noto.ttf", "NotoSansSC%5Bwght%5D.ttf", "a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da")
    codepoints = set(range(32, 127))
    for folder, pattern in [("scripts", "*.gd"), ("scenes", "*.tscn")]:
        for src in (ROOT / folder).rglob(pattern):
            codepoints.update(ord(ch) for ch in src.read_text(encoding="utf8") if ord(ch) >= 127)

    font = TTFont(path, recalcTimestamp=False)
    options = subset.Options()
    # Preserve the family name for the static instance as well as the license.
    options.name_IDs += [13, 14, 16, 17]
    pack = subset.Subsetter(options=options)
    pack.populate(unicodes=codepoints)
    pack.subset(font)
    instantiateVariableFont(font, {"wght": 500}, inplace=True, updateFontNames=True)
    output = BUILD / "font.ttf"
    font.save(output)
    missing = codepoints.difference(TTFont(output).getBestCmap())
    if missing:
        raise ValueError("Missing glyphs: " + "".join(map(chr, sorted(missing))))
    print(f"{output}: {len(codepoints)} characters, {output.stat().st_size} bytes")


if __name__ == "__main__":
    main()
