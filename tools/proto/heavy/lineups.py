"""造对手：随机阵容、贪心阵容、演化阵容。这里可以用随机数，战斗里不行。

一套阵容在这里是一串从里到外的 (物品编号, 档次)，空格写成 None。to_side 把它摆上架子。
"""
from .rules import RULES

TIER_COST = (100, 180, 324, 583)      # 一格的价钱，每升一档 1.8 倍

# 一局走到第 N 天，这些「日子里攒下来的数」大概是多少。给「钱和日子」那一类物品用。
def context(day):
    return {"nights": min(day - 1, 4), "losses": (day - 1) // 4, "delivered": min((day - 1) // 2, 3),
            "spent": min(8 + day, 16)}


def money(day):
    return 3 + day // 2


def to_side(genes, day, rules=RULES, catalog=None, extra=None):
    """从最里一格起依次往外摆。"""
    cells, cell, placed = rules.cells_by_day[day - 1], 1, []
    for gene in genes:
        if gene is None:
            cell += 1
            continue
        item_id, tier = gene
        placed.append({"id": item_id, "tier": tier, "cell": cell, **(extra or {})})
        cell += catalog.items[item_id]["cells"]
    return {"cells": cells, "money": money(day), "ctx": context(day), "items": placed}


def size_of(genes, catalog):
    return sum(1 if g is None else catalog.items[g[0]]["cells"] for g in genes)


def tier_points(day, rules=RULES):
    """这一天全架能花多少升档的钱。限死它，比的就是搭配而不是谁的货厚。

    升一档强度 1.5 倍、价钱 1.8 倍，所以把钱全砸在一件上是亏的；平均档次按同一条曲线折成钱。
    """
    avg = rules.tier_avg_by_day[day - 1] / 100
    return int(rules.cells_by_day[day - 1] * 100 * avg ** 1.45)


def assign_tiers(rng, ids, day, catalog, prices, rules=RULES):
    """随机把升档的份额分下去，用到不能再升为止。"""
    tiers = [0] * len(ids)
    budget = tier_points(day, rules)
    cells = [catalog.items[i]["cells"] for i in ids]
    used = sum(c * TIER_COST[0] for c in cells)
    while True:
        options = [k for k, t in enumerate(tiers) if t < 3
                   and used + cells[k] * (TIER_COST[t + 1] - TIER_COST[t]) <= budget]
        if not options:
            return tiers
        k = rng.choice(options)
        used += cells[k] * (TIER_COST[tiers[k] + 1] - TIER_COST[tiers[k]])
        tiers[k] += 1


def pool_ids(catalog, only=None):
    """能上场的物品：不是白板，零件全都认得（还没收进来的新零件的物品先不上）。"""
    return [i for i, it in catalog.items.items()
            if it.get("main") != "白板" and (only is None or i in only) and known(it)]


def known(item):
    from .actions import ACTIONS
    from .triggers import CONDITIONS, TRIGGERS
    abils = item["abil"] + (item.get("star") or {}).get("abil", [])
    for ab in abils:
        if ab["on"] != "full" and ab["on"] not in TRIGGERS:
            return False
        conds = ab.get("if", [])
        if any(c not in CONDITIONS for c in (conds if isinstance(conds, list) else [conds])):
            return False
        if any(a["a"] not in ACTIONS for a in ab["do"]):
            return False
    return True


def random_genes(rng, day, catalog, ids, rules=RULES):
    """均匀抽物品，把格子填满。同名最多两件。"""
    cells, picked = rules.cells_by_day[day - 1], []
    left = cells
    while left:
        fit = [i for i in ids if catalog.items[i]["cells"] <= left and picked.count(i) < 2]
        item_id = rng.choice(fit)
        picked.append(item_id)
        left -= catalog.items[item_id]["cells"]
    rng.shuffle(picked)
    return list(zip(picked, assign_tiers(rng, picked, day, catalog, catalog.prices, rules)))


def mutate(rng, genes, day, catalog, ids, rules=RULES):
    """演化用：换件、挪位、重分档次，改完保证不超格、不超升档份额。"""
    seq = [g[0] for g in genes if g]
    roll = rng.random()
    if roll < 0.45:
        k = rng.randrange(len(seq))
        seq[k] = rng.choice(ids)
    elif roll < 0.75 and len(seq) > 1:
        a, b = rng.sample(range(len(seq)), 2)
        seq[a], seq[b] = seq[b], seq[a]
    elif roll < 0.85:
        seq.insert(rng.randrange(len(seq) + 1), rng.choice(ids))
    return refit(rng, seq, genes, day, catalog, ids, rules, keep_tiers=roll < 0.85)


def cross(rng, a, b, day, catalog, ids, rules=RULES):
    sa, sb = [g[0] for g in a if g], [g[0] for g in b if g]
    seq = sa[:rng.randrange(1, len(sa) + 1)] + sb[rng.randrange(len(sb)):]
    return refit(rng, seq, a, day, catalog, ids, rules, keep_tiers=False)


def refit(rng, seq, old, day, catalog, ids, rules, keep_tiers):
    cells = rules.cells_by_day[day - 1]
    out, used = [], 0
    for item_id in seq:
        size = catalog.items[item_id]["cells"]
        if used + size <= cells and out.count(item_id) < 2:
            out.append(item_id)
            used += size
    while used < cells:
        fit = [i for i in ids if catalog.items[i]["cells"] <= cells - used and out.count(i) < 2]
        item_id = rng.choice(fit)
        out.insert(rng.randrange(len(out) + 1), item_id)
        used += catalog.items[item_id]["cells"]
    if keep_tiers:
        want = {}
        for g in old:
            if g:
                want.setdefault(g[0], []).append(g[1])
        tiers = [want[i].pop() if want.get(i) else 0 for i in out]
        total = sum(catalog.items[i]["cells"] * TIER_COST[t] for i, t in zip(out, tiers))
        if total <= tier_points(day, rules):
            return list(zip(out, _top_up(rng, out, tiers, day, catalog, rules)))
    return list(zip(out, assign_tiers(rng, out, day, catalog, catalog.prices, rules)))


def _top_up(rng, ids, tiers, day, catalog, rules):
    """保住原来的档次，剩下的份额接着升。"""
    price, tiers = TIER_COST, list(tiers)
    budget = tier_points(day, rules)
    cells = [catalog.items[i]["cells"] for i in ids]
    used = sum(c * price[t] for c, t in zip(cells, tiers))
    while True:
        options = [k for k, t in enumerate(tiers) if t < 3 and used + cells[k] * (price[t + 1] - price[t]) <= budget]
        if not options:
            return tiers
        k = rng.choice(options)
        used += cells[k] * (price[tiers[k] + 1] - price[tiers[k]])
        tiers[k] += 1


def describe(genes, catalog):
    names = "薄厚实沉"
    return "｜".join("空" if g is None else f"{catalog.items[g[0]]['name']}{names[g[1]]}" for g in genes)
