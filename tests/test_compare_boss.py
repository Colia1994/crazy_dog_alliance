"""Run with python3 -B tests/test_compare_boss.py."""

import csv
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from compare_boss import ROUTES, compare


class PairTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.logs = Path(temp.name)
        for build in ROUTES:
            for mode in ("duel", "hold"):
                self.make_log(build, mode)

    def make_log(self, build="melee", mode="hold", wave=20, entry=True, **overrides):
        character, starter = ROUTES[build]
        log = self.logs / f"final-{character}-101-{mode}-{starter}.out"
        lines = [f"WAVE {n} kills=10 hp=15.0 lv=4 money=18 hits=0 weapons=1" for n in range(1, wave)]
        won = wave == 20 and mode == "duel"
        run = dict(character=character, starter=starter, seed=101, moving=True, hunt=False, duel=True,
                   hold_final=mode == "hold", wave=wave, victory=won, hp=9 if won else 0,
                   hits_by_wave={}, encounters={}, boss_hp=0)
        if wave == 20:
            if entry:
                lines.append('ENTRY {"x":12,"y":10}')
            run["boss_hp"] = 0 if won else 8500
            run["encounters"]["20"] = dict(id="boss", defeated=won, hp=run["boss_hp"], time=16 if won else 5)
            if not won:
                run["hits_by_wave"]["20"] = 5
        run.update(overrides)
        lines.append("BUILD " + json.dumps(dict(build=build, weapons=[starter], stats={"0": 15}, items={})))
        lines.append("RUN " + json.dumps(run))
        log.write_text("\n".join(lines), encoding="utf-8")
        return log

    def rows(self):
        return compare(self.logs, "final", [101])

    def test_boss_death_and_victory(self):
        rows = self.rows()
        self.assertEqual(len(rows), 10)
        self.assertEqual(sum(r["won"] for r in rows), 5)
        self.assertEqual([r["boss_wave_hits"] for r in rows[:2]], [0, 5])
        self.assertEqual([r["seconds"] for r in rows[:2]], [16, 5])

    def test_early_loss_in_denominator(self):
        for mode in ("duel", "hold"):
            self.make_log(mode=mode, wave=18)
        for row in self.rows()[:2]:
            self.assertFalse(row["reached"] or row["won"])
            self.assertEqual(row["wave"], 18)
            self.assertIsNone(row["seconds"])
            self.assertIsNone(row["boss_wave_hits"])

    def test_missing_log_or_duplicate_seed(self):
        with self.assertRaisesRegex(ValueError, "unique"):
            compare(self.logs, "final", [101, 101])
        self.make_log().unlink()
        with self.assertRaises(FileNotFoundError):
            self.rows()

    def test_pair_divergence_and_bad_logs(self):
        for original, replacement, reason in [
            ("money=18", "money=20", "WAVE differs"),
            ('"0": 15', '"0": 17', "BUILD differs"),
            ('"x":12', '"x":6', "ENTRY differs"),
            ('ENTRY {"x":12,"y":10}', "", "ENTRY differs"),
            ("WAVE 17", "WAVE 18", "wave 17"),
            (" weapons=1", " weapons=", "wave 1"),
            ("RUN ", "SCRIPT ERROR: bad\nRUN ", "ERROR"),
            ("RUN ", "RUN {}\nRUN ", "invalid RUN"),
        ]:
            with self.subTest(original=original):
                log = self.make_log()
                log.write_text(log.read_text().replace(original, replacement))
                with self.assertRaisesRegex(ValueError, reason):
                    self.rows()

    def test_incorrect_metadata_and_unsettled_loss(self):
        for bad in (dict(seed=33), dict(hold_final=False), dict(hp=4), dict(settled=False),
                    dict(character="mage"), dict(starter="pistol"), dict(victory=True)):
            with self.subTest(bad=bad):
                self.make_log(**bad)
                with self.assertRaises(ValueError):
                    self.rows()

    def test_new_logs_need_both_entry_snapshots(self):
        for mode in ("duel", "hold"):
            self.make_log(mode=mode, entry=False, settled=True)
        with self.assertRaisesRegex(ValueError, "incomplete ENTRY"):
            self.rows()

    def test_movement_evidence(self):
        self.make_log(displacement=0.0)
        self.make_log(mode="duel", displacement=201.5)
        self.assertEqual([r["max_distance_px"] for r in self.rows()[:2]], [201.5, 0.0])
        for mode, distance in [("hold", 2.35), ("duel", 0.0)]:
            self.make_log(mode=mode, displacement=distance)
            with self.assertRaisesRegex(ValueError, "displacement"):
                self.rows()
            self.make_log(mode=mode)

    def test_old_timeout_and_csv(self):
        self.make_log(mode="duel", entry=False)
        self.make_log(entry=False, hp=2, encounters={"20": dict(id="boss", hp=8500, defeated=False, time=90)})
        report = self.logs / "pairs.csv"
        result = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("compare_boss.py")),
                                 str(self.logs), "--prefix", "final", "--seeds", "101", "--csv", str(report)],
                                check=True, text=True, capture_output=True)
        self.assertIn("melee hold 1 0 0.0% 1 5.00 - 90.00", result.stdout)
        with report.open(encoding="utf-8-sig") as file:
            rows = list(csv.DictReader(file))
        self.assertEqual(len(rows), 10)
        self.assertEqual(rows[1]["boss_hp"], "8500")


if __name__ == "__main__":
    unittest.main()
