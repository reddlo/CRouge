"""和 GDScript 规则层逐行核对用的随机对局。

py -3 -m heavy.crosscheck [--n 2400] [--seed 7]      生成 tests/rules/cross_cases.json（阵容 + 原型日志的 md5）
py -3 -m heavy.crosscheck --show K                   打印第 K 场原型的规范日志，和 GDScript 那份 diff

阵容是随机货，再随机拨上第 19 节的全部开关、铺板材、把几件换成现拼的 def（模拟换件），
这样两份实现的每个分支都走得到。GDScript 那边由 tests/rules/run.gd 读这个文件逐场比 md5。
"""
import argparse
import copy
import hashlib
import json
import random
import sys

from . import lineups as L
from .engine import run_battle
from .lab import ctx, random_set
from .log import canon_text
from .rules import FIXTURES, ROOT

OUT = ROOT / "tests" / "rules" / "cross_cases.json"

# 测试用板材：不接雨的物品，覆盖开场、每两秒、姿态、滚、掉水、数数、涨水这些触发
PLANKS = [
    {"id": "t_caodian", "name": "草垫", "cells": 1, "secs": 6, "rain": "none", "tags": "",
     "abil": [{"on": "start", "do": [{"a": "fall", "shape": "方", "share": 100}]}]},
    {"id": "t_qiban", "name": "气板", "cells": 1, "secs": 3, "rain": "none", "tags": "",
     "abil": [{"on": "tick2", "do": [{"a": "gas", "side": "opp", "seg": "tip", "share": 100}]}]},
    {"id": "t_dimen", "name": "低门", "cells": 1, "secs": 5, "rain": "none", "tags": "",
     "abil": [{"on": "low", "do": [{"a": "fall", "shape": "圆", "share": 100}]}]},
    {"id": "t_gaoqiang", "name": "高墙", "cells": 1, "secs": 5, "rain": "none", "tags": "",
     "abil": [{"on": "high", "do": [{"a": "push", "pile": {"side": "opp", "seg": "away"}, "share": 100}]}]},
    {"id": "t_yanban", "name": "沿板", "cells": 1, "secs": 4, "rain": "none", "tags": "沿",
     "abil": [{"on": "roll_opp", "do": [{"a": "fall", "shape": "软", "share": 100}]}]},
    {"id": "t_luoshui", "name": "落水板", "cells": 1, "secs": 4, "rain": "none", "tags": "",
     "abil": [{"on": "sink_own", "max": 3, "do": [{"a": "fall", "shape": "方", "share": 100}]}]},
    {"id": "t_duanban", "name": "断板", "cells": 1, "secs": 6, "rain": "none", "tags": "",
     "abil": [{"on": "call_opp", "nth": 2, "max": 1, "do": [{"a": "cut", "v": 10}]}]},
    {"id": "t_zhangban", "name": "涨板", "cells": 1, "secs": 5, "rain": "none", "tags": "",
     "abil": [{"on": "rise", "do": [{"a": "arm_up", "seg": "here", "ticks": 60, "share": 100}]}]},
    {"id": "t_feiban", "name": "肥板", "cells": 1, "secs": 6, "rain": "none", "tags": "",
     "abil": [{"on": "tick2", "if": "not_low", "do": [{"a": "boost_all", "who": "outs3", "share": 100}]}]},
    {"id": "t_jianban", "name": "尖板", "cells": 1, "secs": 4, "rain": "none", "tags": "尖",
     "abil": [{"on": "sink_any", "mod": [3, 1], "do": [{"a": "knock", "pile": {"side": "opp", "seg": "tip"},
                                                         "share": 100}]}]},
    {"id": "t_hukou", "name": "糊口板", "cells": 1, "secs": 6, "rain": "none", "tags": "",
     "abil": [{"on": "flat", "max": 2, "do": [{"a": "goo", "who": "opp_fast1", "share": 100}]}]},
    {"id": "t_luoduan", "name": "落段板", "cells": 1, "secs": 5, "rain": "none", "tags": "",
     "abil": [{"on": "seg_fall", "do": [{"a": "nail", "pile": {"side": "own", "seg": "here"}, "share": 100}]}]},
    {"id": "t_huiban", "name": "回板", "cells": 1, "secs": 5, "rain": "none", "tags": "",
     "abil": [{"on": "cross_in", "do": [{"a": "grow", "share": 60}, {"a": "nail", "pile": "ev", "share": 40}]}]},
]

TAGS = "沿尖招盖容"


def _syn(sid, name, secs, abil, rain=None, cells=1, tags="方"):
    d = {"id": sid, "name": name, "cells": cells, "secs": secs, "tags": tags, "abil": abil}
    if rain:
        d["rain"] = rain
    return d


# 物品表里还没有物品用到的零件，拿现拼的小件补覆盖（只在核对里用）
SYNTH = [
    _syn("s_deepen", "加深", 4, [{"on": "call_opp", "nth": 1, "max": 1, "do": [{"a": "deepen", "v": 1}]},
                                {"on": "full", "do": [{"a": "fall", "shape": "方", "share": 100}]}]),
    _syn("s_prop", "撑着", 5, [{"on": "start", "do": [{"a": "prop", "v": 20}]},
                              {"on": "full", "do": [{"a": "fall", "shape": "方", "share": 100}]}]),
    _syn("s_pin", "按住", 4, [{"on": "full", "do": [{"a": "pin", "seg": "here", "ticks": 40}]}]),
    _syn("s_pin_opp", "按对面", 5, [{"on": "full", "do": [{"a": "pin", "side": "opp", "seg": "tip", "ticks": 30},
                                                        {"a": "fall", "shape": "圆", "share": 100}]}]),
    _syn("s_weaken", "压轻", 4, [{"on": "full", "do": [{"a": "weaken", "who": "front", "v": 20}]}]),
    _syn("s_drift", "吹气", 3, [{"on": "full", "do": [{"a": "gas", "seg": "near", "share": 50},
                                                    {"a": "gas_drift", "share": 50}]}]),
    _syn("s_fall_as", "跟形", 3, [{"on": "full", "do": [{"a": "fall_as", "share": 100}]}]),
    _syn("s_front_light", "看水", 4, [{"on": "full", "if": "front_light", "do": [{"a": "fall", "shape": "方", "share": 100}]}]),
    _syn("s_counting", "趁数", 5, [{"on": "tick2", "if": "counting_me", "do": [{"a": "fall", "shape": "圆", "share": 100}]},
                                  {"on": "full", "do": [{"a": "fall", "shape": "方", "share": 60}]}]),
    _syn("s_gas_keep", "憋住", 4, [{"on": "start", "do": [{"a": "trait", "k": "gas_keep"}]},
                                  {"on": "full", "do": [{"a": "gas", "share": 100}]}]),
    _syn("s_lid_rain", "盖着接", 4, [{"on": "start", "do": [{"a": "trait", "k": "lid_rain"}]},
                                   {"on": "full", "do": [{"a": "lid", "who": "opp_fast1", "share": 100}]}]),
    _syn("s_fish_any", "乱捞", 5, [{"on": "start", "do": [{"a": "trait", "k": "fish_any"}]},
                                  {"on": "full", "do": [{"a": "fish", "share": 100}, {"a": "knock", "pile": {"side": "opp"}, "share": 50}]}]),
    _syn("s_dump_own", "跟着倒", 5, [{"on": "full", "do": [{"a": "stash", "share": 100}]},
                                    {"on": "dump_own", "do": [{"a": "dump", "shape": "圆"}]},
                                    {"on": "tick2", "if": "has_stash", "mod": [3, 1], "do": [{"a": "dump"}]}]),
 _syn("s_count_opp", "看对面", 4, [{"on": "tick2", "if": "counting_opp", "do": [{"a": "deepen", "side": "opp", "v": 1}]},
                                   {"on": "full", "do": [{"a": "fall", "shape": "方", "share": 100}]}]),
    _syn("s_rush_opp", "帮倒忙", 4, [{"on": "call_opp", "nth": 1, "do": [{"a": "rush", "side": "opp", "v": 5}]},
                                   {"on": "full", "do": [{"a": "fall", "shape": "方", "share": 100}]}]),
    _syn("s_hand_pull", "收账", 4, [{"on": "full", "do": [{"a": "hand", "who": "sides", "pull": 1, "share": 100},
                                                        {"a": "puff", "seg": "tip"}]}]),
    _syn("s_goo_any", "看糊", 4, [{"on": "goo_any", "do": [{"a": "fall", "shape": "软", "share": 40}]},
                                 {"on": "full", "do": [{"a": "goo", "who": "opp_fast1", "share": 60}]}]),
    _syn("s_unlid_own", "看揭", 4, [{"on": "unlid_own", "do": [{"a": "fall", "shape": "方", "share": 40}]},
                                   {"on": "full", "do": [{"a": "lid", "who": "front", "share": 60}]}]),
    _syn("s_rush", "急", 3, [{"on": "tick2", "if": "counting_me", "do": [{"a": "rush", "v": 5}]},
                            {"on": "full", "if": "opp_heavier", "do": [{"a": "fall", "shape": "方", "share": 100}]}]),
    _syn("s_water_full", "憋着", 4, [{"on": "front_fall", "if": "water_full", "do": [{"a": "fall", "shape": "方", "share": 100}]},
                                    {"on": "tick2", "if": ["water_full", "front_empty"], "do": [{"a": "fall", "shape": "圆", "share": 100}]}],
         rain="hold"),
    {**_syn("s_dry", "头回空", 3, [{"on": "full", "do": [{"a": "fall", "shape": "方", "share": 100}]}]), "dry": 1},
    {**_syn("s_fade", "越落越轻", 3, [{"on": "full", "do": [{"a": "fall", "shape": "圆", "share": 100}]}]), "fade": 20},
    _syn("s_out_empty", "怕挤", 4, [{"on": "full", "if": "out_empty",
                                    "do": [{"a": "fall", "shape": "方", "share": 100}]}]),
    _syn("s_inward", "往里落", 3, [{"on": "full", "do": [{"a": "fall", "shape": "方", "seg": "inward", "share": 100}]}]),
    _syn("s_seg_fall", "听段", 5, [{"on": "seg_fall", "do": [{"a": "fall", "shape": "软", "share": 40}]},
                                  {"on": "full", "do": [{"a": "fall", "shape": "方", "share": 60}]}]),
    _syn("s_shake", "摇篮", 4, [{"on": "full", "do": [{"a": "shake", "who": "sides", "v": 60}]},
                               {"on": "break_opp", "do": [{"a": "shake", "who": "self", "v": 40}]}], cells=2),
]
SYNTH_BY_ID = {d["id"]: d for d in SYNTH}


def _def_from(rng, catalog, a_id, b_id):
    """现拼一件：A 的身子和口，B 的底（第一个口的 do 换成 B 的）。"""
    a, b = catalog.items[a_id], catalog.items[b_id]
    d = copy.deepcopy(a)
    d["id"] = f"def_{a_id}_{b_id}"
    d["name"] = a["name"][:2] + b["name"][-1]
    first = {k: v for k, v in a["abil"][0].items() if k != "do"}
    first["do"] = copy.deepcopy(b["abil"][0]["do"])
    d["abil"] = [first] + copy.deepcopy(a["abil"][1:])
    if rng.random() < 0.5:
        d.pop("star", None)
    return d


def _spice_item(rng, placed, catalog, ids):
    it = placed.get("def") or catalog.items[placed["id"]]
    extra = {}
    if rng.random() < 0.12 and "def" not in placed:
        b_id = rng.choice(ids)
        extra["def"] = _def_from(rng, catalog, placed["id"], b_id)
    if it["cells"] > 1 and rng.random() < 0.3:
        small = [i for i in ids if catalog.items[i]["cells"] < it["cells"]]
        inner = {"id": rng.choice(small), "tier": rng.randrange(2)}
        if rng.random() < 0.2:
            inner["def"] = _def_from(rng, catalog, inner["id"], rng.choice(ids))
            inner["def"]["cells"] = catalog.items[inner["id"]]["cells"]
        extra["inner"] = inner
    for key, gen in (("nailed", lambda: True), ("split", lambda: True),
                     ("start_water", lambda: rng.choice(("full", 500, 2500))),
                     ("belly", lambda: rng.choice((108, 130, 175))), ("plank", lambda: rng.choice((110, 160))),
                     ("pct", lambda: rng.choice((8, 15, 40))), ("speed", lambda: rng.choice((10, 20, 60))),
                     ("flat", lambda: rng.choice((2, 5, 11))), ("tags", lambda: rng.choice(TAGS)),
                     ("ctx", lambda: {"nights": rng.randrange(5), "delivered": rng.randrange(4)})):
        if rng.random() < 0.08:
            extra[key] = gen()
    for key, values in SWITCHES.items():
        if rng.random() < 0.05:
            extra[key] = rng.choice(values)
            if key in ("owe_until", "owe_bonus"):
                extra["owe"] = 1
    return {**placed, **extra}


def _spice_side(rng, side, catalog, ids):
    side = {**side, "items": [_spice_item(rng, p, catalog, ids) for p in side["items"]]}
    if rng.random() < 0.5:
        side["planks"] = [{"id": pl["id"], "seg": rng.randrange(1, 4), "tier": rng.randrange(4), "def": pl}
                          for pl in rng.sample(PLANKS, rng.randrange(1, 4))]
        if rng.random() < 0.4:                 # 包袱皮：那段肚子空着的落块多几成
            side["planks"].append({"id": "baofupi", "seg": rng.randrange(1, 4), "tier": 1, "empty_belly_pct": 20,
                                   "def": {"id": "baofupi", "name": "包袱皮", "cells": 1, "secs": 6, "rain": "none",
                                           "tags": "", "abil": []}})
    if rng.random() < 0.15:
        side["calls_need"] = 4
    if rng.random() < 0.1:
        side["arms"] = rng.choice(([2, 3, 4], [1, 1, 2]))
    if rng.random() < 0.12:
        side["call_ticks"] = rng.choice((0, 8, 12))
    if rng.random() < 0.15:
        side["money"] = rng.randrange(0, 26)
    return side


# 功能系统的开关（第 19 节），_spice_item 随机拨
SWITCHES = {
    "dry": (1, 2), "owe": (1, 2), "owe_until": ("out",), "leak_in": (20, 50), "quiet": (True,), "mute": (True,),
    "aloof": ("out", "both"), "bridge": (True,), "backflow": (True,), "free_call": (5, 10), "pass_water": (True,),
    "no_leak": (True,), "guard_seg": (True,), "guard": (20, "always"), "fixed_weight": (True,),
    "shape_heavy": (True,), "fade": (10, 25), "split_out": (True,), "owe_bonus": (50,), "inner_pct": (80, 160),
    "quest": (True,),
}


def features(item):
    """一件物品用到了哪些零件：动作、触发、条件、落点、按什么算、物品目标、动作开关。"""
    out = set()
    for ab in item["abil"] + (item.get("star") or {}).get("abil", []):
        out.add("on:" + ab["on"])
        conds = ab.get("if", [])
        out.update("if:" + c for c in (conds if isinstance(conds, list) else [conds]))
        for act in ab["do"]:
            out.add("a:" + act["a"])
            for key in ("seg", "per", "who", "from", "set", "k", "side"):
                if isinstance(act.get(key), str):
                    out.add(f"{key}:{act[key]}")
            for key in ("keep", "pull", "over", "slip", "use"):
                if key in act:
                    out.add("p:" + key)
    return out


def _feature(genes, item_id, day, catalog):
    """把一套货里某一格换成指定的物品（格数一样的优先，不然拿大的换、空出来的留空）。"""
    size = catalog.items[item_id]["cells"]
    for k, g in enumerate(genes):
        if g and catalog.items[g[0]]["cells"] == size:
            return genes[:k] + [(item_id, g[1])] + genes[k + 1:]
    for k, g in enumerate(genes):
        if g and catalog.items[g[0]]["cells"] > size:
            pad = [None] * (catalog.items[g[0]]["cells"] - size)
            return genes[:k] + [(item_id, g[1])] + pad + genes[k + 1:]
    return genes


def make_case(k, seed, featured=None):
    rules, catalog = ctx()
    rng = random.Random(f"x{seed}-{k}")
    day = rng.randrange(1, 9)
    ids = L.pool_ids(catalog)
    ga, gb = random_set(seed * 100000 + k, day, 2, catalog, rules)
    if featured and featured not in SYNTH_BY_ID:   # 补覆盖：两边各塞一件用到冷门零件的
        ga = _feature(ga, featured, day, catalog)
        gb = _feature(gb, rng.choice(ids), day, catalog)
    if featured in SYNTH_BY_ID:                # 现拼的小件：换掉我这边一件同样格数的白板（按格数让位，不撞格）
        ga = _feature(ga, f"blank{SYNTH_BY_ID[featured]['cells']}", day, catalog)
    a, b = (L.to_side(g, day, rules, catalog) for g in (ga, gb))
    if featured in SYNTH_BY_ID:
        a = _with_synth(a, SYNTH_BY_ID[featured])
    if k % 4:                                  # 四场里三场拨开关，一场是原样的随机货
        a, b = _spice_side(rng, a, catalog, ids), _spice_side(rng, b, catalog, ids)
    opts = {"line": rules.water_line[day - 1]}
    if k % 9 == 0:
        opts["nails"] = rng.choice((2, 4, 8))
    if k % 11 == 0:
        opts["call_ticks"] = 12
    return a, b, opts


def _with_synth(side, d):
    items = list(side["items"])
    for k, p in enumerate(items):
        if p["id"] == f"blank{d['cells']}":
            items[k] = {**p, "id": d["id"], "def": d}
            break
    return {**side, "items": items}


def fight(a, b, opts):
    rules, catalog = ctx()
    return run_battle(a, b, opts["line"], catalog, rules, nails=opts.get("nails", 0), log=True,
                      call_ticks=opts.get("call_ticks"))


MIN_COVER = 30


def plan(n, seed):
    """先 n 场随机的，再给出场不到 MIN_COVER 场的零件补场次。"""
    _, catalog = ctx()
    ids = L.pool_ids(catalog)
    feats = {i: features(catalog.items[i]) for i in ids}
    feats.update({d["id"]: features(d) for d in SYNTH})
    jobs = [(k, None) for k in range(n)]
    count = {}
    for k in range(n):
        a, b, _ = make_case(k, seed)
        for it in a["items"] + b["items"]:
            for f in feats.get(it["id"], ()):
                count[f] = count.get(f, 0) + 1
    rng = random.Random(seed)
    every = sorted({f for fs in feats.values() for f in fs})
    k = n
    for f in every:
        users = [i for i in feats if f in feats[i]]
        for _ in range(max(0, MIN_COVER - count.get(f, 0))):
            jobs.append((k, rng.choice(users)))
            k += 1
    return jobs, every, feats


def build(n, seed):
    cases = []
    jobs, every, feats = plan(n, seed)
    seen, fired = {}, {}
    for k, featured in jobs:
        a, b, opts = make_case(k, seed, featured)
        for it in a["items"] + b["items"]:
            for f in feats.get(it["id"], ()):
                seen[f] = seen.get(f, 0) + 1
            for key in SWITCHES:
                if key in it:
                    seen["sw:" + key] = seen.get("sw:" + key, 0) + 1
        r = fight(a, b, opts)
        for ev in r.events:
            x = ev.get("x") or {}
            tag = f"{ev['k']}:{x.get('how') or x.get('why') or ''}"
            fired[tag] = fired.get(tag, 0) + 1
        text = canon_text(r.events)
        cases.append({"me": a, "foe": b, "opts": opts, "winner": r.winner, "ticks": r.ticks,
                      "lines": len(r.events), "md5": hashlib.md5(text.encode("utf-8")).hexdigest()})
    OUT.write_text(json.dumps({"seed": seed, "n": n, "cases": cases}, ensure_ascii=False, separators=(",", ":")),
                   encoding="utf-8")
    print("日志里各种「加」「移」「到头」「没成」出现几次：" + " ".join(
        f"{k}×{v}" for k, v in sorted(fired.items()) if k.split(":")[0] in ("加", "移", "到头", "没成", "倒", "减")))
    every = every + ["sw:" + k for k in SWITCHES]
    thin = [f"{f}×{seen.get(f, 0)}" for f in every if seen.get(f, 0) < MIN_COVER]
    print(f"零件 {len(every)} 种，每种至少出场 {MIN_COVER} 场" + ("" if not thin else f"；不够的：{' '.join(thin)}"))
    kinds = sum(1 for c in cases if any(p.get("def") for s in (c["me"], c["foe"]) for p in s["items"]))
    planks = sum(1 for c in cases if c["me"].get("planks") or c["foe"].get("planks"))
    n = len(cases)
    print(f"写了 {OUT}：{n} 场，其中带 def 的 {kinds} 场，带板材的 {planks} 场")


def show(k):
    data = json.loads(OUT.read_text(encoding="utf-8"))
    case = data["cases"][k]
    sys.stdout.write(canon_text(fight(case["me"], case["foe"], case["opts"]).events))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--n", type=int, default=2400)
    parser.add_argument("--seed", type=int, default=7)
    parser.add_argument("--show", type=int, default=None)
    args = parser.parse_args()
    if args.show is not None:
        show(args.show)
    else:
        build(args.n, args.seed)


if __name__ == "__main__":
    main()
