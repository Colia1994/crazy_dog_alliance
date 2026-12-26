"""Run with python3 -B tests/test_compare_boss.py."""

import csv
import io
import json
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

from compare_boss import PAIRINGS, RECRUITS, ROUTES, compare, summarize


class PairTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.logs = Path(temp.name)
        for build in ROUTES:
            for mode in ("duel", "hold"):
                self.make_log(build, mode)

    def make_log(self, build="melee", mode="hold", wave=20, entry=True, modern=False, cues=(),
                 milestones=None, routes=ROUTES, **overrides):
        character, starter = routes[build]
        log = self.logs / f"final-{character}-101-{mode}-{starter}.out"
        lines = [f"WAVE {n} kills=10 hp=15.0 lv=4 money=18 hits=0 weapons=1" for n in range(1, wave)]
        won = wave == 20 and mode in ("duel", "react")
        run = dict(character=character, starter=starter, seed=101, moving=True, hunt=False, duel=True,
                   hold_final=mode == "hold", wave=wave, victory=won, hp=9 if won else 0,
                   hits_by_wave={}, encounters={}, boss_hp=0)
        if modern:
            active = wave == 20 and mode in ("react", "slip", "miss")
            run.update(settled=True, policy=mode, displacement=200 if wave == 20 and mode != "hold" else 0,
                       reaction=dict(decisions=40 if active else 0, errors=int(active and mode == "slip"),
                                     delay_frames=640 if active else 0))
            if mode == "miss":
                run["reaction"].update(cues=len(cues), missed=sum(c.get("missed") is True for c in cues))
        if wave == 20:
            if entry and modern:
                lines.append("ENTRY " + json.dumps(dict(x=12, y=10, hp=15, boss_x=100, boss_y=50,
                                                        boss_hp=10000, money=18, level=4, rng="19")))
            elif entry:
                lines.append('ENTRY {"x":12,"y":10}')
            run["boss_hp"] = 0 if won else 8500
            run["encounters"]["20"] = dict(id="boss", defeated=won, hp=run["boss_hp"], time=16 if won else 5)
            if not won:
                run["hits_by_wave"]["20"] = 5
        run.update(overrides)
        lines.extend("CUE " + json.dumps(c) for c in cues)
        gear = dict(build=build, weapons=[starter], stats={"0": 15}, items={})
        gear.update(milestones or {})
        lines.append("BUILD " + json.dumps(gear))
        lines.append("RUN " + json.dumps(run))
        log.write_text("\n".join(lines), encoding="utf-8")
        return log

    def rows(self):
        return compare(self.logs, "final", [101])

    def test_all_pairings_have_their_own_log_and_measured_totals(self):
        for build in PAIRINGS:
            for mode in ("duel", "hold"):
                path = self.make_log(build, mode, modern=True, routes=PAIRINGS)
                path = path.rename(self.logs / f"roof-{build}-101-{mode}.out")
                loss = 10000 if mode == "duel" else 1500.8
                totals = {"damage": {"ember_flask": 10, "laser_gun": loss - 10},
                          "attacks": {"laser_gun": 7}, "healed": 4.5}
                with path.open("a") as file:
                    print("\nBOSS_TOTALS", json.dumps(totals), file=file)
        rows = compare(self.logs, "roof", [101], routes=PAIRINGS)
        self.assertEqual(len(rows), 14)
        self.assertEqual(len(set(r["build"] for r in rows)), 7)
        self.assertEqual((rows[1]["boss_healed"], rows[1]["boss_attacks"]), (4.5, 7))
        self.assertEqual(json.loads(rows[1]["damage_by_source"])["laser_gun"], 1490.8)
        result = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("compare_boss.py")),
                                 str(self.logs), "--prefix", "roof", "--seeds", "101", "--pairings",
                                 "--build", "ranged+element"], check=True, text=True, capture_output=True)
        self.assertIn("ranged+element hold 1 0", result.stdout)

    def test_reject_missing_and_invalid_splits_but_allow_early_defeat(self):
        def paired():
            return compare(self.logs, "roof", [101], ["hold"], build_filter="hybrid", routes=PAIRINGS)
        path = self.make_log("hybrid", wave=8, modern=True, routes=PAIRINGS)
        target = self.logs / "roof-hybrid-101-hold.out"
        path.rename(target)
        self.assertIsNone(paired()[0]["boss_healed"])
        path = self.make_log("hybrid", modern=True, routes=PAIRINGS)
        base = path.read_text()
        for invalid in [None, {"healed": -1}, {"damage": {"a": 1499.5}}, {"damage": {"a": 1600}},
                        {"attacks": {"a": True}}, {"damage": {"a": float("nan")}}]:
            data = dict(damage={"a": 1500}, attacks={"a": 3}, healed=7)
            if invalid:
                data.update(invalid)
            target.write_text(base + ("\nBOSS_TOTALS " + json.dumps(data) + "\n" if invalid else ""))
            with self.subTest(invalid=invalid), self.assertRaisesRegex(ValueError, "BOSS_TOTALS|boss (healing|attacks|damage)"):
                paired()

    def test_boss_death_and_victory(self):
        rows = self.rows()
        self.assertEqual(len(rows), 10)
        self.assertEqual(sum(r["won"] for r in rows), 5)
        self.assertEqual([r["boss_wave_hits"] for r in rows[:2]], [0, 5])
        self.assertEqual([r["seconds"] for r in rows[:2]], [16, 5])

    def test_recruits_require_their_own_dog_and_weapon(self):
        for build in RECRUITS:
            for mode in ("duel", "hold"):
                self.make_log(build, mode, routes=RECRUITS)
        rows = compare(self.logs, "final", [101], routes=RECRUITS)
        self.assertEqual(len(rows), 8)
        self.assertEqual({(r["character"], r["starter"]) for r in rows}, set(RECRUITS.values()))
        self.make_log("melee", "hold", routes=RECRUITS, starter="fist")
        with self.assertRaisesRegex(ValueError, "starter"):
            compare(self.logs, "final", [101], routes=RECRUITS)
        with self.assertRaisesRegex(ValueError, "unknown build"):
            compare(self.logs, "final", [101], build_filter="hybrid", routes=RECRUITS)

    def test_early_loss_in_denominator(self):
        for mode in ("duel", "hold"):
            self.make_log(mode=mode, wave=18)
        for row in self.rows()[:2]:
            self.assertFalse(row["reached"] or row["won"])
            self.assertEqual(row["wave"], 18)
            self.assertIsNone(row["seconds"])
            self.assertIsNone(row["boss_wave_hits"])

    def test_boss_guard_counts_only_known_boss_runs(self):
        rows = []
        for options in ({}, dict(boss_guard=True), dict(boss_guard=False), dict(boss_guard=False, wave=18)):
            self.make_log(**options)
            rows.append(compare(self.logs, "final", [101], ["hold"], build_filter="melee")[0])
        self.assertEqual([row["boss_guard"] for row in rows], [None, True, False, False])
        with redirect_stdout(io.StringIO()) as output:
            summarize(rows)
        self.assertIn("保命触发/首领记录", output.getvalue())
        self.assertTrue(output.getvalue().strip().endswith(" 1/2"))

    def test_invalid_boss_guard(self):
        for flag in (None, 0, 1, "true"):
            with self.subTest(flag=flag):
                self.make_log(boss_guard=flag)
                with self.assertRaisesRegex(ValueError, "invalid boss_guard"):
                    self.rows()
        self.make_log(wave=18, boss_guard=True)
        with self.assertRaisesRegex(ValueError, "boss_guard before"):
            self.rows()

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
        self.assertEqual(rows[1]["boss_dps"], "")
        self.assertEqual((rows[1]["four_after"], rows[1]["mixed_after"]), ("", ""))
        self.assertEqual(rows[1]["picked_after"], "")
        self.assertNotIn("混搭种子", result.stdout)

    def test_hybrid_only_cli(self):
        folder = self.logs / "hybrid"
        folder.mkdir()
        for mode in ("duel", "hold"):
            log = self.make_log("hybrid", mode, milestones=dict(four_after=3, mixed_after=5, picked_after=2))
            log.rename(folder / log.name)
        report = folder / "target.csv"
        result = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("compare_boss.py")),
                                 str(folder), "--prefix", "final", "--seeds", "101",
                                 "--build", "hybrid", "--csv", str(report)],
                                check=True, text=True, capture_output=True)
        self.assertIn("混搭种子 1 成型 1 未成型 0 成型波次中位数 5.00 P90 5.00", result.stdout)
        self.assertNotIn("melee", result.stdout)
        with report.open(encoding="utf-8-sig") as file:
            rows = list(csv.DictReader(file))
        self.assertEqual([(r["build"], r["picked_after"]) for r in rows], [("hybrid", "2")] * 2)

    def test_build_filter_and_pick_wave(self):
        with self.assertRaisesRegex(ValueError, "unknown build"):
            compare(self.logs, "final", [101], build_filter="typo")
        for wave in (0, 5, 6, True, -1):
            self.make_log("hybrid", "duel", wave=6, milestones=dict(picked_after=wave))
            if wave in (0, 5):
                rows = compare(self.logs, "final", [101], ["duel"], build_filter="hybrid")
                self.assertEqual([r["picked_after"] for r in rows], [wave])
            else:
                with self.assertRaisesRegex(ValueError, "picked_after"):
                    compare(self.logs, "final", [101], ["duel"], build_filter="hybrid")

    def test_shop_milestones(self):
        for mode in ("duel", "hold"):
            self.make_log("hybrid", mode, wave=6, milestones=dict(four_after=3, mixed_after=0))
        rows = self.rows()
        with redirect_stdout(io.StringIO()) as output:
            summarize(rows)
        self.assertIn("混搭种子 1 成型 0 未成型 1 成型波次中位数 - P90 -", output.getvalue())
        for mode in ("duel", "hold"):
            self.make_log("hybrid", mode, wave=6, milestones=dict(four_after=5, mixed_after=5))
        rows = self.rows()
        self.assertEqual((rows[-1]["four_after"], rows[-1]["mixed_after"]), (5, 5))
        with redirect_stdout(io.StringIO()) as output:
            summarize(rows)
        self.assertIn("混搭种子 1 成型 1 未成型 0 成型波次中位数 5.00 P90 5.00", output.getvalue())

    def test_hybrid_summary_counts_seeds_not_modes(self):
        rows = []
        for seed, wave in enumerate((3, 8, 0, None), start=101):
            for row in self.rows():
                row["seed"] = seed
                row["mixed_after"] = wave if row["build"] == "hybrid" else 0
                rows.append(row)
        with redirect_stdout(io.StringIO()) as output:
            summarize(rows)
        self.assertIn("混搭种子 3 成型 2 未成型 1 成型波次中位数 5.50 P90 7.50", output.getvalue())

    def test_invalid_shop_milestones(self):
        for four, mixed in [(0, 1), (4, 3), (3, 6), (6, 0), (3, -1), (-1, 0),
                            (True, 1), (1, False), (2.0, 3), (2, "4"), (None, 0), (2, None)]:
            with self.subTest(four=four, mixed=mixed):
                self.make_log("hybrid", "duel", wave=6, milestones=dict(four_after=four, mixed_after=mixed))
                with self.assertRaisesRegex(ValueError, "_after"):
                    self.rows()

    def test_modes_order_and_single_policy(self):
        modes = ("slip", "hold", "react", "duel")
        for build in ROUTES:
            for mode in modes:
                self.make_log(build, mode, modern=True)
        rows = compare(self.logs, "final", [101], modes)
        self.assertEqual(len(rows), 20)
        self.assertEqual([r["boss_dps"] for r in rows[:4]], [300, 300, 625, 625])
        self.assertEqual(len(compare(self.logs, "final", [101], ["slip"])), 5)
        log = self.make_log(mode="react", modern=True)
        log.write_text(log.read_text().replace('"rng": "19"', '"rng": "21"'))
        with self.assertRaisesRegex(ValueError, "ENTRY differs from slip"):
            compare(self.logs, "final", [101], ("slip", "react"))
        for invalid in ((), ("react", "react"), ("typo",)):
            with self.assertRaisesRegex(ValueError, "unique modes"):
                compare(self.logs, "final", [101], invalid)

    def test_reaction_evidence(self):
        for build in ROUTES:
            self.make_log(build, "react", modern=True)
        for bad in (dict(policy="duel"), dict(policy=None), dict(reaction={}), dict(settled=False),
                    dict(reaction=dict(decisions=1, errors=1, delay_frames=16)),
                    dict(reaction=dict(decisions=1, errors=0, delay_frames=0)),
                    dict(reaction=dict(decisions=0, errors=0, delay_frames=0)),
                    dict(reaction=dict(decisions=True, errors=0, delay_frames=16))):
            with self.subTest(bad=bad):
                self.make_log(mode="react", modern=True, **bad)
                with self.assertRaises(ValueError):
                    compare(self.logs, "final", [101], ["react"])
        self.make_log(mode="slip", modern=True, reaction=dict(decisions=2, errors=3, delay_frames=30))
        with self.assertRaisesRegex(ValueError, "input errors"):
            compare(self.logs, "final", [101], ["slip"])
        self.make_log(mode="duel", policy="react")
        with self.assertRaisesRegex(ValueError, "policy mismatch"):
            self.rows()

    def test_reaction_before_wave_20(self):
        for build in ROUTES:
            self.make_log(build, "slip", wave=18, modern=True)
        row = compare(self.logs, "final", [101], ["slip"])[0]
        self.assertFalse(row["won"])
        self.assertIsNone(row["boss_dps"])
        self.make_log(mode="slip", wave=18, modern=True, reaction=dict(decisions=1, errors=0, delay_frames=14))
        with self.assertRaisesRegex(ValueError, "unexpected delayed"):
            compare(self.logs, "final", [101], ["slip"])

    def test_stress_delay(self):
        for build in ROUTES:
            self.make_log(build, "stress", modern=True, reaction=dict(decisions=2, errors=1, delay_frames=60))
        self.assertEqual(len(compare(self.logs, "final", [101], ["stress"])), 5)
        self.make_log(mode="stress", modern=True, reaction=dict(decisions=2, errors=1, delay_frames=36))
        with self.assertRaisesRegex(ValueError, "invalid delayed input"):
            compare(self.logs, "final", [101], ["stress"])

    def test_miss_counters_and_csv(self):
        cues = [dict(kind="seal", index=1, missed=False, seconds=0.5),
                dict(kind="dash", index=1, missed=True), dict(kind="seal", index=2, missed=False)]
        for build in ROUTES:
            self.make_log(build, "slip", modern=True)
            self.make_log(build, "miss", modern=True, cues=cues)
        self.make_log("ranged", "slip", modern=True, boss_guard=False)
        self.make_log("ranged", "miss", modern=True, cues=cues[:1], boss_guard=True)
        report = self.logs / "miss.csv"
        result = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("compare_boss.py")),
                                 str(self.logs), "--prefix", "final", "--seeds", "101",
                                 "--modes", "slip,miss", "--csv", str(report)],
                                check=True, text=True, capture_output=True)
        self.assertIn("melee miss 1 0 0.0% 1 5.00 - 5.00 300.00 300.00 0.00% 1/3", result.stdout)
        with report.open(encoding="utf-8-sig") as file:
            rows = list(csv.DictReader(file))
        self.assertEqual([(r["cues"], r["missed"]) for r in rows[:4]], [("", ""), ("3", "1"), ("", ""), ("1", "0")])
        self.assertEqual([r["boss_guard"] for r in rows[:4]], ["", "", "False", "True"])

    def test_invalid_cue_evidence(self):
        cue = dict(kind="cross", index=1, missed=True)
        stats = dict(decisions=40, delay_frames=640, errors=1, cues=1, missed=1)
        for events, counters in [
            ([], dict(stats, cues=0, missed=0)), ([cue, cue], dict(stats, cues=2, missed=2)),
            ([dict(cue, kind="typo")], stats), ([dict(cue, index=True)], stats),
            ([dict(cue, index=2)], stats), ([dict(cue, missed=1)], stats),
            ([cue], dict(stats, cues=2)), ([cue], dict(stats, missed=0)),
            ([cue], dict(stats, missed=True)), ([cue], dict(stats, cues=1.0)),
        ]:
            with self.subTest(events=events, counters=counters):
                self.make_log(mode="miss", modern=True, cues=events, reaction=counters)
                with self.assertRaisesRegex(ValueError, "CUE"):
                    compare(self.logs, "final", [101], ["miss"])
        self.make_log(mode="slip", modern=True, cues=[cue])
        with self.assertRaisesRegex(ValueError, "unexpected CUE"):
            compare(self.logs, "final", [101], ["slip"])

    def test_miss_before_boss(self):
        for build in ROUTES:
            self.make_log(build, "miss", modern=True, wave=12, reaction={})
        rows = compare(self.logs, "final", [101], ["miss"])
        self.assertTrue(all(row["cues"] == row["missed"] == 0 for row in rows))
        with redirect_stdout(io.StringIO()) as output:
            summarize(rows)
        self.assertIn("melee miss 1 0 0.0% 0 - - - - - - 0/0", output.getvalue())

    def test_dps_spread_includes_defeats(self):
        rows = []
        for build in ROUTES:
            for won, dps in [(False, 100), (True, 300)]:
                rows.append(dict(build=build, mode="miss", won=won, reached=True, seconds=10,
                                 boss_wave_hits=2, boss_dps=dps, cues=4, missed=int(not won)))
        with redirect_stdout(io.StringIO()) as output:
            summarize(rows)
        self.assertIn("melee miss 2 1 50.0% 2 2.00 10.00 10.00 200.00 150.00 50.00% 1/8", output.getvalue())

    def test_reaction_csv(self):
        for build in ROUTES:
            for mode in ("react", "slip"):
                milestones = dict(four_after=4, mixed_after=6 if build == "hybrid" else 0)
                self.make_log(build, mode, modern=True, milestones=milestones)
        report = self.logs / "reactions.csv"
        result = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("compare_boss.py")),
                                 str(self.logs), "--prefix", "final", "--seeds", "101",
                                 "--modes", "react,slip", "--csv", str(report)],
                                check=True, text=True, capture_output=True)
        self.assertIn("melee slip 1 0 0.0% 1 5.00 - 5.00 300.00", result.stdout)
        with report.open(encoding="utf-8-sig") as file:
            rows = list(csv.DictReader(file))
        self.assertEqual(len(rows), 10)
        self.assertEqual([rows[1][key] for key in ("decisions", "errors", "delay_frames")], ["40", "1", "640"])
        self.assertEqual((rows[0]["four_after"], rows[0]["mixed_after"]), ("4", "0"))
        self.assertEqual((rows[-1]["four_after"], rows[-1]["mixed_after"]), ("4", "6"))


if __name__ == "__main__":
    unittest.main()
