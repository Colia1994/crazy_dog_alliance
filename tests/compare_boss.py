"""Compare matched boss policies. Optional idle runs stand still from wave 1 and are independent.

python3 tests/compare_boss.py /tmp/logs --prefix final --seeds 12345,9721,101 --csv /tmp/pairs.csv
python3 tests/compare_boss.py /tmp/logs --prefix final --seeds 12345,9721,101 --modes react,slip,miss
python3 tests/compare_boss.py /tmp/logs --prefix target --build hybrid --seeds 218 --modes slip,miss
python3 tests/compare_boss.py /tmp/logs --prefix roof --pairings --seeds 218 --modes miss
python3 tests/compare_boss.py /tmp/logs --prefix roof --pairings --seeds 218 --modes idle,duel,miss,hold
For --pairings save rooftop_runs.gd stdout as PREFIX-BUILD-SEED-MODE.out.
"""

import argparse
import csv
import json
import math
import re
from pathlib import Path
from statistics import mean, median, pstdev, quantiles


ROUTES = {
    "melee": ("well_rounded", "twin_fang"),
    "ranged": ("ranger", "pistol"),
    "element": ("mage", "frost_bell"),
    "engineering": ("engineer", "tesla_coil"),
    "hybrid": ("well_rounded", "wrench"),
}
RECRUITS = {
    "melee": ("xiaoxue", "snow_claw"),
    "ranged": ("collie", "fetch_disc"),
    "element": ("samoyed", "snowball"),
    "engineering": ("dachshund", "spring_bone"),
}
# 同一只大黄，六种双系和一个纯元素对照。三种路线用爪击起手，文件名需包含路线。
PAIRINGS = {
    "hybrid": ("well_rounded", "fist"),
    "melee+ranged": ("well_rounded", "fist"),
    "melee+element": ("well_rounded", "fist"),
    "ranged+engineering": ("well_rounded", "pistol"),
    "ranged+element": ("well_rounded", "laser_gun"),
    "element+engineering": ("well_rounded", "laser_gun"),
    "element": ("well_rounded", "laser_gun"),
}
MODES = ("duel", "hold")
REACTION_MODES = ("react", "slip", "stress", "miss")
ALL_MODES = MODES + REACTION_MODES + ("idle",)
CUE_KINDS = ("seal", "dash", "ring", "cross", "echo")
WAVE = re.compile(r"(\d+) kills=\d+ hp=\S+ lv=\d+ money=\d+ hits=\d+ weapons=\d+")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def finite_number(value):
    return type(value) in (int, float) and math.isfinite(value)


def idle_evidence(run, gear, entry):
    require(run.get("settled") is True and run.get("policy") == "idle", "unsettled or mislabeled idle RUN")
    require(run.get("reaction", {}) == {}, "unexpected idle reaction")
    require(type(run["wave"]) is int and type(run["seed"]) is int and finite_number(run["hp"])
            and run["hp"] >= 0, "invalid idle RUN")
    # Idle has no matched shop history, so validate the actual loadout independently.
    weapons, counts = gear["weapons"], gear.get("counts")
    require(isinstance(weapons, list) and all(isinstance(w, str) and re.fullmatch(r"[^:\s]+:T[1-4]", w)
                                              for w in weapons)
            and any(w.partition(":")[0] == run["starter"] for w in weapons)
            and isinstance(counts, list) and len(counts) == 4
            and all(type(n) is int and n >= 0 for n in counts) and sum(counts) == len(weapons)
            and isinstance(gear["stats"], dict) and all(finite_number(x) for x in gear["stats"].values())
            and all(k and type(n) is int and n > 0 for k, n in gear["items"].items()), "invalid idle BUILD")
    readings = run.get("idle_by_wave")
    require(isinstance(readings, dict) and set(readings) == {str(i) for i in range(1, run["wave"] + 1)},
            "incomplete idle_by_wave")
    for wave, sample in readings.items():
        require(isinstance(sample, dict) and type(sample.get("samples")) is int and sample["samples"] > 0
                and all(finite_number(sample.get(k)) for k in ("start_x", "start_y", "max_px"))
                and 0 <= sample["max_px"] <= 0.01, f"invalid idle displacement on wave {wave}")
    boss = readings.get("20")
    if boss:
        require(all(finite_number(entry.get(k)) and abs(entry[k] - boss["start_" + k]) <= 0.01
                    for k in ("x", "y")), "idle origin disagrees with ENTRY")
    require(finite_number(run.get("displacement")) and run["displacement"] == (boss["max_px"] if boss else 0),
            "idle boss displacement mismatch")
    return max(s["max_px"] for s in readings.values())


def reaction_stats(run, mode, reached):
    # Legacy duel/hold logs predate policy and reaction counters.
    delayed = mode in REACTION_MODES
    if delayed or "policy" in run:
        require(run.get("policy") == mode, "policy mismatch")
    if delayed:
        require(run.get("settled") is True, "unsettled reaction run")
    stats = run.get("reaction", {})
    require(isinstance(stats, dict), "invalid reaction")
    active = delayed and reached
    if not stats and not active:
        return None, None, None
    decisions, errors, delay = (stats.get(key) for key in ("decisions", "errors", "delay_frames"))
    require(all(type(n) is int and n >= 0 for n in (decisions, errors, delay)), "invalid reaction counters")
    require(errors <= decisions and (mode in ("slip", "stress", "miss") or errors == 0), "unexpected input errors")
    if active:
        lo, hi = (27, 35) if mode == "stress" else (14, 22)
        require(decisions > 0 and lo * decisions <= delay <= hi * decisions, "missing or invalid delayed input")
    else:
        require(decisions == delay == 0, "unexpected delayed input")
    return decisions, errors, delay


def boss_totals(totals, loss):
    damage, attacks, healed = totals.get("damage"), totals.get("attacks"), totals.get("healed")
    require(type(healed) in (int, float) and math.isfinite(healed) and healed >= 0, "invalid boss healing")
    require(isinstance(damage, dict) and all(k and type(v) in (int, float) and math.isfinite(v) and v >= 0
                                             for k, v in damage.items()), "invalid boss damage")
    require(isinstance(attacks, dict) and all(k and type(v) is int and v > 0 for k, v in attacks.items()),
            "invalid boss attacks")
    # playthrough reports ceil(remaining_hp). A fractional hit can exceed that loss by less than one.
    require(-0.0001 <= sum(damage.values()) - loss < 1.0001, "boss damage total mismatch")
    return {"boss_healed": healed, "boss_attacks": sum(attacks.values()),
            "damage_by_source": json.dumps(damage, sort_keys=True, ensure_ascii=False)}


def read_log(path, build, seed, mode, routes=ROUTES):
    idle = mode == "idle"
    waves, records = [], {}
    seen = dict.fromkeys(CUE_KINDS, 0)
    missed = 0
    for line in path.read_text(encoding="utf-8").splitlines():
        require(not re.search(r"\b(ERROR|WARNING)\b", line), line)
        tag, _, data = line.partition(" ")
        if tag == "WAVE":
            match = WAVE.fullmatch(data)
            require(match and int(match[1]) == len(waves) + 1, f"missing or incomplete wave {len(waves) + 1}")
            waves.append(line)
        if tag == "CUE":
            require(mode == "miss" and "ENTRY" in records and "RUN" not in records, "unexpected CUE")
            cue = json.loads(data)
            require(isinstance(cue, dict) and cue.get("kind") in CUE_KINDS, "invalid CUE kind")
            kind = cue["kind"]
            seen[kind] += 1
            require(type(cue.get("index")) is int and cue["index"] == seen[kind], "invalid CUE index")
            require(type(cue.get("missed")) is bool, "invalid CUE missed flag")
            missed += cue["missed"]
        if tag in ("ENTRY", "BUILD", "RUN", "BOSS_TOTALS"):
            require(tag not in records, f"duplicate {tag}")
            records[tag] = json.loads(data)
            require(isinstance(records[tag], dict) and records[tag], f"invalid {tag}")

    gear, run = records["BUILD"], records["RUN"]
    require(gear["build"] == build and gear["weapons"] and gear["stats"]
            and isinstance(gear["items"], dict), "missing or wrong build")
    require((run["character"], run["starter"]) == routes[build] and run["seed"] == seed,
            "character, starter or seed mismatch")
    require(run["duel"] is (not idle) and run["moving"] is (not idle) and run["hunt"] is False
            and run["hold_final"] is (mode == "hold"), "movement mismatch")
    wave, won, hp = run["wave"], run["victory"], run["hp"]
    require(1 <= wave <= 20 and len(waves) == wave - 1, "incorrect completed wave count")
    if idle:
        idle_max_px = idle_evidence(run, gear, records.get("ENTRY", {}))
    else:
        require("idle_by_wave" not in run, "unexpected idle evidence")
    for key in ("four_after", "mixed_after", "picked_after"):
        if key in gear:
            require(type(gear[key]) is int and 0 <= gear[key] <= len(waves), f"invalid {key}")
    if gear.get("mixed_after"):
        require(0 < gear.get("four_after", 0) <= gear["mixed_after"], "mixed_after requires four_after first")
    require(run.get("settled", True) is True and isinstance(won, bool), "unsettled RUN")
    boss = run["encounters"].get("20")
    reached = wave == 20
    decisions, errors, delay = reaction_stats(run, mode, reached)
    cues = sum(seen.values())
    stats = run.get("reaction", {})
    if mode == "miss" and reached:
        require(cues > 0 and "cues" in stats and "missed" in stats, "missing CUE evidence")
    for key, count in (("cues", cues), ("missed", missed)):
        actual = stats.get(key, 0)
        require(type(actual) is int and actual == count, f"CUE {key} mismatch")
    require(reached == (boss is not None), "boss encounter mismatch")
    if reached:
        require(boss["id"] == "boss" and boss["defeated"] is won
                and boss["hp"] == run["boss_hp"] >= 0 and (boss["hp"] == 0) == won,
                "boss result mismatch")
        require(math.isfinite(boss["time"]) and boss["time"] > 0, "invalid boss time")
    else:
        require(not won and "ENTRY" not in records, "boss result before wave 20")
    # Old logs lack settled. A truncated run can print RUN without an actual loss.
    timed_out = reached and boss["time"] >= 89.9
    require(hp > 0 if won else hp == 0 or timed_out, "no death, victory or timeout")
    distance = run.get("displacement")
    if reached and "settled" in run:
        # Current builds log an actual fight snapshot. Two missing snapshots are not a match.
        fields = {"x", "y", "hp", "boss_x", "boss_y", "boss_hp", "money", "level", "rng"}
        require(fields <= records.get("ENTRY", {}).keys(), "incomplete ENTRY")
        require(distance is not None, "missing displacement")
    if reached and distance is not None:
        require(math.isfinite(distance) and distance >= 0, "invalid displacement")
        require((distance <= 0.01) == (mode in ("hold", "idle")), "actual displacement disagrees with policy")
    entry = records.get("ENTRY", {})
    dps = None
    if "boss_hp" in entry:
        initial = entry["boss_hp"]
        require(math.isfinite(initial) and initial > 0 and initial >= boss["hp"], "invalid boss starting HP")
        dps = (initial - boss["hp"]) / boss["time"]
    hits = run["hits_by_wave"].get("20", 0)
    require(hits >= 0 and (reached or hits == 0), "invalid wave 20 hits")
    if "boss_guard" in run:
        require(type(run["boss_guard"]) is bool, "invalid boss_guard flag")
        require(reached or not run["boss_guard"], "boss_guard before wave 20")
    row = dict(build=build, seed=seed, mode=mode, character=run["character"], starter=run["starter"],
               wave=wave, won=won, reached=reached, player_hp=hp,
               boss_hp=boss["hp"] if reached else None, seconds=boss["time"] if reached else None,
               boss_wave_hits=hits if reached else None, start_hp=entry.get("hp"),
               boss_start_hp=entry.get("boss_hp"), max_distance_px=distance if reached else None,
               boss_dps=dps, decisions=decisions, errors=errors, delay_frames=delay,
               cues=cues if mode == "miss" else None, missed=missed if mode == "miss" else None,
               four_after=gear.get("four_after"), mixed_after=gear.get("mixed_after"),
               picked_after=gear.get("picked_after"), boss_guard=run.get("boss_guard"))
    row.update(boss_healed=None, boss_attacks=None, damage_by_source=None)
    if idle:
        row["idle_max_px"] = idle_max_px
    if routes == PAIRINGS:
        require(reached == ("BOSS_TOTALS" in records), "missing or premature BOSS_TOTALS")
    if "BOSS_TOTALS" in records:
        require(reached and dps is not None, "BOSS_TOTALS without boss entry")
        row.update(boss_totals(records["BOSS_TOTALS"], entry["boss_hp"] - boss["hp"]))
    return row, {"WAVE": waves, "BUILD": gear, "ENTRY": records.get("ENTRY")}


def compare(directory, prefix, seeds, modes=MODES, build_filter=None, routes=ROUTES):
    require(build_filter is None or build_filter in routes, "unknown build")
    require(seeds and min(seeds) > 0 and len(set(seeds)) == len(seeds), "expected unique positive seeds")
    require(modes and len(set(modes)) == len(modes) and set(modes) <= set(ALL_MODES),
            "expected unique modes from " + ",".join(ALL_MODES))
    rows = []
    for build, (character, starter) in routes.items():
        if build_filter is not None and build != build_filter:
            continue
        for seed in seeds:
            reference = None
            for mode in modes:
                name = (f"{prefix}-{build}-{seed}-{mode}.out" if routes == PAIRINGS
                        else f"{prefix}-{character}-{seed}-{mode}-{starter}.out")
                path = directory / name
                try:
                    row, state = read_log(path, build, seed, mode, routes)
                except (KeyError, ValueError, AttributeError, TypeError) as exc:
                    raise ValueError(f"{path}: {exc}") from exc
                if "idle" in modes:
                    row.setdefault("idle_max_px", None)
                if mode != "idle":
                    if reference is None:
                        reference, baseline = mode, state
                    else:
                        for tag, value in state.items():
                            require(value == baseline[tag], f"{path}: {tag} differs from {reference}")
                rows.append(row)
    return rows


def summarize(rows):
    def avg(values):
        return f"{mean(values):.2f}" if values else "-"

    print("路线 走位 场次 通关 通关率 到达首领 首领波平均受击 胜局平均秒数 首领波败局平均秒数 "
          "首领平均DPS(含败局) DPS下四分位P25 DPS变异系数CV 漏看/预警 保命触发/首领记录")
    modes = dict.fromkeys(r["mode"] for r in rows)
    for build in dict.fromkeys(r["build"] for r in rows):
        for mode in modes:
            group = [r for r in rows if r["build"] == build and r["mode"] == mode]
            if not group:
                continue
            reached = [r for r in group if r["reached"]]
            wins = [r["seconds"] for r in reached if r["won"]]
            losses = [r["seconds"] for r in reached if not r["won"]]
            dps = [r["boss_dps"] for r in reached if r["boss_dps"] is not None]
            p25 = f"{quantiles(dps, n=4, method='inclusive')[0]:.2f}" if len(dps) > 1 else avg(dps)
            cv = f"{pstdev(dps) / mean(dps):.2%}" if any(dps) else "-"
            cues = "-"
            if mode == "miss":
                cues = f"{sum(r['missed'] for r in group)}/{sum(r['cues'] for r in group)}"
            guards = [r["boss_guard"] for r in reached if r.get("boss_guard") is not None]
            print(build, mode, len(group), len(wins), f"{len(wins)/len(group):.1%}", len(reached),
                  avg([r["boss_wave_hits"] for r in reached]), avg(wins), avg(losses),
                  avg(dps), p25, cv, cues, f"{sum(guards)}/{len(guards)}" if guards else "-")

    # Only matched policies share one shop history. Report idle formations separately.
    for build in dict.fromkeys(r["build"] for r in rows if r["build"] == "hybrid" or "+" in r["build"]):
        for idle in (False, True):
            mixed = {r["seed"]: r["mixed_after"] for r in rows if r["build"] == build
                     and (r["mode"] == "idle") == idle and r.get("mixed_after") is not None}
            if not mixed:
                continue
            formed = [wave for wave in mixed.values() if wave > 0]
            mid = f"{median(formed):.2f}" if formed else "-"
            p90 = f"{quantiles(formed, n=10, method='inclusive')[-1]:.2f}" if len(formed) > 1 else avg(formed)
            print(build, "站桩混搭种子" if idle else "混搭种子", len(mixed), "成型", len(formed),
                  "未成型", len(mixed) - len(formed), "成型波次中位数", mid, "P90", p90)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--prefix", required=True)
    parser.add_argument("--build", choices=sorted(ROUTES.keys() | PAIRINGS.keys()), help="only compare this build (default: all)")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--recruits", action="store_true", help="use the four unlockable dogs and their signature weapons")
    group.add_argument("--pairings", action="store_true", help="six paired builds and a pure elemental control")
    parser.add_argument("--seeds", required=True)
    parser.add_argument("--modes", default=",".join(MODES), help="comma-separated subset of " + ",".join(ALL_MODES))
    parser.add_argument("--csv", type=Path)
    args = parser.parse_args()
    try:
        routes = PAIRINGS if args.pairings else (RECRUITS if args.recruits else ROUTES)
        rows = compare(args.directory, args.prefix, [int(n) for n in args.seeds.split(",")],
                       args.modes.split(","), build_filter=args.build, routes=routes)
        if args.csv:
            with args.csv.open("w", encoding="utf-8-sig", newline="") as file:
                writer = csv.DictWriter(file, fieldnames=rows[0].keys())
                writer.writeheader()
                writer.writerows(rows)
        summarize(rows)
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
