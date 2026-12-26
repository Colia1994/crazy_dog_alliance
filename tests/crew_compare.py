"""Compare complete rooftop_runs.gd logs: python3 -B tests/crew_compare.py BASE CANDIDATE"""

import argparse
import json
from pathlib import Path
from statistics import median


DOGS = {
    "well_rounded": "大黄", "apprentice": "拆拆", "brawler": "坦克", "one_armed": "闪电",
    "gladiator": "豆豆", "ranger": "阿金", "hunter": "卷卷", "mage": "旺财",
    "engineer": "铁锤", "entrepreneur": "毛毛", "chunky": "黑风", "schnauzer": "胡椒",
    "xiaoxue": "小雪", "collie": "追风", "samoyed": "奶糖", "dachshund": "豆卷",
}


def read_runs(folder):
    runs = {}
    for path in sorted(folder.glob("*.txt")):
        lines = path.read_text(encoding="utf-8").splitlines()
        for line in lines:
            if "ERROR:" in line and line != 'ERROR: Condition "ret != noErr" is true. Returning: ""':
                raise ValueError(f"{path} {line}")
        results = [line[4:] for line in lines if line.startswith("RUN ")]
        if len(results) != 1:
            raise ValueError(f"{path} 需要恰好一条 RUN 记录")
        try:
            run = json.loads(results[0])
        except ValueError as exc:
            raise ValueError(f"{path} RUN 解析失败") from exc
        if not (isinstance(run, dict) and run.get("settled") is True
                and all(isinstance(run.get(k), str) and run[k].strip() for k in ("character", "policy", "starter"))
                and run["character"] in DOGS and type(run.get("seed")) is int and run["seed"] > 0
                and type(run.get("wave")) is int and 1 <= run["wave"] <= 20
                and type(run.get("victory")) is bool and (not run["victory"] or run["wave"] == 20)
                and type(run.get("kills")) is int and run["kills"] >= 0):
            raise ValueError(f"{path} 记录无效或未完成结算")
        key = run["character"], run["seed"], run["policy"]
        if key in runs:
            raise ValueError(f"{path} 重复样本 {key}")
        runs[key] = run
    if not runs:
        raise ValueError(f"{folder} 没有样本")
    return runs


def compare(base, candidate):
    old, new = read_runs(base), read_runs(candidate)
    cases = sorted({(seed, policy) for _, seed, policy in old.keys() | new.keys()})
    for dog in DOGS:
        for seed, policy in cases:
            key = dog, seed, policy
            if key not in old or key not in new:
                raise ValueError(f"{base if key not in old else candidate} 缺失样本 {key}")

    def metrics(runs):
        n = len(runs)
        counts = [sum(r["wave"] >= w for r in runs) for w in (9, 20)]
        counts.append(sum(r["victory"] for r in runs))
        return [f"{x}/{n}" for x in counts] + [f'{median(r["kills"] for r in runs):g}']

    def row(name, label, keys):
        before, after = (metrics([runs[k] for k in keys]) for runs in (old, new))
        values = [f"{a} → {b}" for a, b in zip(before, after)]
        return "| " + " | ".join([name, label] + values) + " |"

    header = "到达第 9 波 | 到达第 20 波 | 通关 | 击杀中位数 |\n|---|---|---:|---:|---:|---:|"
    lines = [f"共 {len(old)} 对自动游测，左为基线，右为候选。结果仅反映所列种子和操作策略。", "",
             "| 队员 | 起始武器 | " + header]
    for dog, name in DOGS.items():
        keys = [(dog, seed, mode) for seed, mode in cases]
        starters = [", ".join(sorted({runs[k]["starter"] for k in keys})) for runs in (old, new)]
        lines.append(row(name, " → ".join(dict.fromkeys(starters)), keys))
    lines.extend(["", "| 策略 | 种子 | " + header])
    for policy in sorted({p for _, p in cases}):
        seeds = ", ".join(str(s) for s, p in cases if p == policy)
        lines.append(row(policy, seeds, [k for k in old if k[2] == policy]))
    return "\n".join(lines)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="比较两版 16 名队员的横屏游测结果")
    parser.add_argument("base", type=Path)
    parser.add_argument("candidate", type=Path)
    args = parser.parse_args()
    try:
        print(compare(args.base, args.candidate))
    except (ValueError, OSError) as error:
        parser.error(str(error))
