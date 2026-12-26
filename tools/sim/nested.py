"""肚里套着东西的件单独量边际：宿主肚里真的套一件小件，和同大小同档白板（肚里空）比。

  py -3 -X utf8 tools/sim/nested.py --hosts kaqiao,jiacenghu --days 3,5,8

普通的边际（bench.marginal_day）只摆不套，能往里套东西的件会量低。这里每天用同一批贪心底子和对手，
宿主换进底子里同大小的格，肚里依次试 INNERS 件随机挑的小件（同档，套不进的跳过）。
每件小件先在全部底子上取平均，报「最好那件」和「中间那件」两个数：玩家会挑合适的往里套，
最好那件偏乐观（从几件里挑最大的），中间那件偏保守。结果存 out/nested.json。
"""
import argparse
import random
import sys
from collections import defaultdict

import boot  # noqa: F401
import bench as B
from heavy import lineups as L
from heavy.engine import run_battle
from heavy.lab import ctx

INNERS = 10


def side(genes, day, inner=None, slot=None):
    rules, catalog = ctx()
    s = L.to_side(genes, day, rules, catalog)
    if inner is not None:
        s["items"][slot] = {**s["items"][slot], "inner": {"id": inner, "tier": s["items"][slot]["tier"]}}
    return s


def job_nested(job):
    """(底子, 第几件, 宿主, 小件或 None, 对手, 天) → 胜率。小件为 None 时宿主肚里空着。"""
    genes, slot, host, inner, foes, day = job
    rules, catalog = ctx()
    tier = genes[slot][1]
    me = genes[:slot] + [(host, tier)] + genes[slot + 1:]
    try:
        a = side(me, day, inner, slot)
    except ValueError:
        return None
    line = rules.water_line[day - 1]
    total = 0.0
    for k, f in enumerate(foes):
        b = L.to_side(f, day, rules, catalog)
        first = k % 2 == 0
        w = (run_battle(a, b, line, catalog, rules) if first else run_battle(b, a, line, catalog, rules)).winner
        total += 1 if w == (0 if first else 1) else (0.5 if w == -1 else 0)
    return total / len(foes)


def measure(lab, host, day, n_bases=24, per_item=12, seed=0):
    catalog, rng = lab.catalog, random.Random(f"n{seed}-{day}-{host}")
    bases = B.greedy(lab, day, n_bases, seed=day * 100)
    foes = B.greedy(lab, day, 12, seed=day * 100 + 5000)
    size = catalog.items[host]["cells"]
    small = [i for i in L.pool_ids(catalog) if catalog.items[i]["cells"] < size]
    inners = rng.sample(small, min(INNERS, len(small)))
    spots = []
    for b, g in enumerate(bases):
        ks = [k for k, _, s in B.slots_of(g, catalog) if s == size]
        if ks:
            spots.append((b, rng.choice(ks)))
    spots = rng.sample(spots, min(per_item, len(spots)))
    jobs, keys = [], []
    for b, k in spots:
        g = list(bases[b])
        jobs.append((g, k, f"blank{size}", None, foes, day))
        keys.append((b, "白板"))
        jobs.append((g, k, host, None, foes, day))
        keys.append((b, "空肚"))
        for i in inners:
            jobs.append((g, k, host, i, foes, day))
            keys.append((b, i))
    got = dict(zip(keys, lab.map(job_nested, jobs)))
    per = defaultdict(list)
    for b, _ in spots:
        for key in ["空肚"] + inners:
            v = got[(b, key)]
            if v is not None:
                per[key].append(v - got[(b, "白板")])
    avg = {k: 100 * sum(v) / len(v) for k, v in per.items() if v}
    ranked = sorted((v, k) for k, v in avg.items() if k != "空肚")
    return {"空肚": round(avg["空肚"], 1), "最好": round(ranked[-1][0], 1), "最好那件": ranked[-1][1],
            "中间": round(ranked[len(ranked) // 2][0], 1), "底子": len(spots), "每组场数": len(foes)}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--hosts", default="kaqiao,jiacenghu")
    parser.add_argument("--days", default="3,5,8")
    args = parser.parse_args()
    out = B.load("nested") or {}
    with B.open_lab() as lab:
        for host in args.hosts.split(","):
            for day in [int(x) for x in args.days.split(",")]:
                r = measure(lab, host, day)
                out.setdefault(host, {})[str(day)] = r
                inner = lab.catalog.items[r["最好那件"]]["name"]
                print(f"{lab.catalog.items[host]['name']} 第{day}天 空肚 {r['空肚']:+.1f} 套最好的（{inner}）{r['最好']:+.1f}"
                      f" 套中间的 {r['中间']:+.1f}（{r['底子']} 套底子×{r['每组场数']} 场）", flush=True)
                B.save("nested", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
