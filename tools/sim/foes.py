"""预制住户阵容和小板野物：用演化生成候选，量强度，拆出主意，写进 data/foes/。

  py -3 -X utf8 tools/sim/foes.py make --days 1,2      生成这几天的住户阵容 → data/foes/d<天>.json
  py -3 -X utf8 tools/sim/foes.py check                检查 data/foes/ 里每套还摆得上（物品在、格子和份额不超）

格子和升档份额照 data/run/economy.json 和 src/run/foes.gd：格子 = 当天格数 × foe_fill_pct，
份额 = foe_tier_points × foe_tier_pct × foe_day_pct × 用到的格 ÷ 当天格数。
强度是对「玩家替身」的胜率：和住户同格同份额，随机抽 48 套、互打挑前 12 套（相当于会挑货但不会配族的人）。
弱 15–38%、中 38–58%、强 58% 以上。
"""
import argparse
import json
import random
import sys

import boot
from boot import DATA
from foes_text import BANDS, POS_WORDS, RESIDENTS
from heavy import lineups as L
from heavy.lab import job_score

ECON = json.loads((DATA / "run" / "economy.json").read_text(encoding="utf-8"))
FOES_DIR = DATA / "foes"
ROTATION = ("晒两天", "一肚子", "响得很", "隔代", "撑着", "拿着呢", "沾光", "漏网", "别晃",
            "两片", "挨个儿", "先押着", "过堂", "没拆", "掂掂", "一堆", "倒倒", "浅浅")
PER_DAY = 16


# ---------- 格子和份额 ----------

def full_cells(day, rules):
    return rules.cells_by_day[day - 1]


def foe_cells(day, rules, wild=False):
    cells = max(2, full_cells(day, rules) * ECON["foe_fill_pct"][day - 1] // 100)
    if day == ECON["days"] and not wild:
        cells = full_cells(day, rules)
    return max(2, cells - ECON["wild_cells_minus"]) if wild else cells


def budget(day, used_cells, rules, wild=False):
    pct = ECON["wild_tier_pct"] if wild else ECON["foe_tier_pct"] * ECON["foe_day_pct"][day - 1] // 100
    return ECON["foe_tier_points"][day - 1] * pct // 100 * max(1, used_cells) // full_cells(day, rules)


def cost(genes, catalog):
    return sum(catalog.items[i]["cells"] * ECON["tier_cost"][t] for i, t in genes)


# ---------- 造、变 ----------

def fill(rng, seq, pool, cells, catalog):
    out, used = [], 0
    for i in seq:
        size = catalog.items[i]["cells"]
        if used + size <= cells and out.count(i) < 2:
            out.append(i)
            used += size
    guard = 0
    while used < cells and guard < 60:
        guard += 1
        fit = [i for i in pool if catalog.items[i]["cells"] <= cells - used and out.count(i) < 2]
        if not fit:
            break
        i = rng.choice(fit)
        out.insert(rng.randrange(len(out) + 1), i)
        used += catalog.items[i]["cells"]
    return out


def tiers_for(rng, ids, day, catalog, rules, wild):
    cap = budget(day, sum(catalog.items[i]["cells"] for i in ids), rules, wild)
    tiers = [0] * len(ids)
    used = cost(list(zip(ids, tiers)), catalog)
    while True:
        step = ECON["tier_cost"]
        opts = [k for k, t in enumerate(tiers) if t < 3
                and used + catalog.items[ids[k]]["cells"] * (step[t + 1] - step[t]) <= cap]
        if not opts:
            return list(zip(ids, tiers))
        k = rng.choice(opts)
        used += catalog.items[ids[k]]["cells"] * (step[tiers[k] + 1] - step[tiers[k]])
        tiers[k] += 1


def make(rng, pool, anchor, spec):
    day, cells, catalog, rules, wild = spec
    seq = [anchor] if anchor else []
    return tiers_for(rng, fill(rng, seq, pool, cells, catalog), day, catalog, rules, wild)


def mutate(rng, genes, pool, anchor, spec):
    day, cells, catalog, rules, wild = spec
    seq = [i for i, _ in genes]
    roll = rng.random()
    if roll < 0.5 and len(seq) > 1:
        k = rng.randrange(len(seq))
        if seq[k] != anchor:
            seq[k] = rng.choice(pool)
    elif roll < 0.85 and len(seq) > 1:
        a, b = rng.sample(range(len(seq)), 2)
        seq[a], seq[b] = seq[b], seq[a]
    if anchor and anchor not in seq:
        seq.insert(0, anchor)
    return tiers_for(rng, fill(rng, seq, pool, cells, catalog), day, catalog, rules, wild)


def evolve_theme(lab, spec, pool, anchor, panel, seed, pop=20, gens=8):
    """返回见过的全部 (胜率, 阵容)，按胜率排好。"""
    day = spec[0]
    rng = random.Random(seed)
    people = [make(rng, pool, anchor, spec) for _ in range(pop)]
    seen = {}
    for _ in range(gens):
        fresh = [g for g in people if tuple(g) not in seen]
        for g, s in zip(fresh, lab.map(job_score, [(g, panel, day) for g in fresh], 1)):
            seen[tuple(g)] = s
        ranked = sorted(people, key=lambda g: -seen[tuple(g)])
        keep = ranked[:pop // 3]
        people = keep + [mutate(rng, rng.choice(keep), pool, anchor, spec) for _ in range(pop - len(keep))]
    return sorted(((s, list(g)) for g, s in seen.items()), key=lambda x: -x[0])


# ---------- 挑、拆 ----------

def pick_band(cands, band):
    lo, hi = BANDS[band]
    inside = [c for c in cands if lo <= c[0] < hi]
    if inside:
        mid = (lo + hi) / 2
        return min(inside, key=lambda c: abs(c[0] - mid))
    return min(cands, key=lambda c: min(abs(c[0] - lo), abs(c[0] - hi)))


def autopsy(lab, genes, panel, day):
    """逐件换白板，掉得最多的两件就是主意。"""
    catalog = lab.catalog
    variants = [genes[:k] + [(f"blank{catalog.items[i]['cells']}", t)] + genes[k + 1:] for k, (i, t) in enumerate(genes)]
    got = lab.map(job_score, [(genes, panel, day)] + [(v, panel, day) for v in variants], 1)
    return got[0], [got[0] - x for x in got[1:]]


def position_word(genes, k, catalog):
    start = 1 + sum(catalog.items[i]["cells"] for i, _ in genes[:k])
    size = catalog.items[genes[k][0]]["cells"]
    total = sum(catalog.items[i]["cells"] for i, _ in genes)
    if start == 1:
        return POS_WORDS[0]
    if start + size - 1 >= total:
        return POS_WORDS[4]
    return POS_WORDS[1 + min(2, (start + (size - 1) // 2 - 1) * 3 // total)]


def idea_text(catalog, genes, a, b, pos):
    """主意：最要紧的一件挂哪、干什么，谁给它搭手。"""
    it = catalog.items[genes[a][0]]
    twice = sum(i == genes[a][0] for i, _ in genes) == 2
    head = f"两件{it['name']}" if twice else f"{it['name']}挂{pos}"
    tail = "" if b == a else f"；{catalog.items[genes[b][0]]['name']}给它搭手"
    return f"{head}：{it['text']}{tail}"


def record(lab, day, who, band, genes, panel, fam, k_line, foe_id):
    catalog = lab.catalog
    win, drops = autopsy(lab, genes, panel, day)
    band = next((b for b, (lo, hi) in BANDS.items() if lo <= win < hi), "弱" if win < 0.38 else "强")
    order = sorted(range(len(genes)), key=lambda k: -drops[k])
    a = order[0]
    b = next((k for k in order if genes[k][0] != genes[a][0]), a)
    an, bn = catalog.items[genes[a][0]]["name"], catalog.items[genes[b][0]]["name"]
    pos = position_word(genes, a, catalog)
    lines = RESIDENTS[who]["lines"]
    idea = idea_text(catalog, genes, a, b, pos)
    return {"id": foe_id, "day": day, "who": who, "band": band, "hint": fam,
            "idea": idea, "line": lines[k_line % len(lines)].format(a=an, b=bn, pos=pos),
            "key": [genes[a][0], genes[b][0]], "win": round(100 * win),
            "drops": {genes[k][0]: round(100 * drops[k]) for k in order[:3]},
            "items": [{"id": i, "tier": t} for i, t in genes]}


# ---------- 一天 ----------

def theme_pool(fams, ids, catalog):
    return [i for i in ids if catalog.items[i]["fam"] in fams or catalog.items[i].get("fam2") in fams]


def residents_of(day):
    if day == ECON["days"]:
        return ["封口"] * PER_DAY
    start = (day - 1) * 7
    eight = [ROTATION[(start + k) % len(ROTATION)] for k in range(PER_DAY // 2)]
    return [w for w in eight for _ in range(2)]


BAND_CYCLE = ("弱", "中", "强", "中", "弱", "强", "强", "中", "弱", "中", "强", "弱", "中", "强", "弱", "中")


def player_panel(lab, day, n=48, keep=12):
    """玩家替身，存盘；物品一变就重算。"""
    import bench as B
    name = f"panel_d{day}_{B.pool_sig()}"
    got = B.load(name)
    if got:
        return [[tuple(g) for g in x] for x in got]
    catalog, rules = lab.catalog, lab.rules
    ids = L.pool_ids(catalog)
    rng = random.Random(f"panel{day}")
    spec = (day, foe_cells(day, rules), catalog, rules, False)
    people = [make(rng, ids, None, spec) for _ in range(n)]
    foes = [make(rng, ids, None, spec) for _ in range(16)]
    scores = lab.map(job_score, [(g, foes, day) for g in people], 1)
    top = [g for _, g in sorted(zip(scores, people), key=lambda x: -x[0])[:keep]]
    B.save(name, top)
    return top


def make_day(lab, day, used, log=print):
    catalog, rules = lab.catalog, lab.rules
    ids = L.pool_ids(catalog)
    panel = player_panel(lab, day)
    out = []
    for k, who in enumerate(residents_of(day)):
        fams = RESIDENTS[who]["fams"]
        fam = fams[k % len(fams)] if who != "封口" else "憋"
        pool = theme_pool((fam,), ids, catalog)
        mix = pool + [i for i in ids if i not in pool and random.Random(k).random() < 0.15]
        rng = random.Random(f"{day}-{k}")
        fresh = [i for i in pool if i not in used] or pool
        anchor = rng.choice(fresh)
        used.add(anchor)
        spec = (day, foe_cells(day, rules), catalog, rules, False)
        cands = evolve_theme(lab, spec, mix, anchor, panel, seed=f"{day}-{k}")
        band = BAND_CYCLE[k]
        win, genes = pick_band(cands, band)
        foe_id = f"d{day}-{k + 1:02d}"
        out.append(record(lab, day, who, band, genes, panel, fam, k // 2 + k, foe_id))
        log(f"  {foe_id} {who} {band} {round(100 * win)}% {L.describe(genes, catalog)}")
    return out


def _star_side(item_id, tier):
    """这一档用的是不是★那套效果（剧情线的招按这个写）。"""
    from heavy.lab import ctx
    it = ctx()[1].items[item_id]
    star = it.get("star") or {}
    return bool(star.get("abil")) and tier >= int(star.get("tier", 3))


def _same_lineup(a, b, keys=()):
    """招里点名的件（key）都还在、用的是不是★那套也一样：招还对得上。陪衬换档、拿掉都不算变（话里提到陪衬的另由 check_foes 查）。"""
    sa = {u["id"]: _star_side(u["id"], u["tier"]) for u in a if u["id"] in keys}
    sb = {u["id"]: _star_side(u["id"], u["tier"]) for u in b if u["id"] in keys}
    return sa == sb            # 招里点名的件都还在、★那一侧没变；陪衬拿掉几件不算变


def keep_words(day, rows):
    """招（trick）和话（line）是剧情线手写的：阵容没变的照旧留着；变了的 trick 置空，记进 out/blank_tricks.json 等剧情线补。"""
    path = FOES_DIR / f"d{day}.json"
    if not path.exists():
        return rows
    old = {r["id"]: r for r in json.loads(path.read_text(encoding="utf-8"))}
    log_path = boot.OUT / "blank_tricks.json"
    blanks = json.loads(log_path.read_text(encoding="utf-8")) if log_path.exists() else {}
    for r in rows:
        o = old.get(r["id"])
        if o is None:
            continue
        r["line"] = o.get("line", r.get("line", ""))
        if _same_lineup(o["items"], r["items"], r.get("key", [])):
            r["trick"] = o.get("trick", r.get("trick", ""))
        elif o.get("trick"):
            r["trick"] = ""
            blanks[r["id"]] = {"was": o["trick"], "items": r["items"]}
    log_path.write_text(json.dumps(blanks, ensure_ascii=False, indent=1), encoding="utf-8")
    return rows


OLD_KEYS = ("win", "win_habit", "gain", "gain_twin")      # 旧尺子（Python 替身）量的，定稿只留 smart、casual


def write_day(day, rows):
    FOES_DIR.mkdir(parents=True, exist_ok=True)
    rows = [{k: v for k, v in r.items() if k not in OLD_KEYS} for r in keep_words(day, rows)]
    body = "[\n" + ",\n".join(json.dumps(r, ensure_ascii=False) for r in rows) + "\n]\n"
    (FOES_DIR / f"d{day}.json").write_text(body, encoding="utf-8", newline="\n")


# ---------- 检查 ----------

def check_all(catalog, rules):
    bad, count = [], {}
    for path in sorted(FOES_DIR.glob("d*.json")):
        rows = json.loads(path.read_text(encoding="utf-8"))
        for r in rows:
            day = r["day"]
            count[day] = count.get(day, 0) + 1
            genes = [(u["id"], u["tier"]) for u in r["items"]]
            missing = [i for i, _ in genes if i not in catalog.items or i in boot.EXCLUDED]
            if missing:
                bad.append(f"{path.name} {r['id']}：物品不在池子里 {missing}")
                continue
            cells = sum(catalog.items[i]["cells"] for i, _ in genes)
            if cells > (rules.cells_by_day[day - 1] if "pts_pct" in r else foe_cells(day, rules)):
                bad.append(f"{path.name} {r['id']}：{cells} 格，超过当天 {foe_cells(day, rules)} 格")
            cap = budget(day, cells, rules)
            if "pts_pct" in r:      # 第 3–6 晚带招的住户按 tier_points 的百分比给份额（tricks.py）
                cap = L.tier_points(day, rules) * r["pts_pct"] // 100
            if cost(genes, catalog) > max(cap, cells * ECON["tier_cost"][0]):
                bad.append(f"{path.name} {r['id']}：升档份额超了")
    for day in range(1, ECON["days"] + 1):
        if count.get(day, 0) < 15:
            bad.append(f"第 {day} 天只有 {count.get(day, 0)} 套，要 15 套以上")
    return bad, count


def repair(catalog):
    """物品被删或改名后，缺的那件换成同族同格数的一件（按编号排第一个没用过的），档次不变。"""
    from heavy import lineups as L2
    ids = sorted(L2.pool_ids(catalog))
    fixed = []
    paths = sorted(FOES_DIR.glob("d*.json")) + [FOES_DIR / "wild.json"]
    for path in paths:
        if not path.exists():
            continue
        rows = json.loads(path.read_text(encoding="utf-8"))
        for r in rows:
            groups = r["by_day"].values() if "by_day" in r else [r["items"]]
            for items in groups:
                have = {u["id"] for u in items}
                for u in items:
                    if u["id"] in catalog.items and u["id"] not in boot.EXCLUDED:
                        continue
                    size = _old_cells(u["id"])
                    fam = r.get("fam") or r.get("hint")
                    pick = next((i for i in ids if catalog.items[i]["cells"] == size and i not in have
                                 and fam in (catalog.items[i]["fam"], catalog.items[i].get("fam2"))), None)
                    pick = pick or next(i for i in ids if catalog.items[i]["cells"] == size and i not in have)
                    fixed.append(f"{path.name} {r['id']}：{u['id']} → {pick}")
                    u["id"] = pick
                    have.add(pick)
        body = "[\n" + ",\n".join(json.dumps(x, ensure_ascii=False) for x in rows) + "\n]\n"
        path.write_text(body, encoding="utf-8", newline="\n")
    return fixed


def _old_cells(item_id):
    """被删掉的物品原来几格：从 git 历史里找，找不到当一格。"""
    import subprocess
    got = subprocess.run(["git", "log", "-p", "-S", f'"id":"{item_id}"', "--", "data/items"], cwd=boot.ROOT,
                         capture_output=True, text=True, encoding="utf-8")
    import re
    m = re.search(r'"id":"' + item_id + r'","name":"[^"]*","cells":(\d)', got.stdout or "")
    return int(m.group(1)) if m else 1


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("cmd", choices=("make", "check", "repair"))
    parser.add_argument("--days", default="1,2,3,4,5,6,7,8")
    parser.add_argument("--procs", type=int, default=5)
    args = parser.parse_args()
    days = [int(x) for x in args.days.split(",")]
    if args.cmd == "repair":
        from heavy.lab import ctx
        print("\n".join(repair(ctx()[1])) or "没有要修的")
        return 0
    if args.cmd == "check":
        from heavy.lab import ctx
        rules, catalog = ctx()
        bad, count = check_all(catalog, rules)
        print("各天套数：", count)
        print("\n".join(bad) or "全部摆得上")
        return 1 if bad else 0
    import bench as B
    with B.open_lab(args.procs) as lab:
        used = set()
        for path in FOES_DIR.glob("d*.json"):
            if int(path.stem[1:]) not in days:
                used.update(r["key"][0] for r in json.loads(path.read_text(encoding="utf-8")))
        for day in days:
            write_day(day, make_day(lab, day, used))
            print(f"第 {day} 天写好了", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
