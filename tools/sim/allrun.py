"""全部预制阵容自动跑一遍：住户（data/foes/d*.json）和野物（wild.json 的 by_day），一条报错都不许有。

  py -3 -X utf8 tools/sim/allrun.py           Python 原型跑，写 tools/sim/out/allrun_cases.json
  然后  Godot_console --headless --path . --script res://tools/sim/allrun.gd
                                              GDScript 规则层逐场跑，比胜负和拍数

每套打三套当天的贪心阵容，左右各一场。住户摆满它自己的格子，玩家满格。
"""
import json
import sys
import traceback

import boot  # noqa: F401
from boot import OUT
import bench as B
from foes import FOES_DIR
from heavy.engine import run_battle
from heavy.lab import ctx


def side(genes, day, rules, catalog):
    cell, items = 1, []
    for i, t in genes:
        items.append({"id": i, "tier": t, "cell": cell})
        cell += catalog.items[i]["cells"]
    from heavy.lineups import context, money
    return {"cells": rules.cells_by_day[day - 1], "money": money(day), "ctx": context(day), "items": items}


def lineups():
    for path in sorted(FOES_DIR.glob("d*.json")):
        for r in json.loads(path.read_text(encoding="utf-8")):
            yield r["id"], r["day"], [(u["id"], u["tier"]) for u in r["items"]]
    wild = FOES_DIR / "wild.json"
    if wild.exists():
        for r in json.loads(wild.read_text(encoding="utf-8")):
            for day, items in r["by_day"].items():
                yield f"{r['id']}@{day}", int(day), [(u["id"], u["tier"]) for u in items]


def main():
    rules, catalog = ctx()
    players = {}
    cases, errors = [], []
    with B.open_lab(4) as lab:
        for day in range(1, 9):
            players[day] = B.greedy(lab, day, 24, seed=day * 100)[:3]
    for name, day, genes in lineups():
        missing = [i for i, _ in genes if i not in catalog.items]
        if missing:
            errors.append(f"{name}：物品不在表里 {missing}")
            continue
        foe = side(genes, day, rules, catalog)
        for p in players[day]:
            me = side(p, day, rules, catalog)
            for a, b in ((me, foe), (foe, me)):
                opts = {"line": rules.water_line[day - 1]}
                if day == 8 and name.startswith("d8"):
                    opts["nails"] = 4
                try:
                    r = run_battle(a, b, opts["line"], catalog, rules, nails=opts.get("nails", 0))
                except Exception:      # 报清楚是哪一套，不吞
                    errors.append(f"{name}：原型报错 {traceback.format_exc(limit=1).strip().splitlines()[-1]}")
                    continue
                if r.ticks <= 0:
                    errors.append(f"{name}：0 拍就结束")
                cases.append({"name": name, "me": a, "foe": b, "opts": opts, "winner": r.winner, "ticks": r.ticks})
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "allrun_cases.json").write_text(json.dumps({"cases": cases}, ensure_ascii=False), encoding="utf-8")
    print(f"原型：{len(cases)} 场，报错 {len(errors)} 条")
    print("\n".join(errors))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
