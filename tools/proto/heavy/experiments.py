"""细则「校准记录」里的每张表，都由这里的一个函数跑出来。命令见 README。"""
import json
import random
from collections import Counter, defaultdict

from . import lineups as L
from . import units
from .engine import run_battle
from .lab import (Lab, ctx, evolve, job_fight, job_greedy, job_score, marginals, pair_up,
                  random_set, summarize)
from .rules import DATA

DAYS = tuple(range(1, 9))
EVOLVED = DATA / "evolved.json"
FAMILIES = ("滚", "摞", "憋", "溢", "晃", "捞", "粘", "套")
# 谁都用得上的八件底子，单族专精时和本族物品一起进池子
COMMON = ("yacangshi", "qiaomenzhuan", "menkan", "louqiqiu", "langtou", "geyezhou", "cunqianguan", "budaoweng")


def greedy_set(lab, day, n, seed=0):
    return lab.map(job_greedy, [(seed + k, day) for k in range(n)], 1)


def show(title, row):
    print(title, "  ".join(f"{k} {v}" for k, v in row.items()), flush=True)


def pair_runs(runs, n, rng, day):
    """演化阵容只和别的轮次的打。同一轮里的多半是近亲，自己打自己量不出东西。"""
    return [tuple(rng.choice(r) for r in rng.sample(runs, 2)) + (day,) for _ in range(n)]


# ---------- 一、各天的时长、断数、翻盘 ----------

def exp_days(days=DAYS, n=2400, greedy=96, changes=None):
    with Lab(changes) as lab:
        evolved = load_evolved()
        for day in days:
            rng = random.Random(day)
            sets = {"随机": pair_up(random_set(1, day, 300, lab.catalog, lab.rules), n, rng, day),
                    "贪心": pair_up(greedy_set(lab, day, greedy), n, rng, day)}
            if evolved.get(str(day)):
                sets["演化"] = pair_runs(evolved[str(day)], n, rng, day)
            for name, jobs in sets.items():
                show(f"第{day}天 {name}", summarize(lab.map(job_fight, jobs)))


# ---------- 二、大件占不占便宜 ----------

BLANK_MIX = ((1,) * 9, (2, 2, 2, 2, 1), (3, 3, 3), (1, 1, 1, 3, 3), (1, 3, 3, 2), (3, 1, 1, 1, 1, 1, 1))


def outer_opening(cell, cells, per_seg):
    """改之前的规则：开口在最靠外那格。只在这个实验里用。"""
    return ((cell + cells - 2) // per_seg,)


def job_blank(job):
    """白板阵容打一组随机阵容。old=True 时临时换回旧开口。"""
    genes, foes, day, old = job
    keep = units.opening_segs
    if old:
        units.opening_segs = outer_opening
    try:
        return job_score((genes, foes, day))
    finally:
        units.opening_segs = keep


def exp_big(day=5, n=320):
    """同档次的白板件，只差大小。旧规则：开口在最外格、格系数 1／2.1／3.3、慢件按 44、触发税 2。"""
    old_prices = {"size": [100, 210, 330], "battle_secs": 44, "tax": 200}
    for label, prices, old in (("改前", old_prices, True), ("只改开口", old_prices, False), ("现在", None, False)):
        with Lab(None, prices) as lab:
            foes = random_set(77, day, n, lab.catalog, lab.rules)
            row = {}
            for mix in BLANK_MIX:
                genes = [(f"blank{k}", 1) for k in mix]
                got = lab.map(job_blank, [(genes, foes[i::16], day, old) for i in range(16)], 1)
                row["+".join(map(str, mix))] = round(100 * sum(got) / len(got))
            show(f"第{day}天 白板 {label}", row)


def exp_big_share(evolved=None):
    """强阵容里大中小各占几格，和物品池里的占比对照。"""
    evolved = evolved or load_evolved()
    _, catalog = ctx()
    pool = Counter()
    for item in catalog.items.values():
        if item["main"] != "白板":
            pool[item["cells"]] += item["cells"]
    show("物品池占格%", {k: round(100 * v / sum(pool.values())) for k, v in sorted(pool.items())})
    for day, runs in evolved.items():
        cells = Counter()
        for run in runs:
            for genes in run:
                for item_id, _ in genes:
                    cells[catalog.items[item_id]["cells"]] += catalog.items[item_id]["cells"]
        show(f"第{day}天 演化占格%", {k: round(100 * v / sum(cells.values())) for k, v in sorted(cells.items())})


# ---------- 三、溢是不是太强 ----------

def exp_families(days=(5, 8), leaks=(0, 20)):
    """每族只许用本族加八件底子，各自演化，再循环对打。漏 0 是改之前的规则，灌和溢都不漏。"""
    for day in days:
        for leak in leaks:
            family_round(day, {"leak_pct": leak})


def family_round(day, changes, pop=32, gens=14, seeds=(1, 2, 3)):
    with Lab(changes) as lab:
        catalog, best = lab.catalog, {}
        for fam in FAMILIES:
            only = {i for i, it in catalog.items.items() if it.get("fam") == fam} | set(COMMON)
            best[fam] = [g for s in seeds for g in evolve(lab, day, seed=s, pop=pop, gens=gens, foes=16, only=only)[:5]]
        names = list(best)
        jobs = [(g, best[b], day) for a in names for b in names for g in best[a]]
        scores, table, k = lab.map(job_score, jobs), {}, 0
        for a in names:
            for b in names:
                size = len(best[a])
                table[a, b] = sum(scores[k:k + size]) / size
                k += size
        print(f"第{day}天 单族专精循环赛，每走一格漏 {changes['leak_pct']}%")
        for a in names:
            mean = sum(table[a, b] for b in names if b != a) / (len(names) - 1)
            print(f"  {a} 平均 {100 * mean:.0f}  ", " ".join(f"{b}{100 * table[a, b]:.0f}" for b in names),
                  "｜", L.describe(best[a][0], catalog), flush=True)


# ---------- 四、只换摆法差多少 ----------

def by_weight(genes, catalog):
    """最省脑子的摆法：贵的放外头。"""
    return sorted(genes, key=lambda g: catalog.items[g[0]]["cells"] * L.TIER_COST[g[1]])


def exp_order(days=(2, 4, 6, 8), sets=32, perms=30, foes=24):
    """同一批物品同样的档次，只打乱次序。用一组对手挑出最好、中间、最差的摆法，换一组对手重新量，免得把运气算进去。"""
    with Lab() as lab:
        for day in days:
            rng = random.Random(day)
            base = random_set(41, day, sets // 2, lab.catalog, lab.rules) + greedy_set(lab, day, sets // 2, 400)
            pick, judge = greedy_set(lab, day, foes, 900), greedy_set(lab, day, 2 * foes, 5000)
            orders = [[rng.sample(g, len(g)) for _ in range(perms)] for g in base]
            scores = lab.map(job_score, [(o, pick, day) for group in orders for o in group])
            jobs = []
            for k, (g, group) in enumerate(zip(base, orders)):
                ranked = sorted(zip(scores[k * perms:(k + 1) * perms], range(perms)))
                for r in (ranked[-1], ranked[perms // 2], ranked[0]):
                    jobs.append((group[r[1]], judge, day))
                jobs.append((by_weight(g, lab.catalog), judge, day))
            got = lab.map(job_score, jobs)
            rows = [got[i:i + 4] for i in range(0, len(got), 4)]
            for name, part in (("随机货", rows[:sets // 2]), ("贪心货", rows[sets // 2:])):
                mean = [round(100 * sum(r[k] for r in part) / len(part)) for k in range(4)]
                show(f"第{day}天 {name} 胜率", dict(zip(("最好的摆法", "中间的", "最差的", "贵的放外头"), mean)))


# ---------- 五、演化 ----------

def load_evolved():
    return json.loads(EVOLVED.read_text(encoding="utf-8")) if EVOLVED.exists() else {}


def exp_evolve(days=(1, 3, 5, 6, 8), seeds=6, pop=48, gens=20, keep=4):
    """每天独立演化几轮，存进 data/evolved.json，别的实验接着用。"""
    saved = load_evolved()
    with Lab() as lab:
        for day in days:
            runs = [[list(map(list, g)) for g in evolve(lab, day, seed=s, pop=pop, gens=gens, foes=20)[:keep]]
                    for s in range(seeds)]
            saved[str(day)] = runs
            EVOLVED.write_text(json.dumps(saved, ensure_ascii=False).replace("]]], [[[", "]]],\n[[["), encoding="utf-8")
            report_evolved(lab, day, runs)


def report_evolved(lab, day, runs):
    catalog = lab.catalog
    flat = [(r, g) for r, run in enumerate(runs) for g in run]
    rnd = random_set(9, day, 60, catalog, lab.rules)
    greedy = greedy_set(lab, day, 32, 7000)
    final = lab.map(job_score, [(g, [h for q, h in flat if q != r], day) for r, g in flat])
    vs_rnd = lab.map(job_score, [(g, rnd, day) for _, g in flat])
    vs_greedy = lab.map(job_score, [(g, greedy, day) for _, g in flat])
    print(f"第{day}天 演化 {len(runs)} 轮（互打／打随机／打贪心）")
    seen = set()
    for (r, g), a, b, c in zip(flat, final, vs_rnd, vs_greedy):
        if r not in seen:
            seen.add(r)
            print(f"  {100 * a:3.0f} {100 * b:3.0f} {100 * c:3.0f}  {L.describe(g, catalog)}")
    count = Counter(i for _, g in flat for i, _ in g)
    print("  出现率%", " ".join(f"{catalog.items[i]['name']}{100 * n // len(flat)}" for i, n in count.most_common(14)))
    main = Counter(catalog.items[i]["main"] for _, g in flat for i, _ in g)
    print("  主动作%", {k: round(100 * v / sum(main.values())) for k, v in main.most_common()}, flush=True)


# ---------- 六、第八晚 ----------

def job_nails(job):
    a, b, nails = job
    rules, catalog = ctx()
    r = run_battle(L.to_side(a, 8, rules, catalog), L.to_side(b, 8, rules, catalog), rules.water_line[7],
                   catalog, rules, nails=nails)
    return (r.winner, r.ticks, max(r.breaks, default=0), len(r.breaks), r.lead, r.reason)


def exp_nails(n=1200):
    """第八天的阵容压封口，封口用另一套同级阵容。"""
    with Lab() as lab:
        strong = [g for run in load_evolved().get("8", []) for g in run]
        greedy = greedy_set(lab, 8, 48)
        rng = random.Random(8)
        for name, mine in (("贪心", greedy), ("演化", strong)):
            if not mine:
                continue
            for nails in (0, 2, 4, 8):
                rows = lab.map(job_nails, [(rng.choice(mine), rng.choice(greedy), nails) for _ in range(n)])
                show(f"{name}压封口 {nails} 根钉", {k: v for k, v in summarize(rows).items()
                                             if k in ("我赢%", "中位秒", "p95秒", "领先者输%")})


# ---------- 七、单件边际 ----------

def exp_margin(days=(3, 5, 7), per_item=14):
    """每件换成同大小白板件差几个百分点。返回 {物品: 平均边际}。"""
    acc, spots = defaultdict(list), defaultdict(list)
    with Lab() as lab:
        for day in days:
            bases, foes = greedy_set(lab, day, 24), greedy_set(lab, day, 12, 1000)
            for item_id, (value, segs) in marginals(lab, day, bases, foes, per_item=per_item, seed=day).items():
                acc[item_id].append(value)
                spots[item_id].append(segs)
        for item_id, values in sorted(acc.items(), key=lambda kv: -sum(kv[1])):
            item = lab.catalog.items[item_id]
            seg = [round(sum(s[k] for s in spots[item_id]) / len(days), 2) for k in range(3)]
            print(f"{item['name']:　<6}{item['main']} {item['cells']}格 边际 {100 * sum(values) / len(values):+5.1f} "
                  f"各天 {[round(100 * v) for v in values]} 近中梢 {seg}")
    return {k: sum(v) / len(v) for k, v in acc.items()}


# ---------- 八、挤不挤 ----------

def exp_crowd(days=(1, 4, 8), n=150):
    """一秒响几下、同一拍挤几件。"""
    from .lab import make_context
    for stagger in (0, 1):
        rules, catalog = make_context({"rain_stagger": stagger})
        for day in days:
            genes, per_tick, busiest, rate = random_set(3, day, 80, catalog, rules), Counter(), [], []
            for a, b, _ in pair_up(genes, n, random.Random(1), day):
                r = run_battle(L.to_side(a, day, rules, catalog), L.to_side(b, day, rules, catalog),
                               rules.water_line[day - 1], catalog, rules, log=True)
                acts = Counter(e["t"] for e in r.events if e["k"] in ("响", "应") and e["t"])
                for c in acts.values():
                    per_tick[c] += 1
                secs = Counter()
                for t, c in acts.items():
                    secs[t // 10] += c
                busiest.append(max(secs.values(), default=0))
                rate.append(sum(acts.values()) * 10 / r.ticks)
            total = sum(per_tick.values())
            show(f"错拍{stagger} 第{day}天", {
                "三件以上同拍%": round(100 * sum(v for k, v in per_tick.items() if k >= 3) / total, 1),
                "每秒响": round(sorted(rate)[n // 2], 2), "最忙一秒(中位/九成)": f"{sorted(busiest)[n // 2]}/{sorted(busiest)[n * 9 // 10]}"})


# ---------- 九、套着打 ----------

def job_nested(job):
    """给每件二格三格的都套一件随机小件，和没套的同一套比。"""
    genes, inners, foes, day = job
    rules, catalog = ctx()
    line, wins = rules.water_line[day - 1], [0, 0]
    bare = L.to_side(genes, day, rules, catalog)
    stuffed = {**bare, "items": [{**p, "inner": {"id": i, "tier": t}} if i else p
                                 for p, (i, t) in zip(bare["items"], inners)]}
    for foe in foes:
        other = L.to_side(foe, day, rules, catalog)
        for k, side in enumerate((bare, stuffed)):
            wins[k] += run_battle(side, other, line, catalog, rules).winner == 0
    return (wins[1] - wins[0]) / len(foes)


def exp_nested(days=(3, 5, 8), n=400, powers=(50, 100)):
    """套一件小件值多少胜率（第 3、5、8 天套薄、厚、实档），打对折和不打折各量一遍。"""
    for power in powers:
        nested_round(days, n, power)


def nested_round(days, n, power):
    with Lab({"nested_pct": power}) as lab:
        catalog, small = lab.catalog, [i for i in L.pool_ids(lab.catalog) if lab.catalog.items[i]["cells"] == 1
                                       and lab.catalog.items[i].get("rain", "ring") == "ring"]
        for day in days:
            rng, base, tier = random.Random(day), greedy_set(lab, day, 48), (day - 2) // 3 if day > 2 else 0
            foes, jobs, who = greedy_set(lab, day, 24, 3000), [], []
            for _ in range(n):
                genes = rng.choice([g for g in base if any(catalog.items[i]["cells"] > 1 for i, _ in g)])
                slots = [k for k, (i, _) in enumerate(genes) if catalog.items[i]["cells"] > 1]
                slot, inner = rng.choice(slots), rng.choice(small)
                jobs.append((genes, [(inner, tier) if k == slot else (None, 0) for k in range(len(genes))], foes, day))
                who.append(inner)
            gain, by = lab.map(job_nested, jobs), defaultdict(list)
            for inner, g in zip(who, gain):
                by[inner].append(g)
            top = sorted(by.items(), key=lambda kv: -sum(kv[1]) / len(kv[1]))[:5]
            show(f"第{day}天 套一件{'薄厚实沉'[tier]}档小件，折扣 {power}%", {
                "平均多赢": round(100 * sum(gain) / n, 1), "九成分位": round(100 * sorted(gain)[n * 9 // 10]),
                "套着最值": " ".join(f"{catalog.items[i]['name']}{100 * sum(v) / len(v):+.0f}" for i, v in top)})


# ---------- 十、强阵容为什么强 ----------

def exp_autopsy(days=(3, 5, 8), foes=40):
    """逐个看强阵容：每件换成同大小同档的白板，胜率掉多少；再把整套换成贵的放外头，掉多少。"""
    with Lab() as lab:
        catalog = lab.catalog
        for day in days:
            runs = load_evolved().get(str(day), [])
            others = greedy_set(lab, day, foes, 9000)
            print(f"第{day}天")
            for r, run in enumerate(runs):
                top = [tuple(g) for g in run[0]]
                panel = others + [g for q, other in enumerate(runs) if q != r for g in other[:2]]
                variants = [top] + [top[:k] + [(f"blank{catalog.items[i]['cells']}", t)] + top[k + 1:]
                                    for k, (i, t) in enumerate(top)]
                variants += [by_weight(top, catalog), [(f"blank{catalog.items[i]['cells']}", t) for i, t in top]]
                got = lab.map(job_score, [(v, panel, day) for v in variants], 1)
                parts = [f"{catalog.items[i]['name']}{'薄厚实沉'[t]}{100 * (got[k + 1] - got[0]):+.0f}"
                         for k, (i, t) in enumerate(top)]
                print(f"  {100 * got[0]:.0f}%  {' '.join(parts)}  ｜重排 {100 * (got[-2] - got[0]):+.0f}"
                      f"  全换白板 {100 * (got[-1] - got[0]):+.0f}", flush=True)


# ---------- 十一、钱全砸在一件上划不划算 ----------

def flatten(genes, day, catalog, rules):
    """同一套货同样的钱，改成雨露均沾：每次升档次最低的那件，同档升最外头的。"""
    tiers, budget = [0] * len(genes), L.tier_points(day, rules)
    cells = [catalog.items[i]["cells"] for i, _ in genes]
    used = sum(cells) * L.TIER_COST[0]
    while True:
        options = [k for k, t in enumerate(tiers) if t < 3
                   and used + cells[k] * (L.TIER_COST[t + 1] - L.TIER_COST[t]) <= budget]
        if not options:
            return [(i, t) for (i, _), t in zip(genes, tiers)]
        k = min(options, key=lambda k: (tiers[k], -k))
        used += cells[k] * (L.TIER_COST[tiers[k] + 1] - L.TIER_COST[tiers[k]])
        tiers[k] += 1


def exp_carry(days=(3, 5, 6, 7, 8)):
    """强阵容是不是「一门大炮带一圈伺候的」：终局压力有多少来自同一件，把钱摊平会怎样。"""
    from .lab import fight
    from .replay import Replay
    with Lab() as lab:
        rules, catalog = lab.rules, lab.catalog
        for day in days:
            tops = [[tuple(g) for g in run[0]] for run in load_evolved().get(str(day), [])]
            panel = greedy_set(lab, day, 40, 9000) + tops
            now = lab.map(job_score, [(g, panel, day) for g in tops], 1)
            flat = lab.map(job_score, [(flatten(g, day, catalog, rules), panel, day) for g in tops], 1)
            share, spots = [], Counter()
            for g in tops:
                cell, best = 1, (0, 0)
                for item_id, tier in g:
                    size = catalog.items[item_id]["cells"]
                    best = max(best, (size * L.TIER_COST[tier], (cell - 1 + size // 2) // 3))
                    cell += size
                spots[("近", "中", "梢")[best[1]]] += 1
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
                    if by:
                        share.append(max(by.values()) / sum(by.values()))
            share.sort()
            show(f"第{day}天", {
                "最大一件占终局压力% 中位": round(100 * share[len(share) // 2]), "九成": round(100 * share[len(share) * 9 // 10]),
                "最贵的一件挂在": dict(spots), "胜率%": round(100 * sum(now) / len(now)),
                "摊平以后%": round(100 * sum(flat) / len(flat))})


# ---------- 十二、不许用大件，还打不打得过 ----------

def exp_no_big(days=(3, 5, 8), seeds=(11, 12, 13, 14, 15, 16), prices=None):
    """强阵容里大件偏多，是大件强，还是件数少好凑？让「不许用三格件」的种群单独演化，再和全开的对打。"""
    with Lab(None, prices) as lab:
        catalog = lab.catalog
        small = {i for i, it in catalog.items.items() if it["cells"] < 3}
        for day in days:
            sides = [[g for s in seeds for g in evolve(lab, day, seed=s, pop=48, gens=18, foes=20, only=only)[:4]]
                     for only in (None, small)]
            jobs = [(g, sides[0], day) for g in sides[1]]
            got = lab.map(job_score, jobs, 1)
            show(f"第{day}天", {"不用大件的打全开的，胜率%": round(100 * sum(got) / len(got)),
                             "各轮": [round(100 * sum(got[k:k + 4]) / 4) for k in range(0, len(got), 4)]})
