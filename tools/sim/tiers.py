"""升一档多赢几成：同一套底子、同一个位置，只把这件从上一档换到这一档。

  py -3 -X utf8 tools/sim/tiers.py --items gutong,zhutong --days 5,8

每天用 bench 的贪心底子（12 套）和贪心对手（12 套），这件换进底子里同大小的格，每套试至多 3 个位置、
取这件在「上一档」时最合适的那个，再只升一档重打。报 薄→厚、厚→实、实→沉 三步各多赢几个百分点，
★是从哪一档起的也印出来（升过★那一步看的就是 star.tune）。
"""
import argparse
import random
import sys

import boot  # noqa: F401
import bench as B
from heavy.lab import job_score


def job_tier(job):
    genes, slot, item_id, tier, foes, day = job
    return job_score((genes[:slot] + [(item_id, tier)] + genes[slot + 1:], foes, day))


def gains(lab, item_id, day, n_bases=12, max_slots=3, seed=0):
    catalog, rng = lab.catalog, random.Random(f"t{seed}-{day}-{item_id}")
    bases = B.greedy(lab, day, 24, seed=day * 100)
    foes = B.greedy(lab, day, 12, seed=day * 100 + 5000)
    size = catalog.items[item_id]["cells"]
    picks = []
    for b in rng.sample(range(len(bases)), len(bases)):
        spots = [k for k, _, s in B.slots_of(bases[b], catalog) if s == size]
        if spots:
            picks.append((b, rng.sample(spots, min(max_slots, len(spots)))))
        if len(picks) >= n_bases:
            break
    jobs, keys = [], []
    for b, spots in picks:
        for k in spots:
            for t in range(4):
                jobs.append((list(bases[b]), k, item_id, t, foes, day))
                keys.append((b, k, t))
    got = dict(zip(keys, lab.map(job_tier, jobs)))
    out = []
    for t in range(1, 4):
        diffs = []
        for b, spots in picks:
            k = max(spots, key=lambda j: got[(b, j, t - 1)])
            diffs.append(got[(b, k, t)] - got[(b, k, t - 1)])
        out.append(round(100 * sum(diffs) / len(diffs), 1))
    return out, len(picks), len(foes)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--items", required=True)
    parser.add_argument("--days", default="5,8")
    args = parser.parse_args()
    with B.open_lab() as lab:
        for item_id in args.items.split(","):
            it = lab.catalog.items[item_id]
            star = (it.get("star") or {}).get("tier", "无")
            for day in [int(x) for x in args.days.split(",")]:
                g, n, m = gains(lab, item_id, day)
                print(f"{it['name']} 第{day}天 薄→厚 {g[0]:+.1f} 厚→实 {g[1]:+.1f} 实→沉 {g[2]:+.1f}"
                      f"（★从第 {star} 档起，0 是薄；{n} 套底子×{m} 场）", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
