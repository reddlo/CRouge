"""第 1、2 晚放软：住户只留带招那件加几件陪衬，档次压低，用两种玩家量。

  py -3 -X utf8 tools/sim/soften.py --days 1,2
  py -3 -X utf8 tools/sim/soften.py --days 1 --ids d1-01,d1-05     只改超线的几套

两种玩家（都是骨架线的自动玩家，存档由 smart.py run 存）：
  会摆的  BotSmart，当场重摆再打。线：住户赢的比例第 1 晚 ≤ 15%，第 2 晚 ≤ 25%。
  随手的  BotBrain random，随手买、随手摆、不重摆，照存档原样打。线：第 1 晚玩家赢 ≥ 85%（住户 ≤ 15%），第 2 晚住户 ≤ 35%。
变体：带招那件一定留；其余从外往里一件件拿掉，最少可以只剩带招那一件；档次按 60%、80%、100% 的份额重分。
两条线都过的变体里挑住户最强的（会摆的量），一条都过不了的挑最弱的，报告里标出来。
"""
import argparse
import json
import sys

import boot  # noqa: F401
from boot import OUT
from foes import FOES_DIR, write_day
from heavy import lineups as L
from heavy.lab import ctx
from retier import retier
from smart import eval_day, foe_rates
from tricks import attack_of

LINES = {1: (0.15, 0.15), 2: (0.25, 0.35)}      # (会摆的住户胜率上限, 随手的住户胜率上限)；第 1 晚随手的要赢八成五（统筹 12-26）
PCTS = (60, 80, 100)


def shrink(items, catalog):
    """[(格数, 阵容)]：从外往里拿掉不带招的件。"""
    keep = list(items)
    out = []
    while True:
        cells = sum(catalog.items[u["id"]]["cells"] for u in keep)
        out.append((cells, list(keep)))
        idx = [k for k in range(len(keep) - 1, -1, -1) if not attack_of(keep[k]["id"], keep[k]["tier"], catalog)]
        if not idx or len(keep) <= 1:
            return out
        keep.pop(idx[0])


def variants(r, day, rules, catalog):
    base = L.tier_points(day, rules)
    out = []
    for cells, items in shrink(r["items"], catalog):
        for p in PCTS:
            v = retier(items, base * p // 100 * cells // rules.cells_by_day[day - 1], catalog)
            if attack_of(v[0]["id"], v[0]["tier"], catalog) or any(attack_of(u["id"], u["tier"], catalog) for u in v):
                out.append(v)
    uniq = []
    for v in out:
        if v not in uniq:
            uniq.append(v)
    return uniq


def do_day(day, rules, catalog, max_n, log=print, only=None):
    """only：只改这几套（id），别的原样留着。"""
    every = json.loads((FOES_DIR / f"d{day}.json").read_text(encoding="utf-8"))
    rows = [r for r in every if not only or r["id"] in only]
    trial = [{**r, "variants": variants(r, day, rules, catalog)} for r in rows]
    tmp = OUT / f"soften_in_d{day}.json"
    tmp.write_text(json.dumps(trial, ensure_ascii=False), encoding="utf-8")
    smart, e1 = eval_day(day, tmp, max_n, tag="soft_s")
    casual, e2 = eval_day(day, tmp, max_n, tag="soft_c", casual=True)
    if e1 or e2:
        log(f"  Godot 报错：{(e1 + e2)[:5]}")
    hi_s, hi_c = LINES[day]
    for r, t in zip(rows, trial):
        s_rates = [w for w, _ in foe_rates(smart[r["id"]])]
        c_rates = [h for _, h in foe_rates(casual[r["id"]])]
        ok = [k for k in range(len(t["variants"])) if s_rates[k] <= hi_s and c_rates[k] <= hi_c]
        k = max(ok, key=lambda j: (s_rates[j], c_rates[j])) if ok else min(range(len(s_rates)), key=lambda j: s_rates[j] + c_rates[j])
        r["items"] = t["variants"][k]
        spent = sum(catalog.items[u["id"]]["cells"] * (100, 180, 324, 583)[u["tier"]] for u in r["items"])
        r["pts_pct"] = max(1, -(-100 * spent // L.tier_points(day, rules)))     # 实际用掉的份额，向上取整
        r["smart"] = {"n": smart[r["id"]]["n"], "win": round(100 * s_rates[k]), "aim": round(100 * hi_s)}
        r["casual"] = {"n": casual[r["id"]]["n"], "win": round(100 * c_rates[k]), "aim": round(100 * hi_c)}
        r["band"] = "弱" if s_rates[k] < hi_s / 3 else "中" if s_rates[k] < 2 * hi_s / 3 else "强"
        flag = "" if ok else "  ← 两条线没同时过"
        cells = sum(catalog.items[u["id"]]["cells"] for u in r["items"])
        log(f"  {r['id']} {cells} 格 会摆的输 {100 * s_rates[k]:.0f}% 随手的输 {100 * c_rates[k]:.0f}%"
            f" {'｜'.join(catalog.items[u['id']]['name'] + '薄厚实沉'[u['tier']] for u in r['items'])}{flag}")
    write_day(day, every)


WILD_LINE = 0.10          # 第 1、2 天的野物：随手玩家要赢九成以上


def do_wild(days, rules, catalog, max_n, log=print):
    """第 1、2 天的野物：花招件留着，别的从外往里拿掉，挑随手玩家赢九成以上里最强的一版。"""
    path = FOES_DIR / "wild.json"
    wilds = json.loads(path.read_text(encoding="utf-8"))
    for day in days:
        trial = []
        for w in wilds:
            if str(day) not in w["by_day"]:
                continue
            items = w["by_day"][str(day)]
            outs = []
            keep = list(items)
            while keep:
                outs.append(list(keep))
                idx = [k for k in range(len(keep) - 1, -1, -1) if keep[k]["id"] != w["key"]]
                if not idx:
                    break
                keep.pop(idx[0])
            outs.append([{"id": w["key"], "tier": 0}])
            trial.append({"id": w["id"], "who": w["name"], "hint": w["fam"], "items": items, "variants": outs})
        tmp = OUT / f"soften_wild_d{day}.json"
        tmp.write_text(json.dumps(trial, ensure_ascii=False), encoding="utf-8")
        got, errs = eval_day(day, tmp, max_n, tag="soft_w", casual=True)
        for t in trial:
            rates = [h for _, h in foe_rates(got[t["id"]])]
            ok = [k for k, r in enumerate(rates) if r <= WILD_LINE]
            k = ok[0] if ok else min(range(len(rates)), key=lambda j: rates[j])
            w = next(x for x in wilds if x["id"] == t["id"])
            w["by_day"][str(day)] = t["variants"][k]
            w.setdefault("casual", {})[str(day)] = {"n": got[t["id"]]["n"], "win": round(100 * rates[k])}
            log(f"  {w['name']} 第{day}天 随手的输 {100 * rates[k]:.0f}% "
                f"{'｜'.join(catalog.items[u['id']]['name'] for u in w['by_day'][str(day)])}{'' if ok else '  ← 没过'}")
    body = "[\n" + ",\n".join(json.dumps(x, ensure_ascii=False) for x in wilds) + "\n]\n"
    path.write_text(body, encoding="utf-8", newline="\n")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--days", default="1,2")
    parser.add_argument("--max", type=int, default=40)
    parser.add_argument("--wild", action="store_true", help="改量第 1、2 天的野物")
    parser.add_argument("--ids", default="", help="只改这几套：d1-01,d2-09")
    args = parser.parse_args()
    rules, catalog = ctx()
    if args.wild:
        do_wild([int(x) for x in args.days.split(",")], rules, catalog, args.max)
        return 0
    for day in [int(x) for x in args.days.split(",")]:
        do_day(day, rules, catalog, args.max, only=set(filter(None, args.ids.split(","))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
