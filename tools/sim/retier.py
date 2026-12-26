"""按会摆的玩家（BotSmart）给预制住户定强弱：物品和顺序不动，只重分档次（pts_pct），挑最接近目标的那一版。

  py -3 -X utf8 tools/sim/retier.py --days 3,4,5,6      先要有 tools/sim/out/snaps（smart.py run 存的）
  py -3 -X utf8 tools/sim/retier.py --scale 3=1.25,4=1.2   不量，整晚份额乘一个数，再用 smart.py run 看整局

逐套量的是「这一架对这一套」打一场；整局里会摆的玩家输得少得多（第 3 晚逐套 31%、整局 13%），
所以目标最后按整局定：先 --target 粗分，再 --scale 往整局目标推。

每晚的目标是「BotSmart 当场重摆以后，住户赢的比例」。同一晚里按现在的强弱排，前三分之一当弱、中间当中、
后三分之一当强，目标各是 TARGET−0.10、TARGET、TARGET+0.12。份额试 PCTS 里的几档，档次按原来的轻重比例重分。
写回 data/foes/d<天>.json：band、pts_pct、items 的 tier，另加 smart（n、住户赢、照原样住户赢、换摆法收益）。
"""
import argparse
import json
import sys

import boot  # noqa: F401
from boot import OUT
from foes import FOES_DIR, write_day
from heavy import lineups as L
from heavy.lab import ctx
from smart import eval_day, foe_rates

TARGET = {1: 0.10, 2: 0.12, 3: 0.20, 4: 0.25, 5: 0.30, 6: 0.30, 7: 0.35, 8: 0.38}
OFFSET = {"弱": -0.10, "中": 0.0, "强": 0.12}
PCTS = (35, 45, 55, 65, 75, 85, 95, 105, 115, 130, 145, 160)
STEP = (100, 180, 324, 583)


def star_lock(items, keys, catalog):
    """招和话按花招件那一档的真效果写（★档换打法）：花招件只许在★线同一侧升降，招就不用重写。"""
    lock = {}
    for k, u in enumerate(items):
        star = catalog.items[u["id"]].get("star") or {}
        if u["id"] in keys and star.get("abil"):
            line = int(star.get("tier", 3))
            lock[k] = (line, 3) if u["tier"] >= line else (0, line - 1)
    return lock


def retier(items, pts, catalog, lock=None):
    """档次全从薄开始，按原来的轻重依次升，升到份额用完。lock：{第几件: (最低档, 最高档)}。"""
    lock = lock or {}
    orig = [u["tier"] for u in items]
    cells = [catalog.items[u["id"]]["cells"] for u in items]
    tiers = [lock.get(k, (0, 3))[0] for k in range(len(items))]
    used = sum(c * STEP[t] for c, t in zip(cells, tiers))
    while True:
        opts = [k for k, t in enumerate(tiers) if t < lock.get(k, (0, 3))[1]
                and used + cells[k] * (STEP[t + 1] - STEP[t]) <= pts]
        if not opts:
            return [{"id": u["id"], "tier": t} for u, t in zip(items, tiers)]
        k = max(opts, key=lambda j: (orig[j] - tiers[j], orig[j], -j))
        used += cells[k] * (STEP[tiers[k] + 1] - STEP[tiers[k]])
        tiers[k] += 1


def label(rows, current):
    """按现在量出来的住户胜率排，三分。"""
    order = sorted(rows, key=lambda r: current.get(r["id"], 0))
    third = len(order) / 3
    return {r["id"]: ("弱" if k < third else "中" if k < 2 * third else "强") for k, r in enumerate(order)}


def do_day(day, max_n, rules, catalog, log=print):
    path = FOES_DIR / f"d{day}.json"
    rows = json.loads(path.read_text(encoding="utf-8"))
    base = L.tier_points(day, rules)
    trial = []
    for r in rows:
        lock = star_lock(r["items"], r.get("key", []), catalog)
        variants = [retier(r["items"], base * p // 100, catalog, lock) for p in PCTS]
        trial.append({**r, "variants": [v for v in variants]})
    tmp = OUT / f"retier_in_d{day}.json"
    tmp.write_text(json.dumps(trial, ensure_ascii=False), encoding="utf-8")
    got, errs = eval_day(day, tmp, max_n, tag="retier")
    if errs:
        log(f"  第{day}天 Godot 报错：{errs[:5]}")
    now = {r["id"]: foe_rates(got[r["id"]])[PCTS.index(105)][0] for r in rows if r["id"] in got}
    bands = label(rows, now)
    for r, t in zip(rows, trial):
        if r["id"] not in got:
            continue
        rates = foe_rates(got[r["id"]])
        aim = TARGET[day] + OFFSET[bands[r["id"]]]
        k = min(range(len(PCTS)), key=lambda j: (abs(rates[j][0] - aim), abs(PCTS[j] - 100)))
        win, habit = rates[k]
        r["items"] = t["variants"][k]
        r["band"] = bands[r["id"]]
        r["pts_pct"] = PCTS[k]
        r["smart"] = {"n": got[r["id"]]["n"], "win": round(100 * win), "win_habit": round(100 * habit),
                      "gain": round(100 * (habit - win)), "aim": round(100 * aim)}
        log(f"  {r['id']} {r['band']} 份额 {PCTS[k]}% 住户赢 {100 * win:.0f}%（目标 {100 * aim:.0f}%）"
            f" 照原样 {100 * habit:.0f}% 收益 {100 * (habit - win):+.0f}")
    write_day(day, rows)


def scale_day(day, factor, rules, catalog, log=print):
    """不量，整晚每套的份额乘同一个数（各套强弱的先后不变），档次照新份额重分。用整局结果往回推的时候用。"""
    path = FOES_DIR / f"d{day}.json"
    rows = json.loads(path.read_text(encoding="utf-8"))
    base = L.tier_points(day, rules)
    for r in rows:
        r["pts_pct"] = max(1, round(r["pts_pct"] * factor))
        r["items"] = retier(r["items"], base * r["pts_pct"] // 100, catalog, star_lock(r["items"], r.get("key", []), catalog))
    log(f"  第{day}晚 份额 ×{factor}：" + " ".join(str(r["pts_pct"]) for r in rows))
    write_day(day, rows)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--days", default="3,4,5,6")
    parser.add_argument("--max", type=int, default=24)
    parser.add_argument("--scale", default="", help="不量，整晚份额乘一个数：3=1.25,4=1.2")
    parser.add_argument("--target", default="", help="改某几晚的目标：3=0.33,4=0.37（整局里输得比逐套量的少，要往上补）")
    args = parser.parse_args()
    for kv in filter(None, args.target.split(",")):
        d, v = kv.split("=")
        TARGET[int(d)] = float(v)
    rules, catalog = ctx()
    if args.scale:
        for kv in args.scale.split(","):
            d, v = kv.split("=")
            scale_day(int(d), float(v), rules, catalog)
        return 0
    for day in [int(x) for x in args.days.split(",")]:
        do_day(day, args.max, rules, catalog)
    return 0


if __name__ == "__main__":
    sys.exit(main())
