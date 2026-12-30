"""Summarize scripted campaigns as TSV. Two files use paired cases only."""

import argparse
import csv
import json
import sys
from collections import defaultdict
from statistics import mean


def load(path):
    games = {}
    with open(path, encoding="utf-8") as source:
        for line, row in enumerate(map(json.loads, source), 1):
            key = row["stage"], row["strategy"], row["seed"]
            if key in games:
                raise ValueError(f"{path}:{line} duplicate case {key}")
            games[key] = row
    if len({(r["lab"], r["game"]) for r in games.values()}) != 1:
        raise ValueError(f"{path} is empty or mixes rules / policy revisions")
    if len(games) != (len({k[0] for k in games}) * len({k[1] for k in games})
                      * len({k[2] for k in games})):
        raise ValueError(f"{path} has an incomplete stage × strategy × seed grid")
    return games


def avg(values):
    values = list(values)
    return round(mean(values), 3) if values else ""


def summarize(rows):
    wins = [r["nights"] for r in rows if r["stars"]]
    return {
        "runs": len(rows),
        "won": len(wins),
        "clean": sum(r["stars"] > 0 and r["leaks"] == 0 for r in rows),
        "three": sum(r["stars"] == 3 for r in rows),
        "leaked_first": sum(r["nights"][0]["leaks"] > 0 for r in rows),
        "reached_last": sum(len(r["nights"]) == r["night_count"] for r in rows),
        "stars": avg(r["stars"] for r in rows),
        # The same winning runs contribute to both ends of the comparison.
        "p90_first": avg(n[0]["p90"] for n in wins),
        "p90_last": avg(n[-1]["p90"] for n in wins),
        "spent_ready": avg(sum(w["spent_guns"] for w in n[:-1]) +
                           sum(a["cost"] for a in n[-1]["orders"]
                               if not a["tick"] and a["kind"] != "farm") for n in wins),
        "farm_net_ready": avg(sum(w["farm_tick"] + w["farm_dawn"] - w["spent_farm"]
                                  for w in n[:-1]) - n[-1]["spent_farm"] for n in wins),
        "maxed_ready": avg(n[-1]["maxed_ready"] for n in wins),
        "gold_ready": avg(n[-1]["gold_ready"] for n in wins),
        "last_income": avg(n[-1]["bounties"] + n[-1]["farm_tick"] for n in wins),
        "gold_end": avg(n[-1]["gold_end"] for n in wins),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline")
    parser.add_argument("candidate", nargs="?")
    parser.add_argument("--by", choices=("strategy", "stage", "both", "all"), default="strategy")
    parser.add_argument("--strategies", type=lambda s: s.split(","))
    parser.add_argument("--levels", type=lambda s: list(map(int, s.split(","))))
    args = parser.parse_args()
    files = [load(p) for p in (args.baseline, args.candidate) if p]
    if len({next(iter(data.values()))["lab"] for data in files}) > 1:
        parser.error("use the same balance_lab.gd revision on both builds")
    common = set.intersection(*(set(data) for data in files))
    groups = defaultdict(list)
    for key in sorted(common):
        level, strategy, _ = key
        if args.levels and level not in args.levels or args.strategies and strategy not in args.strategies:
            continue
        group = {"strategy": strategy, "stage": str(level), "both": f"{level}/{strategy}", "all": "all"}
        groups[group[args.by]].append(key)
    if not groups:
        parser.error("no matching cases")
    writer = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    writer.writerow(["group", "build", *summarize([])])
    for group, keys in groups.items():
        for tag, data in zip(("base", "new"), files):
            writer.writerow([group, tag, *summarize([data[k] for k in keys]).values()])
    print(f"{sum(map(len, groups.values()))} selected per build from "
          f"{' / '.join(str(len(data)) for data in files)} scripted runs", file=sys.stderr)


if __name__ == "__main__":
    main()
