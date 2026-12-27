"""Compare natural waves 9 and 19 at three rendering rates. Run from the game root."""
import argparse
import hashlib
import itertools
import json
import os
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]


def run(pack, wave, hz, seed):
    with tempfile.TemporaryDirectory() as home:
        trace = Path(home) / "wave.json"
        cmd = ["godot", "--headless", "--fixed-fps", str(hz), "--quit-after", "9000",
               "--path", str(ROOT), "--log-file", str(Path(home) / "wave.log")]
        if pack:
            cmd += ["--main-pack", str(pack)]
        cmd += ["--script", str(ROOT / "tests/wave_clock.gd"), "--", str(wave), str(trace), str(seed)]
        result = subprocess.run(cmd, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                env={**os.environ, "HOME": home}, timeout=90)
        lines = result.stdout.splitlines()
        # macOS headless reports the missing system CA even for this offline test.
        errors = [line for i, line in enumerate(lines) if ("ERROR" in line or "WARNING" in line)
                  and not (line == 'ERROR: Condition "ret != noErr" is true. Returning: ""'
                           and i + 1 < len(lines) and "get_system_ca_certificates (" in lines[i + 1])]
        if result.returncode or errors or not trace.exists():
            raise RuntimeError((wave, hz, result.returncode, errors[:4] or lines[-4:]))
        data = json.loads(trace.read_text())
    summary = data["result"]
    steps = len(data["history"])
    if (summary["wave"] != wave or steps != summary["steps"]
            or abs(data["renders"] - hz * steps / 60) > 1):
        raise RuntimeError((wave, hz, steps, data["renders"], summary))
    # Include the entire path in cross-build comparisons, even when the final state converges.
    digest = hashlib.sha256(json.dumps(data["history"]).encode()).hexdigest()
    print(f"{hz} Hz", dict(summary, seed=seed, path=digest), flush=True)
    return data["history"], summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pack", type=Path, help="Use an exported engine/godot.zip")
    parser.add_argument("--seed", type=int, nargs="+", default=[12345], help="One or more game seeds")
    args = parser.parse_args()
    if any(seed < 1 or seed > 999999999 for seed in args.seed):
        parser.error("seeds must be positive and at most nine digits")
    failures = []
    for seed, wave in itertools.product(args.seed, (9, 19)):
        expected, result = run(args.pack, wave, 60, seed)
        for hz in (30, 120):
            actual, summary = run(args.pack, wave, hz, seed)
            if actual != expected:
                first = next((i for i, pair in enumerate(zip(expected, actual), 1)
                              if pair[0] != pair[1]), min(len(expected), len(actual)) + 1)
                failures.append(f"seed {seed} wave {wave} at {hz} Hz diverged at physics step {first}")
            if summary != result:
                failures.append(f"seed {seed} wave {wave} at {hz} Hz changed the final result")
    if failures:
        raise SystemExit("\n".join(failures))


if __name__ == "__main__":
    main()
