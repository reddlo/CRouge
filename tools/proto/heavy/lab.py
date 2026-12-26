"""实验台：成批地打，算细则「校准记录」里要的那些数。"""
import os
import random
from multiprocessing import Pool

from . import lineups as L
from .engine import run_battle
from .formula import load_catalog, load_items
from .rules import PRICES, RULES

PROCS = min(8, os.cpu_count() or 1)
_CTX = {}


def make_context(rule_changes=None, price_changes=None, item_edits=None):
    """按需改几个常数，得到一套（规则，物品表）。"""
    rules = RULES.but(**(rule_changes or {}))
    prices = {**PRICES, **(price_changes or {})}
    items = load_items()
    if item_edits:
        items = [{**it, **item_edits.get(it["id"], {})} for it in items]
    return rules, load_catalog(prices, rules, items)


def _init(changes):
    _CTX["rules"], _CTX["catalog"] = make_context(*changes)


class Lab:
    """开着一个进程池，用完关掉。changes 见 make_context。"""

    def __init__(self, rule_changes=None, price_changes=None, item_edits=None, procs=PROCS):
        self.changes = (rule_changes, price_changes, item_edits)
        self.rules, self.catalog = make_context(*self.changes)
        self.pool = Pool(procs, _init, (self.changes,))

    def __enter__(self):
        return self

    def __exit__(self, *_exc):
        self.pool.terminate()
        self.pool.join()

    def map(self, fn, jobs, chunk=None):
        jobs = list(jobs)
        return self.pool.map(fn, jobs, chunk or max(1, len(jobs) // 64))


def ctx():
    if not _CTX:
        _init((None, None, None))
    return _CTX["rules"], _CTX["catalog"]


def fight(a, b, day, **kw):
    rules, catalog = ctx()
    line = rules.water_line[day - 1]
    return run_battle(L.to_side(a, day, rules, catalog), L.to_side(b, day, rules, catalog), line, catalog, rules, **kw)


def job_fight(job):
    """(甲, 乙, 天) → 一行摘要。"""
    a, b, day = job
    r = fight(a, b, day)
    return (r.winner, r.ticks, max(r.breaks, default=0), len(r.breaks), r.lead, r.reason)


def job_score(job):
    """(甲, [对手…], 天) → 甲的胜率（平算半场）。"""
    a, foes, day = job
    total = 0
    for k, b in enumerate(foes):
        me_first = k % 2 == 0
        w = fight(a, b, day).winner if me_first else fight(b, a, day).winner
        total += 1 if w == (0 if me_first else 1) else (1 if w == -1 else 0) / 2
    return total / len(foes)


# ---------- 三种阵容 ----------

def random_set(seed, day, n, catalog, rules, only=None):
    rng = random.Random(f"{seed}-{day}")
    ids = L.pool_ids(catalog, only)
    return [L.random_genes(rng, day, catalog, ids, rules) for _ in range(n)]


def job_greedy(job):
    """贪心：像逛摊子一样，每步看五件货，挑上架后对一组随机对手胜率最高的摆法；架满以后再换六次。"""
    seed, day = job
    rules, catalog = ctx()
    rng = random.Random(f"g{seed}-{day}")
    ids = L.pool_ids(catalog)
    foes = [L.random_genes(rng, day, catalog, ids, rules) for _ in range(8)]
    genes = L.random_genes(rng, day, catalog, ids, rules)
    best = job_score((genes, foes, day))
    for _ in range(5 + 2 * rules.cells_by_day[day - 1]):
        options = []
        for item_id in rng.sample(ids, 5):
            seq = [g[0] for g in genes]
            seq.insert(rng.randrange(len(seq) + 1), item_id)
            drop = rng.randrange(len(seq))
            if seq[drop] != item_id:
                seq.pop(drop)
            cand = L.refit(rng, seq, genes, day, catalog, ids, rules, keep_tiers=True)
            options.append((job_score((cand, foes, day)), rng.random(), cand))
        score, _, cand = max(options)
        if score >= best:
            genes, best = cand, score
    return genes


def evolve(lab, day, seed=0, pop=48, gens=24, foes=24, only=None, log=None):
    """演化：每代打「上一代的强手 + 一批随机阵容 + 名人堂」，留三成，其余交叉变异。返回按胜率排好的种群。"""
    rng = random.Random(f"e{seed}-{day}")
    rules, catalog = lab.rules, lab.catalog
    ids = L.pool_ids(catalog, only)
    people = [L.random_genes(rng, day, catalog, ids, rules) for _ in range(pop)]
    hall, ranked = [], [(0, g) for g in people]
    for gen in range(gens):
        elite = [g for _, g in ranked[:pop // 3]]
        panel = [rng.choice(elite) for _ in range(foes // 2)]
        panel += [rng.choice(hall) for _ in range(foes // 4)] if hall else []
        panel += [L.random_genes(rng, day, catalog, ids, rules) for _ in range(foes - len(panel))]
        scores = lab.map(job_score, [(g, panel, day) for g in people], chunk=2)
        ranked = sorted(zip(scores, people), key=lambda x: -x[0])
        hall.append(ranked[0][1])
        if log:
            log(f"第 {gen + 1} 代 最好 {ranked[0][0]:.2f} {L.describe(ranked[0][1], catalog)}")
        keep = [g for _, g in ranked[:pop // 3]]
        people = list(keep)
        while len(people) < pop:
            if rng.random() < 0.3:
                people.append(L.cross(rng, rng.choice(keep), rng.choice(keep), day, catalog, ids, rules))
            else:
                people.append(L.mutate(rng, rng.choice(keep), day, catalog, ids, rules))
    return [g for _, g in ranked[:pop // 3]]


# ---------- 单件的边际胜率 ----------

def job_marginal(job):
    """把一套阵容里的某一格换成 X，再换成同大小同档次的白板件，两次胜率相减。"""
    genes, slot, item_id, foes, day = job
    _, catalog = ctx()
    tier = genes[slot][1]
    blank = f"blank{catalog.items[item_id]['cells']}"
    with_x = genes[:slot] + [(item_id, tier)] + genes[slot + 1:]
    with_blank = genes[:slot] + [(blank, tier)] + genes[slot + 1:]
    return job_score((with_x, foes, day)) - job_score((with_blank, foes, day))


def marginals(lab, day, bases, foes, ids=None, per_item=36, seed=0):
    """每件物品在 per_item 套阵容里试，每套只取它最合适的一个位置（玩家不会乱放）。

    返回 {物品: (平均边际, 最合适的位置落在近中梢各几成)}。
    """
    rng, catalog = random.Random(seed), lab.catalog
    ids = ids or L.pool_ids(catalog)
    jobs, keys = [], []
    for item_id in ids:
        size = catalog.items[item_id]["cells"]
        fit = [g for g in bases if any(catalog.items[i]["cells"] == size for i, _ in g)]
        for n, g in enumerate(rng.sample(fit, min(per_item, len(fit)))):
            cell = 1
            for slot, (i, _) in enumerate(g):
                if catalog.items[i]["cells"] == size:
                    jobs.append((list(g), slot, item_id, foes, day))
                    keys.append((item_id, n, (cell - 1 + size // 2) // 3))
                cell += catalog.items[i]["cells"]
    best = {}
    for (item_id, n, seg), value in zip(keys, lab.map(job_marginal, jobs)):
        if value > best.get((item_id, n), (-9, 0))[0]:
            best[(item_id, n)] = (value, seg)
    out = {}
    for item_id in ids:
        got = [v for (i, _), v in best.items() if i == item_id]
        if got:
            segs = [round(sum(s == k for _, s in got) / len(got), 2) for k in range(3)]
            out[item_id] = (sum(v for v, _ in got) / len(got), segs)
    return out


# ---------- 汇总 ----------

def summarize(rows):
    """rows 是 job_fight 的结果。返回一字典：时长、断数、翻盘。"""
    n = len(rows)
    ticks = sorted(r[1] for r in rows)
    late = [r for r in rows if r[0] >= 0 and r[4] != 0]
    lost = sum(1 for r in late if (r[4] > 0) != (r[0] == 0))
    return {
        "场数": n,
        "中位秒": ticks[n // 2] / 10,
        "p5秒": ticks[n // 20] / 10,
        "p95秒": ticks[n * 95 // 100] / 10,
        "超34秒%": round(100 * sum(t > 340 for t in ticks) / n, 1),
        "断过数%": round(100 * sum(r[3] > 0 for r in rows) / n, 1),
        "断在二声%": round(100 * sum(r[2] >= 2 for r in rows) / n, 1),
        "领先者输%": round(100 * lost / max(1, len(late)), 1),
        "我赢%": round(100 * sum(r[0] == 0 for r in rows) / n, 1),
        "平%": round(100 * sum(r[0] < 0 for r in rows) / n, 1),
        "雨停%": round(100 * sum(r[5] == "雨停" for r in rows) / n, 1),
    }


def pair_up(genes, n, rng, day):
    """从一堆阵容里随机配 n 场。"""
    return [(*rng.sample(genes, 2), day) for _ in range(n)]
