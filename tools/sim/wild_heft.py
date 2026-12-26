"""野物不许比当晚住户狠，并给每只每天标上轻、差不多、沉（14-playtest3 第二节第 10 条）。

  py -3 -X utf8 tools/sim/wild_heft.py --days 1,2,3,4,5,6,7,8 [--max 24]

同一把尺子量两样：会摆的玩家（BotSmart）当天开打前的存档，当场重摆再打，看对面赢几成。
  住户：data/foes/d<天>.json 十五套的平均。
  野物：data/foes/wild.json 里这一天的阵容，按白天小场打（第八天不上钉）。
野物赢得比当晚住户平均还多的，花招件留着，别的从外往里一件件拿掉，挑不超线里最强的一版；
只剩花招件也超线的，标出来。分档按「野物 ÷ 住户平均」：不到一半是轻，一半到八成五是差不多，再往上是沉。
写回 wild.json：by_day（拿掉过的）、smart（n、win）、heft（轻 / 差不多 / 沉）。先要有 smart.py run 存的 out/snaps。
"""
import argparse
import json
import sys

import boot  # noqa: F401
from boot import OUT
from foes import FOES_DIR
from smart import eval_day, foe_rates

SLACK = 0.02            # 一场的误差：住户平均是 0 的头两天，野物赢一场也算没超
HEFT = ((0.5, "轻"), (0.85, "差不多"), (9.0, "沉"))


def shrinks(items, key):
    out, keep = [], list(items)
    while keep:
        out.append(list(keep))
        idx = [k for k in range(len(keep) - 1, -1, -1) if keep[k]["id"] != key]
        if not idx:
            break
        keep.pop(idx[0])
    return out


def heft_of(wild, avg):
    if avg <= 0:
        return "轻" if wild <= SLACK else "沉"
    r = wild / avg
    return next(name for top, name in HEFT if r < top)


def do_day(day, wilds, max_n, log=print):
    got, errs = eval_day(day, FOES_DIR / f"d{day}.json", max_n, tag="heft_f")
    rates = [foe_rates(r)[0][0] for r in got.values()]
    avg = sum(rates) / len(rates)
    trial = [{"id": w["id"], "who": w["name"], "items": w["by_day"][str(day)],
              "variants": shrinks(w["by_day"][str(day)], w["key"])}
             for w in wilds if str(day) in w["by_day"]]
    tmp = OUT / f"heft_wild_d{day}.json"
    tmp.write_text(json.dumps(trial, ensure_ascii=False), encoding="utf-8")
    wgot, e2 = eval_day(day, tmp, max_n, tag="heft_w", wild=True)
    if errs or e2:
        log(f"  Godot 报错：{(errs + e2)[:5]}")
    log(f"第{day}天 住户平均赢 {100 * avg:.0f}%（{len(rates)} 套×{max_n} 个存档×左右各一场）")
    for t in trial:
        r = [w for w, _ in foe_rates(wgot[t["id"]])]
        ok = [k for k, v in enumerate(r) if v <= avg + SLACK]
        k = ok[0] if ok else min(range(len(r)), key=lambda j: r[j])
        w = next(x for x in wilds if x["id"] == t["id"])
        w["by_day"][str(day)] = t["variants"][k]
        w.setdefault("smart", {})[str(day)] = {"n": wgot[t["id"]]["n"], "win": round(100 * r[k]), "foe_avg": round(100 * avg)}
        w.setdefault("heft", {})[str(day)] = heft_of(r[k], avg)
        cut = len(t["items"]) - len(t["variants"][k])
        log(f"  {w['name']} 赢 {100 * r[0]:.0f}%" + (f" → 拿掉 {cut} 件后 {100 * r[k]:.0f}%" if cut else "")
            + f" {w['heft'][str(day)]}" + ("" if ok else "  ← 只剩花招件也超线"))
    return avg


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--days", default="1,2,3,4,5,6,7,8")
    parser.add_argument("--max", type=int, default=24)
    args = parser.parse_args()
    path = FOES_DIR / "wild.json"
    wilds = json.loads(path.read_text(encoding="utf-8"))
    for day in [int(x) for x in args.days.split(",")]:
        do_day(day, wilds, args.max)
        body = "[\n" + ",\n".join(json.dumps(x, ensure_ascii=False) for x in wilds) + "\n]\n"
        path.write_text(body, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
