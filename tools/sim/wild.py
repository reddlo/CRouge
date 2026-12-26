"""小板野物 40 种 → data/foes/wild.json。

  py -3 -X utf8 tools/sim/wild.py make
  py -3 -X utf8 tools/sim/wild.py check

每种一个花招：一件「花招件」摆两件，其余从同族挑，演化到对玩家替身（见 foes.py）赢三成上下（小板是练手的）。
格子 = 当晚对手少一格，份额七成（economy.json 的 wild_cells_minus、wild_tier_pct）。
档内两天各存一套 by_day。战利品：花招件一件（当天摊上常见的档次）、阵容里另一件，外加 wild_money。
"""
import argparse
import json
import random
import sys

import boot
from foes import FOES_DIR, ECON, budget, cost, evolve_theme, foe_cells, pick_band, player_panel, theme_pool
from heavy import lineups as L
from wild_text import BRACKETS, WILDS

LOOT_TIER = {1: 0, 2: 0, 3: 1, 4: 1, 5: 1, 6: 2, 7: 2, 8: 2}
TARGET = "弱"


def trick_pool(fam, rule, ids, catalog):
    pool = theme_pool((fam,), ids, catalog)
    hit = [i for i in pool
           if ("tag" not in rule or rule["tag"] in catalog.items[i]["tags"])
           and ("main" not in rule or catalog.items[i]["main"] == rule["main"])
           and ("cells" not in rule or catalog.items[i]["cells"] == rule["cells"])]
    return hit or pool


def one_day(lab, day, pool, anchor, panel, seed):
    catalog, rules = lab.catalog, lab.rules
    spec = (day, foe_cells(day, rules, wild=True), catalog, rules, True)
    cands = evolve_theme(lab, spec, pool, anchor, panel, seed=seed, pop=16, gens=6)
    twice = [c for c in cands if sum(i == anchor for i, _ in c[1]) == 2] or cands
    return pick_band(twice, TARGET)


def make_all(lab, log=print):
    catalog = lab.catalog
    ids = L.pool_ids(catalog)
    used, out = set(), []
    for k, (wid, name, line, fam, rule) in enumerate(WILDS):
        days = BRACKETS[k // 10]
        rng = random.Random(wid)
        tricks = trick_pool(fam, rule, ids, catalog)
        anchor = rng.choice([i for i in tricks if i not in used] or tricks)
        used.add(anchor)
        pool = theme_pool((fam,), ids, catalog)
        by_day, wins = {}, {}
        for day in days:
            panel = player_panel(lab, day)
            win, genes = one_day(lab, day, pool, anchor, panel, f"w{wid}-{day}")
            by_day[str(day)] = [{"id": i, "tier": t} for i, t in genes]
            wins[str(day)] = round(100 * win)
        it = catalog.items[anchor]
        other = [u["id"] for u in by_day[str(days[0])] if u["id"] != anchor]
        loot = [{"id": anchor, "tier": LOOT_TIER[days[0]]}]
        if other:
            loot.append({"id": rng.choice(other), "tier": LOOT_TIER[days[0]]})
        out.append({"id": wid, "name": name, "line": line, "fam": fam, "days": list(days),
                    "trick": f"两件{it['name']}：{it['text']}", "key": anchor, "win": wins,
                    "by_day": by_day, "loot": loot, "money": ECON["wild_money"][days[0] - 1]})
        log(f"  {name} 第{days[0]}–{days[1]}天 {it['name']}×2 胜率 {wins}")
    return out


def check(catalog, rules):
    bad = []
    rows = json.loads((FOES_DIR / "wild.json").read_text(encoding="utf-8"))
    if len(rows) != 40:
        bad.append(f"野物 {len(rows)} 种，要 40 种")
    for r in rows:
        for day, items in r["by_day"].items():
            genes = [(u["id"], u["tier"]) for u in items]
            miss = [i for i, _ in genes if i not in catalog.items or i in boot.EXCLUDED]
            if miss:
                bad.append(f"{r['name']} 第{day}天：物品不在池子里 {miss}")
                continue
            cells = sum(catalog.items[i]["cells"] for i, _ in genes)
            if cells > foe_cells(int(day), rules, wild=True):
                bad.append(f"{r['name']} 第{day}天：{cells} 格超了")
            if cost(genes, catalog) > max(budget(int(day), cells, rules, wild=True), cells * ECON["tier_cost"][0]):
                bad.append(f"{r['name']} 第{day}天：份额超了")
        for u in r["loot"]:
            if u["id"] not in catalog.items or u["id"] in boot.EXCLUDED:
                bad.append(f"{r['name']}：战利品 {u['id']} 不在池子里")
    return bad


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("cmd", choices=("make", "check"))
    parser.add_argument("--procs", type=int, default=8)
    args = parser.parse_args()
    if args.cmd == "check":
        from heavy.lab import ctx
        rules, catalog = ctx()
        bad = check(catalog, rules)
        print("\n".join(bad) or "40 种全部摆得上")
        return 1 if bad else 0
    import bench as B
    with B.open_lab(args.procs) as lab:
        rows = make_all(lab)
    FOES_DIR.mkdir(parents=True, exist_ok=True)
    body = "[\n" + ",\n".join(json.dumps(r, ensure_ascii=False) for r in rows) + "\n]\n"
    (FOES_DIR / "wild.json").write_text(body, encoding="utf-8", newline="\n")
    print("写好了 data/foes/wild.json")
    return 0


if __name__ == "__main__":
    sys.exit(main())
