"""功能系统线：拿原型真打「想把游戏玩坏」的阵容。

先用 Godot 把 tests/systems/combos.json 照真规则装好、拼成阵容：
  Godot_console --headless --path . --script res://tests/systems/dump_combos.gd
再跑：
  py -3 -X utf8 tools/proto/ext/systems.py            打全部
  py -3 -X utf8 tools/proto/ext/systems.py 3 5        只打第 3、5 套
  py -3 -X utf8 tools/proto/ext/systems.py var        打拆因子的那批（dump_combos.gd -- var 先导出）

每套和「同样的物品、去掉一切系统改动」的白阵容各打一遍同一批对手：
当天的演化强阵容 24 套 + 随机阵容 40 套，左右各打一次。
换过件的物品带着 Assemble 现拼的 def，这里注册成物品表里的一件新东西再上架。
req-sys.json 里的新零件原型还没有，带着的那条不生效（输出里会列出来）。
"""
import json
import random
import statistics
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))

from heavy import lineups as L                      # noqa: E402
from heavy.engine import run_battle                  # noqa: E402
from heavy.formula import load_catalog               # noqa: E402
from heavy.rules import RULES                        # noqa: E402

ROOT = HERE.parent.parent.parent
BUILT = ROOT / "tests" / "systems" / "combos_built.json"
EVOLVED = HERE.parent / "evolved.json"
RANDOM_N = 40


def register(catalog, side, tag):
    """带 def 的物品注册成新编号；返回原型能吃的一边阵容和用到的新零件。"""
    items, needs = [], set()
    for k, it in enumerate(side["items"]):
        placed = {key: v for key, v in it.items() if key not in ("def", "needs")}
        if it.get("def"):
            d = dict(it["def"])
            d["id"] = f'{it["id"]}~{tag}{k}'
            catalog.items[d["id"]] = d
            placed["id"] = d["id"]
        needs |= set(it.get("needs", []))
        items.append(placed)
    return items, needs


def make_side(items, day, mods=None):
    side = {"cells": RULES.cells_by_day[day - 1], "money": L.money(day), "ctx": L.context(day), "items": items}
    return side


def opponents(day, catalog):
    evo = json.loads(EVOLVED.read_text(encoding="utf8"))[str(day)]
    foes = [L.to_side([tuple(g) if g else None for g in genes], day, RULES, catalog) for rnd in evo for genes in rnd]
    rng = random.Random(day * 1000 + 7)
    ids = L.pool_ids(catalog)
    for _ in range(RANDOM_N):
        genes = L.random_genes(rng, day, catalog, ids, RULES)
        foes.append(L.to_side(genes, day, RULES, catalog))
    return foes


def duel(me, foe, day, catalog, mods):
    """左右各打一次，返回两次的 (我赢?, 拍数, 原因, 日志统计)。"""
    line = RULES.water_line[day - 1]
    out = []
    for left in (True, False):
        a, b = (dict(me), dict(foe)) if left else (dict(foe), dict(me))
        mine = 0 if left else 1
        if mods.get("foe_calls_need"):
            (b if left else a)["calls_need"] = mods["foe_calls_need"]
        r = run_battle(a, b, line, catalog, RULES, log=True)
        caps = sum(1 for e in r.events if e["k"] == "到头")
        reacts = [e["t"] // 10 for e in r.events if e["k"] == "应" and e["s"].startswith(f"{mine}:")]
        busiest = max((reacts.count(s) for s in set(reacts)), default=0)
        out.append((r.winner == mine, r.winner == 1 - mine, r.ticks, r.reason, caps, busiest))
    return out


def summarize(rows):
    n = len(rows)
    wins = sum(r[0] for r in rows)
    losses = sum(r[1] for r in rows)
    ticks = [r[2] for r in rows]
    won_ticks = [r[2] for r in rows if r[0]]
    return {
        "胜": round(100 * wins / n), "负": round(100 * losses / n),
        "中位秒": round(statistics.median(ticks) / 10, 1),
        "10秒内赢": round(100 * sum(t <= 100 for t in won_ticks) / n),
        "最快赢秒": round(min(won_ticks) / 10, 1) if won_ticks else None,
        "超34秒": round(100 * sum(t > 340 for t in ticks) / n),
        "雨停": round(100 * sum(r[3] == "雨停" for r in rows) / n),
        "到头/场": round(sum(r[4] for r in rows) / n, 1),
        "最忙一秒应": max(r[5] for r in rows),
    }


def run_combo(c, idx):
    catalog = load_catalog()
    day = c["day"]
    me_items, needs = register(catalog, c["me"], f"m{idx}_")
    base_items, _ = register(catalog, c["base"], f"b{idx}_")
    foes = opponents(day, catalog)
    me, base = make_side(me_items, day), make_side(base_items, day)
    mods = c["me"].get("mods", {})
    got = [x for f in foes for x in duel(me, f, day, catalog, mods)]
    ref = [x for f in foes for x in duel(base, f, day, catalog, {})]
    return {"套": c["name"], "想玩坏": c["break"], "天": day, "不合法": c["illegal"],
            "新零件没生效": sorted(needs), "改了": summarize(got), "白的": summarize(ref)}


def main(argv):
    path = BUILT
    if argv and argv[0] == "var":
        path, argv = BUILT.with_name("combos_var_built.json"), argv[1:]
    combos = json.loads(path.read_text(encoding="utf8"))
    pick = [int(a) for a in argv] or range(1, len(combos) + 1)
    for i in pick:
        res = run_combo(combos[i - 1], i)
        print(json.dumps(res, ensure_ascii=False))


if __name__ == "__main__":
    main(sys.argv[1:])
