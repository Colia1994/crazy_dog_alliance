"""Replay 720 identical physics inputs at three rendering rates. Run from the game root."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
STEPS = 720


def run(home, pack, role, hz):
    cmd = ["godot", "--headless", "--fixed-fps", str(hz), "--quit-after", "1800",
           "--log-file", str(home / "cadence.log"), "--path", str(ROOT)]
    if pack:
        cmd += ["--main-pack", str(pack)]
    cmd += ["--script", str(ROOT / "tests/frame_cost.gd"), "--",
            "phone", "high-damage", "followup", role, "cadence"]
    result = subprocess.run(cmd, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            env={**os.environ, "HOME": str(home)}, timeout=90)
    lines = result.stdout.splitlines()
    # macOS headless reports the missing system CA even for this offline test.
    errors = [line for i, line in enumerate(lines) if ("ERROR" in line or "WARNING" in line)
              and not (line == 'ERROR: Condition "ret != noErr" is true. Returning: ""'
                       and i + 1 < len(lines) and "get_system_ca_certificates (" in lines[i + 1])]
    records = [json.loads(line[6:]) for line in lines if line.startswith("STEPS ")]
    summaries = [line for line in lines if line.startswith("TRACE ")]
    if result.returncode or errors or len(records) != 1 or len(summaries) != 1:
        raise RuntimeError((role, hz, result.returncode, errors, summaries))
    data = records[0]
    if (len(data["history"]) != STEPS or data["physics"] != STEPS
            or abs(data["render"] - hz * STEPS / 60) > 1):
        raise RuntimeError((role, hz, data["physics"], data["render"]))
    print(role, hz, summaries[0], flush=True)
    return data["history"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pack", type=Path, help="Use an exported engine/godot.zip")
    args = parser.parse_args()
    failures = []
    with tempfile.TemporaryDirectory() as folder:
        for role in ("mixed", "element", "pellet", "gunner", "snow", "gadget"):
            expected = run(Path(folder), args.pack, role, 60)
            for hz in (30, 120):
                actual = run(Path(folder), args.pack, role, hz)
                differences = [i for i in range(STEPS) if expected[i] != actual[i]]
                if differences:
                    failures.append(f"{role} {hz} Hz diverged at step {differences[0]} ({len(differences)} steps)")
    if failures:
        raise SystemExit("\n".join(failures))


if __name__ == "__main__":
    main()
