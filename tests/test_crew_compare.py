import json
import tempfile
import unittest
from pathlib import Path

from crew_compare import DOGS, compare


class CrewCompareTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name) / "base"
        self.new = Path(tmp.name) / "new"
        for folder in (self.base, self.new):
            folder.mkdir()
            for i, dog in enumerate(DOGS):
                self.write(folder / f"{i}.txt", dog, 218, 8, 35)
                self.write(folder / f"{i}-b.txt", dog, 347, 20, 60)
        self.sample = self.new / "0.txt"

    def write(self, path, dog, seed, wave, kills, **updates):
        run = dict(character=dog, seed=seed, policy="miss", wave=wave, kills=kills,
                   starter="fist", victory=False, settled=True)
        run.update(updates)
        path.write_text('ERROR: Condition "ret != noErr" is true. Returning: ""\n'
                        'LOADOUT {"w":1,"dps":5}\nRUN ' + json.dumps(run) + '\n')

    def test_compare_by_run_keys_and_allow_weapon_change(self):
        self.write(self.sample, "well_rounded", 218, 9, 40, starter="stick")
        self.write(self.new / "0-b.txt", "well_rounded", 347, 20, 61, starter="stick", victory=True)
        self.sample.rename(self.new / "renamed.txt")
        report = compare(self.base, self.new)
        self.assertIn("共 32 对", report)
        self.assertIn("| 大黄 | fist → stick | 1/2 → 2/2 | 1/2 → 1/2 | 0/2 → 1/2 | 47.5 → 50.5 |", report)
        self.assertIn("| miss | 218, 347 | 16/32 → 17/32 |", report)

    def test_incomplete_pairs_even_if_missing_on_both_sides(self):
        self.sample.unlink()
        with self.assertRaisesRegex(ValueError, "缺失样本"):
            compare(self.base, self.new)
        (self.base / "0.txt").unlink()
        with self.assertRaisesRegex(ValueError, "缺失样本"):
            compare(self.base, self.new)

    def test_policy_mismatch(self):
        self.write(self.sample, "well_rounded", 218, 8, 35, policy="duel")
        with self.assertRaisesRegex(ValueError, "缺失样本"):
            compare(self.base, self.new)

    def test_duplicate_key(self):
        (self.new / "copy.txt").write_text(self.sample.read_text())
        with self.assertRaisesRegex(ValueError, "重复样本"):
            compare(self.base, self.new)

    def test_bad_logs(self):
        original = self.sample.read_text()
        for text in ("", "RUN {", original * 2, original + "SCRIPT ERROR: crash",
                     original.replace('"settled": true', '"settled": false')):
            with self.subTest(log=text), self.assertRaises(ValueError):
                self.sample.write_text(text)
                compare(self.base, self.new)


if __name__ == "__main__":
    unittest.main()
