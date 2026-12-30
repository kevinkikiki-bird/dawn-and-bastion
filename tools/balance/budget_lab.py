"""Reproduce level 201 layouts with a local Godot 4.3 executable (Python 3.9+)."""
import argparse
import itertools
import json
import os
from pathlib import Path
import random
import subprocess
import tempfile
from collections import Counter

# Fixtures match the 330-gold challenge. The simulator always pays the live
# price and checks for drift, including after full refunds and redeployment.
PRICE = dict(zip(".abcfghmno", [0, 45, 100, 185, 70, 135, 230, 75, 150, 260]))
BUDGET = 330
GROUPS = ("arrows", "center", "center3", "mixed")
EXAMPLES = (
    ("...cg...",),                         # 4 arrow III, 5 frost II
    ("..amc...",),
    ("a.a.ca..",),
    ("...cg...", "...cg...", "...agn.."),  # keep frost, replace arrow on day 3
    ("...cg...", "...cg...", "..mmga.."),
    ("..nmaa..", "..aaac..", "..mamg.."),
    ("aaaaaaa.",),
)


def price(layout):
    return sum(PRICE[c] for c in layout)


def near_budget(symbols, width):
    for cells in itertools.product(symbols, repeat=width):
        if 0 <= BUDGET - price(cells) < PRICE["a"]:
            yield "".join(cells)


def mixed():
    """Biased towards cheap pieces, distinct layouts in deterministic order."""
    rng = random.Random(201)
    pool = set()
    while len(pool) < 480:
        pads = list(range(8))
        rng.shuffle(pads)
        layout = ["."] * 8
        remaining = BUDGET
        for pad in pads:
            choices = [c for c in "aaaffmmbbgnc" if PRICE[c] <= remaining]
            if not choices:
                break
            layout[pad] = rng.choice(choices)
            remaining -= PRICE[layout[pad]]
        if set(layout) & set("fghmno") and set(layout) & set("abc"):
            pool.add("".join(layout))
    return sorted(pool)


def cases(group):
    if group == "quick":
        yield from EXAMPLES
    elif group == "arrows":
        for layout in near_budget(".abc", 8):
            yield (layout,)
    elif group == "mixed":
        for layout in mixed():
            yield (layout,)
    else:
        for center in near_budget(PRICE, 4):
            layout = ".." + center + ".."
            yield (layout,) if group == "center" else ("aaaaaaa.", "aaaaaaa.", layout)


def validate(rows, tests):
    if len(rows) != len(tests):
        raise ValueError(f"expected {len(tests)} cases, received {len(rows)}")
    for row, spec in zip(rows, tests):
        if row["spec"] != spec or not row["waves"]:
            raise ValueError(f"missing or mismatched result for {spec}")
        for i, wave in enumerate(row["waves"]):
            layouts = spec["layouts"]
            if wave["cost"] != price(layouts[i % len(layouts)]):
                raise ValueError("201 prices changed, update PRICE and rerun")
        if row["stars"] not in range(4) or (row["core"] > 0) != (row["stars"] > 0):
            raise ValueError(f"invalid outcome for {spec}")


def run(args, tests):
    with tempfile.TemporaryDirectory(prefix="budget201-") as tmp:
        root = Path(tmp)
        inputs, outputs = root / "cases.jsonl", root / "games.jsonl"
        inputs.write_text("".join(json.dumps(test) + "\n" for test in tests), encoding="utf-8")
        command = [args.godot, "--headless", "--path", str(args.project.resolve()),
                   "--log-file", str(root / "engine.log"), "-s",
                   str(Path(__file__).resolve().with_suffix(".gd")),
                   "--", str(inputs), str(outputs)]
        subprocess.run(command, check=True)
        data = outputs.read_bytes()
        rows = [json.loads(line) for line in data.splitlines()]
        validate(rows, tests)
        if args.out:
            args.out.write_bytes(data)
        return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--project", type=Path, default=Path("godot"))
    parser.add_argument("--suite", choices=("quick", "full", *GROUPS), default="quick")
    parser.add_argument("--out", type=Path, help="optional JSONL output file, overwritten on success")
    args = parser.parse_args()
    if args.out and args.out.suffix != ".jsonl":
        parser.error("--out must end with .jsonl")
    if not (args.project / "project.godot").is_file():
        parser.error("use --project to specify the imported Godot project")
    groups = GROUPS if args.suite == "full" else (args.suite,)
    tests = [{"group": group, "layouts": list(layouts), "retain": group == "quick"}
             for group in groups for layouts in cases(group)]
    rows = run(args, tests)
    print("group\truns\twon\t0_star\t1_star\t2_star\t3_star")
    for group in groups:
        outcomes = Counter(r["stars"] for r in rows if r["spec"]["group"] == group)
        total = sum(outcomes.values())
        print(group, total, total - outcomes[0], *(outcomes[i] for i in range(4)), sep="\t")
    if args.suite == "quick":
        for row in rows:
            print("/".join(row["spec"]["layouts"]), row["stars"], [w["remain"] for w in row["waves"]])
    print(f"{len(tests)} runs, {len({tuple(t['layouts']) for t in tests})} distinct layout sequences")


if __name__ == "__main__":
    main()
