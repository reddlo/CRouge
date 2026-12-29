"""野物不许比当晚住户狠，并给每只每天标上轻、差不多、沉（14-playtest3 第二节第 10 条）。

  py -3 -X utf8 tools/sim/wild_heft.py --days 1,2,3,4,5,6,7,8 [--max 24]

同一把尺子量两样：会摆的玩家（BotSmart）当天开打前的存档，当场重摆再打，看对面赢几成。
  住户：data/foes/d<天>.json 十五套的平均。
  野物：data/foes/wild.json 里这一天的阵容，按白天小场打（第八天不上钉）。
两把尺子：会摆的当场重摆（统筹定的线）和照原样（白天碰上野物，玩家多半不为它重摆）。任何一把超过当晚住户平均的，
花招件留着，别的从外往里一件件拿掉，挑不超线里最强的一版；只剩花招件也超线的，标出来。
分档按照原样时玩家的真实输率：不到四分之一是轻，到一半是差不多，再往上是沉。
（只看重摆后的话几乎全是 0%，分不出轻重：会摆的玩家到晚上已经买齐摆好，野物格子少一格、份额七成。）
写回 wild.json：by_day（拿掉过的）、smart（n、win、当晚住户平均 foe_avg）、heft（轻 / 差不多 / 沉），删掉旧尺子的 win。先要有 smart.py run 存的 out/snaps。
"""
import argparse
import json
import sys

import boot  # noqa: F401
from boot import OUT
from foes import FOES_DIR
from smart import eval_day, foe_rates

SLACK = 0.02            # 一场的误差：住户平均是 0 的头两天，野物赢一场也算没超
HEFT = ((0.25, "轻"), (0.5, "差不多"), (9.0, "沉"))


def shrinks(items, key):
    out, keep = [], list(items)
    while keep:
        out.append(list(keep))
        idx = [k for k in range(len(keep) - 1, -1, -1) if keep[k]["id"] != key]
        if not idx:
            break
        keep.pop(idx[0])
    return out


def heft_of(wild_h, foe_h):
    """按玩家照原样打的真实输率标（统筹 12-28：标签要对得上真实输率）：输不到四分之一是轻，到一半是差不多，再往上是沉。
    白天碰上野物，玩家多半不为它重摆架子，所以看「照原样」。foe_h（当晚住户）只用来卡上限，不再参与分档。"""
    return next(name for top, name in HEFT if wild_h < top)


def _rates(path_glob):
    import glob
    got = {}
    for f in glob.glob(str(path_glob)):
        for line in open(f, encoding="utf-8"):
            if line.strip():
                r = json.loads(line)
                got[r["id"]] = r
    return got


def finalize(day, wilds, max_n, log=print):
    """读存下的量法结果定阵容和轻重（不起 Godot）：两把尺子都不许高过当晚住户——
    会摆的当场重摆（任务的线）、照原样（白天小场的实际）；分轻重按照原样比。"""
    foes = _rates(OUT / f"eval_out_d{day}_heft_f_*.jsonl")
    wl = _rates(OUT / f"eval_out_d{day}_heft_w_*.jsonl")
    trial = {t["id"]: t for t in json.loads((OUT / f"heft_wild_d{day}.json").read_text(encoding="utf-8"))}
    pairs = [foe_rates(r)[0] for r in foes.values()]
    avg = sum(a for a, _ in pairs) / len(pairs)
    avg_h = sum(h for _, h in pairs) / len(pairs)
    log(f"第{day}天 住户平均赢 重摆后 {100 * avg:.0f}% 照原样 {100 * avg_h:.0f}%（{len(pairs)} 套×{max_n} 个存档×左右各一场）")
    for wid, t in trial.items():
        r = foe_rates(wl[wid])
        ok = [k for k, (a, h) in enumerate(r) if a <= avg + SLACK and h <= avg_h + SLACK]
        k = ok[0] if ok else min(range(len(r)), key=lambda j: r[j][1])
        w = next(x for x in wilds if x["id"] == wid)
        w["by_day"][str(day)] = t["variants"][k]
        a, h = r[k]
        w.setdefault("smart", {})[str(day)] = {"n": wl[wid]["n"], "win": round(100 * a), "habit": round(100 * h),
                                               "foe_avg": round(100 * avg), "foe_habit": round(100 * avg_h)}
        w.setdefault("heft", {})[str(day)] = heft_of(h, avg_h)
        w.pop("win", None)            # 旧尺子量的，定稿只留新尺子
        cut = len(t["items"]) - len(t["variants"][k])
        log(f"  {w['name']} 重摆后 {100 * r[0][0]:.0f}% 照原样 {100 * r[0][1]:.0f}%"
            + (f" → 拿掉 {cut} 件后 {100 * a:.0f}%、{100 * h:.0f}%" if cut else "")
            + f" {w['heft'][str(day)]}" + ("" if ok else "  ← 只剩花招件也超线"))


def do_day(day, wilds, max_n, log=print):
    _, errs = eval_day(day, FOES_DIR / f"d{day}.json", max_n, tag="heft_f")
    trial = [{"id": w["id"], "who": w["name"], "items": w["by_day"][str(day)],
              "variants": shrinks(w["by_day"][str(day)], w["key"])}
             for w in wilds if str(day) in w["by_day"]]
    tmp = OUT / f"heft_wild_d{day}.json"
    tmp.write_text(json.dumps(trial, ensure_ascii=False), encoding="utf-8")
    _, e2 = eval_day(day, tmp, max_n, tag="heft_w", wild=True)
    if errs or e2:
        log(f"  Godot 报错：{(errs + e2)[:5]}")
    finalize(day, wilds, max_n, log)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--days", default="1,2,3,4,5,6,7,8")
    parser.add_argument("--max", type=int, default=24)
    parser.add_argument("--saved", action="store_true", help="不起 Godot，用上次存下的量法结果重定")
    args = parser.parse_args()
    path = FOES_DIR / "wild.json"
    wilds = json.loads(path.read_text(encoding="utf-8"))
    for day in [int(x) for x in args.days.split(",")]:
        (finalize if args.saved else do_day)(day, wilds, args.max)
        body = "[\n" + ",\n".join(json.dumps(x, ensure_ascii=False) for x in wilds) + "\n]\n"
        path.write_text(body, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
