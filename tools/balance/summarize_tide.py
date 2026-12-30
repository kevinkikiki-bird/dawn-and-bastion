"""Check the 203 ledger and summarize each policy against its own paired seeds."""
import argparse
import csv
import sys
from collections import defaultdict
from statistics import median

from summarize import avg, load


def check(run):
    nights = run["nights"]
    if (run["stage"] != 203 or run["stars"] or not nights
            or run["cleared_nights"] != len(nights) - int(not run["censored"])
            or run["censored"] != (run["core"] > 0)
            or run["censored"] and len(nights) != run["night_count"]):
        return False
    gold = nights[0]["purse"]
    cost = 0
    for index, n in enumerate(nights, 1):
        orders = n["orders"]
        pulses = [o for o in orders if o["kind"] == "overload"]
        if (n["night"] != index or n["purse"] != gold or len(pulses) > 1
                or n["spent_overload"] != len(pulses) * run["overload_price"]
                or sum(o["cost"] for o in pulses) != n["spent_overload"]
                or any(o["tick"] <= 0 or o["tick"] > n["ticks"] for o in pulses)
                or n["pulse_shots"] > sum(n["shots"].values())
                or not pulses and n["pulse_shots"]):
            return False
        gold += n["gift"]
        if gold - sum(o["cost"] for o in orders if not o["tick"]) != n["gold_ready"]:
            return False
        paid = n["spent_guns"] + n["spent_farm"] + n["spent_overload"]
        gold += n["bounties"] + n["farm_tick"] + n["farm_dawn"] + n["dawn_other"] - paid
        if gold != n["gold_end"] or paid != sum(o["cost"] for o in orders):
            return False
        cost += n["spent_overload"]
    return gold == run["gold"] and cost == run["spent_overload"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path")
    args = parser.parse_args()
    data = load(args.path)
    groups = defaultdict(list)
    for key, run in data.items():
        if not check(run):
            parser.error(f"invalid 203 result or ledger for {key}")
        groups[run["strategy"]].append(run)
    writer = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    writer.writerow("strategy runs capped mean median min max cleared_4 cleared_15 cleared_18 users pulses spent_avg gold_avg gold_min gold_max better equal worse".split())
    for name, runs in groups.items():
        values = [r["cleared_nights"] for r in runs]
        gold = [r["gold"] for r in runs]
        spent = [r["spent_overload"] for r in runs]
        base = name.partition("-")[0]
        delta = [r["cleared_nights"] - data[203, base, r["seed"]]["cleared_nights"]
                 for r in runs if base != name and base in groups]
        paired = [sum(d > 0 for d in delta), delta.count(0), sum(d < 0 for d in delta)]
        writer.writerow([name, len(values), sum(r["censored"] for r in runs),
                         avg(values), median(values), min(values), max(values),
                         *(sum(x >= n for x in values) for n in (4, 15, 18)),
                         sum(x > 0 for x in spent), sum(x > 0 for x in
                             (n["spent_overload"] for r in runs for n in r["nights"])),
                         avg(spent), avg(gold), min(gold), max(gold),
                         *(paired if delta else ["", "", ""])])


if __name__ == "__main__":
    main()
