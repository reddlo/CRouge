"""按会摆的玩家（BotSmart）给预制住户定强弱：物品和顺序不动，只重分档次（pts_pct），挑最接近目标的那一版。

  py -3 -X utf8 tools/sim/retier.py --days 3,4,5,6      先要有 tools/sim/out/snaps（smart.py run 存的）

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
PCTS = (55, 65, 75, 85, 95, 105, 115, 130)
STEP = (100, 180, 324, 583)


def retier(items, pts, catalog):
    """档次全从薄开始，按原来的轻重依次升，升到份额用完。"""
    orig = [u["tier"] for u in items]
    cells = [catalog.items[u["id"]]["cells"] for u in items]
    tiers = [0] * len(items)
    used = sum(c * STEP[0] for c in cells)
    while True:
        opts = [k for k, t in enumerate(tiers) if t < 3 and used + cells[k] * (STEP[t + 1] - STEP[t]) <= pts]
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
        variants = [retier(r["items"], base * p // 100, catalog) for p in PCTS]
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


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--days", default="3,4,5,6")
    parser.add_argument("--max", type=int, default=24)
    args = parser.parse_args()
    rules, catalog = ctx()
    for day in [int(x) for x in args.days.split(",")]:
        do_day(day, args.max, rules, catalog)
    return 0


if __name__ == "__main__":
    sys.exit(main())
