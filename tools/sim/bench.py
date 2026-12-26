"""对局实验。每样结果都存进 tools/sim/out/，下一步直接读，长活拆成几段跑。

阵容的写法沿用原型：从里到外一串 (物品编号, 档次)。
"""
import json
import random
from collections import Counter, defaultdict

import boot  # noqa: F401  先接好原型
from boot import OUT
from heavy import lineups as L
from heavy.lab import Lab, ctx, evolve, job_fight, job_greedy, job_score, random_set, summarize

POS_NAMES = ("最里", "近段", "中段", "梢段", "最外")


# ---------- 缓存 ----------

def _path(name):
    OUT.mkdir(parents=True, exist_ok=True)
    return OUT / f"{name}.json"


def save(name, data):
    _path(name).write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")


def load(name):
    p = _path(name)
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None


def _genes(raw):
    return [tuple(g) for g in raw]


def _valid(genes, catalog):
    return all(i in catalog.items and (i.startswith("blank") or i not in boot.EXCLUDED) for i, _ in genes)


def pool_sig():
    """物品内容（连 tune）的指纹，物品一变缓存就作废。"""
    import hashlib
    from pool import current_digests
    body = "".join(f"{k}{v}" for k, v in sorted(current_digests().items()))
    return hashlib.sha1(body.encode("utf-8")).hexdigest()[:8]


def greedy(lab, day, n, seed, fresh=False):
    """贪心阵容，存盘。物品一变就重算。"""
    name = f"greedy_d{day}_s{seed}_n{n}_{pool_sig()}"
    got = None if fresh else load(name)
    if got and all(_valid(_genes(g), lab.catalog) for g in got):
        return [_genes(g) for g in got]
    got = lab.map(job_greedy, [(seed + k, day) for k in range(n)], 1)
    save(name, got)
    return [_genes(g) for g in got]


# ---------- 一、边际胜率与最合算的位置 ----------

def slots_of(genes, catalog):
    """[(第几件, 起始格, 格数)]"""
    out, cell = [], 1
    for k, (i, _) in enumerate(genes):
        size = catalog.items[i]["cells"]
        out.append((k, cell, size))
        cell += size
    return out


def position(start, size, total):
    if start == 1:
        return 0
    if start + size - 1 >= total:
        return 4
    mid = start + (size - 1) // 2
    return 1 + min(2, (mid - 1) // 3)


def job_slot(job):
    """(阵容, 第几件, 换成谁, 对手, 天) → 胜率。"""
    genes, slot, item_id, foes, day = job
    tier = genes[slot][1]
    return job_score((genes[:slot] + [(item_id, tier)] + genes[slot + 1:], foes, day))


def marginal_day(lab, day, ids, n_bases=24, per_item=12, max_slots=3, seed=0, log=print, base_seed=None):
    """返回 {物品: [(边际, 位置类), …]}，每套底子取它最合适的位置。base_seed 换一批贪心底子和对手。"""
    catalog, rng = lab.catalog, random.Random(f"m{seed}-{day}")
    b0 = day * 100 if base_seed is None else base_seed
    bases = greedy(lab, day, n_bases, seed=b0)
    foes = greedy(lab, day, 12, seed=b0 + 5000)
    total = L.size_of(bases[0], catalog)
    blank_jobs, blank_keys = [], []
    for b, g in enumerate(bases):
        for k, start, size in slots_of(g, catalog):
            blank_jobs.append((list(g), k, f"blank{size}", foes, day))
            blank_keys.append((b, k))
    blank = dict(zip(blank_keys, lab.map(job_slot, blank_jobs)))
    jobs, keys = [], []
    for item_id in ids:
        size = catalog.items[item_id]["cells"]
        fit = [b for b, g in enumerate(bases) if any(s == size for _, _, s in slots_of(g, catalog))]
        for b in rng.sample(fit, min(per_item, len(fit))):
            spots = [(k, st) for k, st, s in slots_of(bases[b], catalog) if s == size]
            for k, start in rng.sample(spots, min(max_slots, len(spots))):
                jobs.append((list(bases[b]), k, item_id, foes, day))
                keys.append((item_id, b, k, position(start, size, total)))
    log(f"  第{day}天 边际：{len(ids)} 件，{len(jobs)} 组，每组 {len(foes)} 场")
    best = {}
    for (item_id, b, k, pos), score in zip(keys, lab.map(job_slot, jobs)):
        value = score - blank[(b, k)]
        if value > best.get((item_id, b), (-9, 0))[0]:
            best[(item_id, b)] = (value, pos)
    out = defaultdict(list)
    for (item_id, _), v in best.items():
        out[item_id].append(v)
    return dict(out)


def marginals(lab, days, ids, log=print, **kw):
    """多天合起来，存盘；ids 只量这些，别的沿用上次的结果。"""
    old = load("marginal") or {}
    for day in days:
        got = marginal_day(lab, day, ids, log=log, **kw)
        for item_id, rows in got.items():
            old.setdefault(item_id, {})[str(day)] = rows
        save("marginal", old)
    return old


def job_positions(job):
    """把一套底子里同大小的一件换成 X，再把 X 依次挪到每个位置，返回 [(位置类, 胜率)]。"""
    genes, slot, item_id, foes, day = job
    _, catalog = ctx()
    tier = genes[slot][1]
    rest = genes[:slot] + genes[slot + 1:]
    total = L.size_of(genes, catalog)
    out = []
    for j in range(len(rest) + 1):
        seq = rest[:j] + [(item_id, tier)] + rest[j:]
        start = 1 + sum(catalog.items[i]["cells"] for i, _ in rest[:j])
        out.append((position(start, catalog.items[item_id]["cells"], total), job_score((seq, foes, day))))
    return out


def positions_day(lab, day, ids, n_bases=12, seed=0, log=print):
    """{物品: [最合算的位置类, …]}，每套底子一个。挪位置时最好的那一类；并列的随机挑一个，免得偏向最里。"""
    catalog, rng = lab.catalog, random.Random(f"p{seed}-{day}")
    bases = greedy(lab, day, 24, seed=day * 100)
    foes = greedy(lab, day, 12, seed=day * 100 + 5000)
    jobs, keys = [], []
    for item_id in ids:
        size = catalog.items[item_id]["cells"]
        fit = [g for g in bases if any(s == size for _, _, s in slots_of(g, catalog))]
        for g in rng.sample(fit, min(n_bases, len(fit))):
            k = rng.choice([k for k, _, s in slots_of(g, catalog) if s == size])
            jobs.append((list(g), k, item_id, foes, day))
            keys.append(item_id)
    log(f"  第{day}天 位置：{len(ids)} 件，{len(jobs)} 套底子")
    out = defaultdict(list)
    for item_id, rows in zip(keys, lab.map(job_positions, jobs)):
        top = max(r[1] for r in rows)
        out[item_id].append(rng.choice([r[0] for r in rows if r[1] == top]))
    return dict(out)


def positions(lab, days, ids, log=print):
    old = load("positions") or {}
    for day in days:
        for item_id, rows in positions_day(lab, day, ids, log=log).items():
            old.setdefault(item_id, {})[str(day)] = rows
        save("positions", old)
    return old


# ---------- 二、演化强阵容 ----------

def evolve_day(lab, day, runs=6, pop=40, gens=16, foes=16, keep=4, log=print):
    out = []
    for s in range(runs):
        got = evolve(lab, day, seed=day * 10 + s, pop=pop, gens=gens, foes=foes)[:keep]
        out.append([list(map(list, g)) for g in got])
        log(f"  第{day}天 演化第 {s + 1} 轮：{L.describe(got[0], lab.catalog)}")
    data = load("evolved") or {}
    data[str(day)] = out
    save("evolved", data)
    return out


def strong_of(day, catalog):
    data = (load("evolved") or {}).get(str(day), [])
    runs = [[_genes(g) for g in run] for run in data]
    return [run for run in runs if all(_valid(g, catalog) for g in run)]


def score_strong(lab, day, panel_n=24):
    """强阵容每套对「贪心阵容 + 别的轮次的头名」的胜率，和逐件换白板掉多少。"""
    catalog = lab.catalog
    runs = strong_of(day, catalog)
    others = greedy(lab, day, panel_n, seed=day * 100 + 9000)
    jobs, meta = [], []
    for r, run in enumerate(runs):
        top = run[0]
        panel = others + [g[0] for q, g in enumerate(runs) if q != r]
        variants = [top] + [top[:k] + [(f"blank{catalog.items[i]['cells']}", t)] + top[k + 1:]
                            for k, (i, t) in enumerate(top)]
        for v in variants:
            jobs.append((v, panel, day))
        meta.append((top, len(variants)))
    got, rows, k = lab.map(job_score, jobs, 1), [], 0
    for top, size in meta:
        rows.append({"genes": top, "win": got[k], "drops": [got[k] - x for x in got[k + 1:k + size]]})
        k += size
    return rows


# ---------- 三、超额联动 ----------

def job_pair(job):
    """强阵容里挨着的两件：两件都在、各换一件白板、两件都换。返回四个胜率。"""
    genes, a, b, foes, day = job
    rules, catalog = ctx()

    def blank(g, k):
        i, t = g[k]
        return g[:k] + [(f"blank{catalog.items[i]['cells']}", t)] + g[k + 1:]
    return [job_score((v, foes, day)) for v in (genes, blank(genes, a), blank(genes, b), blank(blank(genes, a), b))]


def synergy(lab, day, panel_n=16):
    """联动 = 两件一起的好处 − 各自单独的好处。正得多说明这两件捆在一起超额。"""
    catalog = lab.catalog
    runs = strong_of(day, catalog)
    foes = greedy(lab, day, panel_n, seed=day * 100 + 7000)
    jobs = []
    for run in runs:
        for g in run[:2]:
            for k in range(len(g) - 1):
                jobs.append((list(g), k, k + 1, foes, day))
    out = []
    for (g, a, b, _, _), (both, no_a, no_b, none) in zip(jobs, lab.map(job_pair, jobs, 1)):
        extra = (both - no_a) - (no_b - none)
        out.append({"a": g[a][0], "b": g[b][0], "extra": extra, "both": both})
    return out


# ---------- 四、时长、断数、领先者输 ----------

def days_table(lab, days, n=800, log=print):
    rows = {}
    for day in days:
        rng = random.Random(day)
        rnd = random_set(1, day, 200, lab.catalog, lab.rules)
        grd = greedy(lab, day, 24, seed=day * 100)
        sets = {"随机": [(*rng.sample(rnd, 2), day) for _ in range(n)],
                "贪心": [(*rng.sample(grd, 2), day) for _ in range(n)]}
        runs = strong_of(day, lab.catalog)
        if len(runs) > 1:
            sets["演化"] = [tuple(rng.choice(r) for r in rng.sample(runs, 2)) + (day,) for _ in range(n)]
        for name, jobs in sets.items():
            rows[f"{day}|{name}"] = summarize(lab.map(job_fight, jobs))
        log(f"  第{day}天 时长：" + "；".join(f"{k.split('|')[1]} 中位 {v['中位秒']}" for k, v in rows.items()
                                         if k.startswith(f"{day}|")))
    return rows


# ---------- 五、谁扛着终局压力 ----------

def carry(lab, day, top_n=6):
    """强阵容打别的强阵容，终局压力里最大的一件占多少，最贵的那件挂在哪。"""
    from heavy.lab import fight
    from heavy.replay import Replay
    catalog, rules = lab.catalog, lab.rules
    tops = [run[0] for run in strong_of(day, catalog)][:top_n]
    share, spots = [], Counter()
    for g in tops:
        slots = slots_of(g, catalog)
        total = L.size_of(g, catalog)
        k, start, size = max(slots, key=lambda s: s[2] * L.TIER_COST[g[s[0]][1]])
        spots[POS_NAMES[position(start, size, total)]] += 1
        for other in tops:
            if other is g:
                continue
            replay, by = Replay(rules=rules), Counter()
            for ev in fight(g, other, day, log=True).events:
                replay.feed(ev)
            for seg in (1, 2, 3):
                for shape in "方圆软":
                    for who, n in replay.piles[f"0/{seg}/{shape}"]:
                        by[who] += n * seg
            if by and sum(by.values()) > 0:
                share.append(max(by.values()) / sum(by.values()))
    share.sort()
    if not share:
        return {}
    return {"中位": share[len(share) // 2], "九成": share[len(share) * 9 // 10], "最贵的挂在": dict(spots)}


def open_lab(procs=5):
    return Lab(procs=min(procs, boot.MAX_PROCS))
