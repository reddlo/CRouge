from core import *
import subprocess, itertools
from multiprocessing import Pool
GD = "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
COST = L.TIER_COST
BYID = {i["id"]: i for i in ITEMS}
_uid = itertools.count(1)
def I(id, tier=0, m=None, b=None, l=None, inner=None, q=None, since=None, d=(), order=None, flaw=False, merge=None, cell=None):
    x = {"uid": next(_uid), "id": id, "tier": tier}
    if m: x["mouth"] = {"part": m} if m[0] == "k" and m[1:].isdigit() else {"from": m}
    if b: x["bottom"] = {"part": b} if b[0] == "d" and b[1:].isdigit() else {"from": b}
    if l: x["lining"] = l
    if inner: x["inner"] = {"uid": next(_uid), "id": inner[0], "tier": inner[1]}
    if q: x["quest"] = q; x["_since"] = since
    if d: x["dents"] = [k if isinstance(k, dict) else {"id": k} for k in d]
    if order: x["order"] = order
    if merge: x["merge_with"] = merge
    if flaw: x["flaw_off"] = True
    if cell: x["cell"] = cell
    return x
def combo(name, day, shelf, planks=(), opts=None):
    c, out, qs, cost = 1, [], [], 0
    for x in shelf:
        if x is None: c += 1; continue
        x = dict(x); x.setdefault("cell", c); c = x["cell"] + BYID[x["id"]]["cells"]
        cost += BYID[x["id"]]["cells"] * COST[x["tier"]]
        if "inner" in x: cost += BYID[x["inner"]["id"]]["cells"] * COST[x["inner"]["tier"]]
        if "quest" in x: qs.append({"id": x["quest"], "uid": x["uid"], "since": x.pop("_since") or day})
        out.append(x)
    return {"name": name, "day": day, "shelf": out, "quests": qs, "planks": [{"id": p, "seg": s} for p, s in planks], "opts": opts or {}, "cost": cost, "cap": L.tier_points(day)}
def build(combos, tag="t"):
    a, b = (HERE / f"{tag}_in.json").as_posix(), (HERE / f"{tag}_out.json").as_posix()
    Path(a).write_text(json.dumps(combos, ensure_ascii=False), encoding="utf8")
    r = subprocess.run([GD, "--headless", "--path", SNAP.as_posix(), "--script", "res://tests/systems/dump_rb.gd", "--", a, b], capture_output=True, timeout=100)
    if not Path(b).exists(): print(r.stdout.decode("utf8", "replace")[-3000:], r.stderr.decode("utf8", "replace")[-3000:])
    return json.loads(Path(b).read_text(encoding="utf8"))
C = None; FOES = None; NEST = None
def init(nest=None):
    global C, FOES
    rules = RULES.but(nested_max=nest[1]) if nest else RULES
    C = catalog(rules)
    FOES = json.loads((HERE / os.environ.get("RB_FOES", "foes.json")).read_text(encoding="utf8"))
def rand_foes(day, n=40):
    """随机对手。"""
    rng = random.Random(day * 1000 + 7)
    return [L.random_genes(rng, day, C, C.ok, RULES) for _ in range(n)]
def side_of(s, day):
    keep = ("id", "tier", "cell", "def", "belly", "speed", "pct", "flat", "plank", "nailed", "split", "start_water", "tags", "inner", "ctx")
    out = {"cells": RULES.cells_by_day[day-1], "money": L.money(day), "ctx": L.context(day), "items": [{k: v for k, v in it.items() if k in keep} for it in s["items"]]}
    if s.get("planks"): out["planks"] = [dict(p) for p in s["planks"]]
    if "arms" in s.get("mods", {}): out["arms"] = [int(x) for x in s["mods"]["arms"]]
    return out
def ints(v):
    if isinstance(v, float) and v == int(v): return int(v)
    if isinstance(v, list): return [ints(x) for x in v]
    if isinstance(v, dict): return {k: ints(x) for k, x in v.items()}
    return v
def one(job):
    s, mods, foe, day, left, extra = job
    me = side_of(s, day); me.update(extra.get("me", {})); f = L.to_side(foe, day, RULES, C) if isinstance(foe, list) else foe
    f["items"] = [x for x in f["items"] if x["cell"] + C.items[x["id"]]["cells"] - 1 <= f["cells"]]   # 物品表换过格数，养出来的阵容放不下的截掉
    line = RULES.water_line[day-1]
    if extra.get("nails"): left = True
    a, b = (me, f) if left else (f, me)
    if mods.get("foe_calls_need"): (b if left else a)["calls_need"] = int(mods["foe_calls_need"])
    r = run_battle(a, b, line, C, C.rules, nails=extra.get("nails", 0))
    mine = 0 if left else 1
    return (r.winner == mine, r.winner == 1 - mine, r.ticks, r.reason)
def stat(rows):
    n = len(rows); w = [r for r in rows if r[0]]
    if not n: return ' 无 '
    return "%3d%% 中%4.1f 快%s" % (round(100*len(w)/n), statistics.median(r[2] for r in rows)/10, ("%4.1f 十秒内%2d%%" % (min(r[2] for r in w)/10, round(100*sum(r[2] <= 100 for r in w)/n))) if w else "  - ")
def evaluate(combos, pool, extra=None, base=True, show=True):
    built = ints(build(combos)); res = []
    for c, bt in zip(combos, built):
        day = c["day"]; ev = FOES.get(str(day), []); rd = rand_foes(day)
        out = {}
        for key in (("me", "base") if base else ("me",)):
            for nm, fs in (("强", ev), ("随", rd)):
                rows = pool.map(one, [(bt[key], bt[key].get("mods", {}), f, day, lf, extra or {}) for f in fs for lf in (True, False)], chunksize=8)
                out[key+nm] = rows
        res.append(out)
        if show:
            print(f"【{c['name']}】天{day} 花{c['cost']}/{c['cap']} 改 强{stat(out['me强'])} 随{stat(out['me随'])}" + (f" ‖ 白 强{stat(out['base强'])} 随{stat(out['base随'])}" if base else ""), "不合法" + str(bt["illegal"]) if bt["illegal"] else "", flush=True)
    return built, res
