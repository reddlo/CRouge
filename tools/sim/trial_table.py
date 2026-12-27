"""试改法比较表：读 smart.py run --detail --tag <前缀>_<改法>_<玩家> 的结果。

  py -3 -X utf8 tools/sim/trial_table.py s1 ctrl,R,RH random,vet,good

每组报：每晚输的比例；全部场次时长最短、中位、四十秒耗满的比例；我方上架却一次没触发的物品占比；
8 秒以上物品我方每件每场平均触发几次；第八晚时长中位；过第八晚（全部局里）。
"""
import glob
import json
import sys

from boot import OUT

NAME = {"ctrl": "对照（现规则）", "R": "候选一：每桶 3/4/5 秒", "RH": "候选二：候选一＋慢件先走一半",
        "base": "现状", "A": "甲", "B": "乙", "C": "丙", "D": "丁", "E": "戊"}
BOT = {"good": "会摆的", "random": "随手的", "vet": "老手（滚球连锁）", "heavy": "只买最重最慢的", "smart": "BotSmart"}


def rows(tag):
    out = []
    for f in glob.glob(str(OUT / f"{tag}_*.jsonl")):
        for line in open(f, encoding="utf-8"):
            if line.strip():
                out.append(json.loads(line))
    return out


def q(xs, p):
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int(len(xs) * p))] if xs else None


def one(tag):
    rs = rows(tag)
    if not rs:
        return None
    fs = [f for r in rs for f in r.get("fights", [])]
    secs = [f["ticks"] / 10 for f in fs]
    lose = {d: [f["winner"] == 1 for f in fs if f["day"] == d] for d in range(1, 9)}
    mine = [u for f in fs if "units" in f for u in f["units"] if u["side"] == 0]
    slow = [u["rings"] for u in mine if u["secs"] >= 8]
    n8 = [f["ticks"] / 10 for f in fs if f["day"] == 8]
    pass8 = sum(1 for r in rs if len(r["nights"]) >= 8 and r["nights"][7] == 0)
    lose37 = sum(sum(1 for d, w in enumerate(r["nights"], 1) if 3 <= d <= 7 and w == 1) for r in rs) / len(rs)
    return {
        "n": len(rs),
        "lose": " / ".join(f"{100 * sum(v) / len(v):.0f}" if v else "—" for d, v in lose.items()),
        "min": min(secs) if secs else None, "med": q(secs, .5),
        "full": 100 * sum(s >= 40 for s in secs) / max(1, len(secs)),
        "idle": 100 * sum(u["rings"] == 0 for u in mine) / max(1, len(mine)),
        "twice": 100 * sum(u["rings"] >= 2 for u in mine) / max(1, len(mine)),
        "slow": sum(slow) / max(1, len(slow)), "n8": q(n8, .5),
        "pass8": 100 * pass8 / len(rs), "lose37": lose37,
    }


def table(prefix, cfgs, bots):
    out = ["| 玩家 | 改法 | 局数 | 每晚输%（1/2/…/8） | 第3–7晚平均输 | 过第八晚 | 最短秒 | 中位秒 | 四十秒耗满 | 上架没动过 | 动过两次以上 | 8秒以上每场触发 | 第八晚中位秒 |",
           "|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for bot in bots:
        for cfg in cfgs:
            r = one(f"{prefix}_{cfg}_{bot}")
            if not r:
                continue
            out.append(f"| {BOT.get(bot, bot)} | {NAME.get(cfg, cfg)} | {r['n']} | {r['lose']} | {r['lose37']:.2f} | {r['pass8']:.0f}%"
                       f" | {r['min']:.1f} | {r['med']:.1f} | {r['full']:.0f}% | {r['idle']:.0f}% | {r['twice']:.0f}% | {r['slow']:.2f}"
                       f" | {r['n8'] if r['n8'] is None else round(r['n8'], 1)} |")
    return "\n".join(out)


if __name__ == "__main__":
    print(table(sys.argv[1], sys.argv[2].split(","), sys.argv[3].split(",")))
