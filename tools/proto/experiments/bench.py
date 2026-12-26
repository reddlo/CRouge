"""量具：同一批架子，一套插探针、一套插白板，各自摆到最合适的位置，看谁赢。

「五五开」的算法：
  1 从贪心阵容里拿掉一件，剩下的当架子（保留它的档次）。
  2 把探针插进每一个空档试一遍，用甲组对手挑出最好的位置；白板也这么挑。
  3 两套架子各打乙组对手（别的架子插白板的样子），胜率相减。零就是这一档预算值一样多。
探针用「调校系数」伸缩，量出差值过零的那个系数，单价就跟着定了。
"""
import json
import math
import random
import sys
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from experiments import ext                                     # noqa: E402
from heavy import lab, lineups as L                             # noqa: E402
from heavy.formula import load_catalog, load_items              # noqa: E402
from heavy.rules import PRICES, RULES                           # noqa: E402

PROCS = 8
HERE = Path(__file__).resolve().parent
CACHE = HERE.parent.parent.parent / ".scratch" / "sys"
DAYS = (3, 5, 7)
BLANK_SECS = {1: 5, 2: 6, 3: 8}


def init(rule_changes=None, price_changes=None, items=()):
    """每个进程各自装好：规则、价目、样品加白板加这次要用的新物品。"""
    lab.run_battle = ext.run_ext
    rules = RULES.but(**(rule_changes or {}))
    lab._CTX["rules"] = rules
    base = {it["id"]: it for it in load_items()}
    base.update({it["id"]: it for it in items})
    lab._CTX["catalog"] = load_catalog({**PRICES, **(price_changes or {})}, rules, list(base.values()))


class Bench:
    def __init__(self, rule_changes=None, price_changes=None, items=()):
        init(rule_changes, price_changes, items)
        self.rules, self.catalog = lab.ctx()
        self.pool = Pool(PROCS, init, (rule_changes, price_changes, tuple(items)))

    def __enter__(self):
        return self

    def __exit__(self, *_exc):
        self.pool.terminate()
        self.pool.join()

    def map(self, fn, jobs, chunk=None):
        jobs = list(jobs)
        return self.pool.map(fn, jobs, chunk or max(1, len(jobs) // 48))


def learn(item):
    """把临时造的探针塞进这个进程的物品表。"""
    _, catalog = lab.ctx()
    if item["id"] not in catalog.items:
        catalog.items[item["id"]] = item
    return item["id"]


def greedy(bench, day, n, seed=0):
    """贪心阵容，存盘，下次直接读。"""
    CACHE.mkdir(parents=True, exist_ok=True)
    path = CACHE / f"greedy-{day}-{seed}-{n}.json"
    if path.exists():
        return [[tuple(g) for g in s] for s in json.loads(path.read_text(encoding="utf-8"))]
    sets = bench.map(lab.job_greedy, [(seed + k, day) for k in range(n)], 1)
    path.write_text(json.dumps(sets), encoding="utf-8")
    return [[tuple(g) for g in s] for s in sets]


def shelves(bench, day, cells, n, seed=0):
    """拿掉一件同格数的，剩下的架子。返回 [(架子, 拿掉那件的档次)]。"""
    rng, out = random.Random(f"{seed}-{day}-{cells}"), []
    pool = greedy(bench, day, 160, seed)
    while len(out) < n:
        genes = pool[len(out) % len(pool)] if len(out) < len(pool) else rng.choice(pool)
        slots = [k for k, (i, _) in enumerate(genes) if bench.catalog.items[i]["cells"] == cells]
        if not slots:
            genes = rng.choice([g for g in pool if any(bench.catalog.items[i]["cells"] == cells for i, _ in g)])
            slots = [k for k, (i, _) in enumerate(genes) if bench.catalog.items[i]["cells"] == cells]
        k = rng.choice(slots)
        out.append((genes[:k] + genes[k + 1:], genes[k][1]))
    return out


def job_place(job):
    """探针在这副架子上摆哪儿最好。返回 (摆好的阵容, 甲组胜率, 各位置)。"""
    shelf, tier, item, foes, day, extra = job
    item_id = learn(item)
    best = None
    for k in range(len(shelf) + 1):
        genes = shelf[:k] + [(item_id, tier)] + shelf[k:]
        score = score_with(genes, k, extra, foes, day)
        if best is None or score >= best[1]:
            best = (genes, score, k)
    return best


def score_with(genes, slot, extra, foes, day):
    """和 lab.job_score 一样，多了给探针那件带开关。"""
    rules, catalog = lab.ctx()
    side = L.to_side(genes, day, rules, catalog)
    if extra:
        cells = [catalog.items[i]["cells"] for i, _ in genes]
        at = 1 + sum(cells[:slot])
        side["items"] = [{**p, **extra, "ctx": {**extra.get("ctx", {})}} if p["cell"] == at else p
                         for p in side["items"]]
    line, total = rules.water_line[day - 1], 0
    for k, foe in enumerate(foes):
        other = L.to_side(foe, day, rules, catalog)
        first = k % 2 == 0
        w = (ext.run_ext(side, other, line, catalog, rules) if first
             else ext.run_ext(other, side, line, catalog, rules)).winner
        total += 1 if w == (0 if first else 1) else (0.5 if w == -1 else 0)
    return total / len(foes)


def job_judge(job):
    genes, slot, item, foes, day, extra = job
    if item:
        learn(item)
    return score_with(genes, slot, extra, foes, day)


def blank(cells, secs=None):
    return {"id": f"b{cells}s{secs or BLANK_SECS[cells]}", "name": "白板", "cells": cells,
            "secs": secs or BLANK_SECS[cells], "tags": "方", "main": "白板",
            "abil": [{"on": "full", "do": [{"a": "fall", "shape": "方", "share": 100}]}]}


class Duel:
    """一把固定的尺子：架子、白板的最佳摆法、两组对手，都只算一次。"""

    def __init__(self, bench, cells, days=DAYS, n=72, panel=12, judges=24, seed=0):
        self.bench, self.cells, self.days = bench, cells, days
        ref = blank(cells)
        for b in (bench,):
            learn(ref)
        self.shelf, self.panel, self.judge, self.ref = {}, {}, {}, {}
        for day in days:
            shelf = shelves(bench, day, cells, n, seed)
            foes = greedy(bench, day, 160, seed + 5000)
            self.shelf[day], self.panel[day] = shelf, foes[:panel]
            placed = bench.map(job_place, [(s, t, ref, foes[:panel], day, None) for s, t in shelf])
            # 乙组对手一半是没见过的贪心阵容，一半是别的架子插白板
            self.judge[day] = foes[panel:panel + judges]
            self.ref[day] = (placed, bench.map(job_judge, [(g, k, ref, self.judge[day], day, None) for g, _, k in placed]))

    def gap(self, item, extra=None):
        """探针比白板多赢多少（正数是探针强），以及标准误、最佳位置落在哪段。"""
        diffs, segs = [], [0, 0, 0]
        for day in self.days:
            placed = self.bench.map(job_place, [(s, t, item, self.panel[day], day, extra) for s, t in self.shelf[day]])
            got = self.bench.map(job_judge, [(g, k, item, self.judge[day], day, extra) for g, _, k in placed])
            diffs += [a - b for a, b in zip(got, self.ref[day][1])]
            for g, _, k in placed:
                cell = 1 + sum(self.bench.catalog.items[i]["cells"] if i in self.bench.catalog.items else self.cells
                               for i, _ in g[:k])
                segs[(cell - 1 + self.cells // 2) // 3] += 1
        mean = sum(diffs) / len(diffs)
        err = math.sqrt(sum((d - mean) ** 2 for d in diffs) / len(diffs) / len(diffs))
        return mean, err, [round(100 * s / sum(segs)) for s in segs]

    def solve(self, make, guess=100, extra=None, lo=12, hi=900, steps=6):
        """make(系数) 造探针。二分找差值过零的系数，返回 (系数, 上下误差, 位置, 试过的点)。"""
        tried, x = {}, guess
        low, high = lo, hi
        for _ in range(steps):
            x = int(round(x))
            if x in tried:
                break
            tried[x] = self.gap(make(x), extra)
            if tried[x][0] > 0:
                high = x
            else:
                low = x
            if low == lo and high != hi:
                x = max(lo, high / 1.6)
            elif high == hi and low != lo:
                x = min(hi, low * 1.6)
            else:
                x = math.sqrt(low * high)
            if high / low < 1.06:
                break
        return fit(tried), tried


def fit(tried):
    """在过零点附近按 log(系数) 拉一条直线，用上所有试过的点。"""
    pts = [(math.log(x), g[0], g[1]) for x, g in tried.items()]
    near = sorted(pts, key=lambda p: abs(p[1]))[:4]
    n = len(near)
    if n < 2:
        return round(math.exp(near[0][0])), None
    mx, my = sum(p[0] for p in near) / n, sum(p[1] for p in near) / n
    sxx = sum((p[0] - mx) ** 2 for p in near)
    slope = sum((p[0] - mx) * (p[1] - my) for p in near) / sxx if sxx else 0
    if slope <= 0.01:                                   # 加量也不见涨，说明这东西不吃数字
        return None, None
    root = math.exp(mx - my / slope)
    err = sum(p[2] for p in near) / n / math.sqrt(n) / slope
    return round(root), round(100 * err)
