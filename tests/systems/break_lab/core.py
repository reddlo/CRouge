"""拆台实验台：快照里的原型 + 只用引擎认得的物品。"""
import sys, json, random, statistics, os
from pathlib import Path
HERE = Path(__file__).resolve().parent
SNAP = Path(os.environ.get("RB_SNAP", str(HERE.parent.parent.parent)))
sys.path.insert(0, str(SNAP / "tools" / "proto"))
from heavy import lineups as L, targets
from heavy.engine import run_battle
from heavy.formula import Catalog, load_json, PRICES
from heavy.rules import RULES, DATA
from heavy.actions import ACTIONS
from heavy.triggers import TRIGGERS, CONDITIONS
import heavy.triggers as TT
KEEP = {"poluo": "bie.json", "shuipiao": "yi.json"}
# 板材要的 seg_fall：己方有块落到这一段（02 第 19 节、req-sys）
def _seg_fall(u, e):
    return e.side == u.side and e.pile is not None and e.pile[1] in u.segs
TRIGGERS.setdefault("seg_fall", ("fall", _seg_fall))

def raw_items():
    seen, out = {}, []
    dup = {}
    for p in sorted((DATA / "items").glob("*.json")):
        for it in load_json("items/" + p.name):
            dup.setdefault(it["id"], []).append((p.name, it))
    for k, v in dup.items():
        if len(v) > 1:
            v = [x for x in v if x[0] == KEEP.get(k)]
            if not v: continue
        out.append(v[0][1])
    return out + load_json("blanks.json")

def supported(it):
    names = []
    src = [it.get("abil", [])] + ([it["star"]["abil"]] if it.get("star", {}).get("abil") else [])
    for abil in src:
        for ab in abil:
            if ab["on"] != "full" and ab["on"] not in TRIGGERS: return False
            c = ab.get("if", [])
            for x in (c if isinstance(c, list) else [c]):
                if x not in CONDITIONS: return False
            for a in ab["do"]:
                if a["a"] not in ACTIONS: return False
                if a.get("pile") and a["pile"] != "ev" and not isinstance(a["pile"], dict): return False
    return True

ITEMS = [i for i in raw_items() if supported(i)]
def catalog(rules=RULES):
    c = Catalog(ITEMS, PRICES, rules)
    ok = []
    probe = {"cells": 9, "money": 3, "ctx": {}, "items": [{"id": "gundan", "tier": 0, "cell": 1}]}
    for it in ITEMS:
        try:
            for t in (0, 3):
                s = {"cells": 9, "money": 3, "ctx": {}, "items": [{"id": "gundan", "tier": 1, "cell": 1}, {"id": it["id"], "tier": t, "cell": 2}, {"id": "gundan", "tier": 1, "cell": 6}]}
                run_battle(s, probe, 300, c, rules)
            ok.append(it["id"])
        except Exception:
            pass
    c.ok = [i for i in ok if c.items[i].get("main") != "白板"]
    return c
if __name__ == "__main__":
    c = catalog()
    print(len(ITEMS), len(c.ok))
