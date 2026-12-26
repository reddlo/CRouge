"""边际量准一点：两批贪心底子（各 24 套、全用上）×各 12 场对手，合起来算（误差约是普通量法的一半）。

  py -3 -X utf8 tools/sim/precise.py --days 3,5,8 [--items a,b] [--skip a,b]

普通量法（sim.py run marginal）每件每天只抽 12 套底子，单天误差 ±6～8，整池 324 件里光靠运气就有几十件越过 ±12。
结果写回 out/marginal（盖掉这几件原来的），tune.py line 照常读。
"""
import argparse
import sys

import boot  # noqa: F401
import bench as B
from heavy import lineups as L

SEEDS = (None, 7700)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--days", default="3,5,8")
    parser.add_argument("--items", default="")
    parser.add_argument("--skip", default="")
    args = parser.parse_args()
    skip = set(filter(None, args.skip.split(",")))
    with B.open_lab() as lab:
        ids = [i for i in (args.items.split(",") if args.items else L.pool_ids(lab.catalog)) if i not in skip]
        store = B.load("marginal") or {}
        for day in [int(x) for x in args.days.split(",")]:
            got = {}
            for k, bs in enumerate(SEEDS):
                part = B.marginal_day(lab, day, ids, n_bases=24, per_item=24, seed=k, base_seed=None if bs is None else bs + day)
                for i, rows in part.items():
                    got.setdefault(i, []).extend(rows)
            for i, rows in got.items():
                store.setdefault(i, {})[str(day)] = rows
            B.save("marginal", store)
    return 0


if __name__ == "__main__":
    sys.exit(main())
