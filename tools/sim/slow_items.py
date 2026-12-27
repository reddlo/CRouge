"""慢件和短局（2026-12-27 第五轮试玩）：读 smart.py run --detail --tag slow_<改法>_<玩家> 的结果，写表。

  py -3 -X utf8 tools/sim/slow_items.py            印到屏幕，同时写 out/slow_tables.md

改法：base 现状；A 间隔 5 秒以上开场先有一半；B 每桶至少 4 秒；C 两样都开（Battle.trial，只算不落库）。
玩家：good 会摆的（BotGood）、random 随手的、heavy 只买最重最慢的。各 100 局，种子 901–1000。
"""
import glob
import json
import sys

from boot import OUT

CFGS = ("base", "A", "B", "C")
BOTS = ("good", "random", "heavy")
CFG_NAME = {"base": "现状", "A": "甲", "B": "乙", "C": "丙", "v0": "新规则＋坡度"}
BOT_NAME = {"good": "会摆的", "random": "随手的", "heavy": "只买最重最慢的", "vet": "老手（滚球连锁）"}
BANDS = ((0, 3, "3 秒以下"), (3, 5, "3–5 秒"), (5, 8, "5–8 秒"), (8, 99, "8 秒以上"))


def band_of(secs):
    return next(name for lo, hi, name in BANDS if lo <= secs < hi)


SRC = {"dir": OUT, "prefix": "slow"}


def rows(cfg, bot):
    out = []
    for f in glob.glob(str(SRC["dir"] / f"{SRC['prefix']}_{cfg}_{bot}_*.jsonl")):
        for line in open(f, encoding="utf-8"):
            if line.strip():
                out.append(json.loads(line))
    return out


def q(xs, p):
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int(len(xs) * p))] if xs else None


def fmt(x):
    return "—" if x is None else (f"{x:.1f}" if isinstance(x, float) else str(x))


def fights(rs):
    return [f for r in rs for f in r.get("fights", []) if "units" in f]


def table_time(out, cfg="base"):
    out += [f"### 每晚时长（秒，{CFG_NAME[cfg]}）", "",
            "| 玩家 | 晚 | 局数 | 输 | 输局中位 | 输局最短一成 | 赢局中位 | 赢局最短一成 |", "|---|---|---|---|---|---|---|---|"]
    for bot in BOTS:
        fs = fights(rows(cfg, bot))
        for d in range(1, 9):
            ds = [f for f in fs if f["day"] == d]
            if not ds:
                continue
            lost = [f["ticks"] / 10 for f in ds if f["winner"] == 1]
            won = [f["ticks"] / 10 for f in ds if f["winner"] == 0]
            out.append(f"| {BOT_NAME[bot]} | {d} | {len(ds)} | {100 * len(lost) / len(ds):.0f}% | {fmt(q(lost, .5))} | {fmt(q(lost, .1))}"
                       f" | {fmt(q(won, .5))} | {fmt(q(won, .1))} |")
    out.append("")


def table_idle(out):
    out += ["### 输的场次里一次没触发的物品（现状）", "",
            "「没触发」= 这一场一次都没接满响过。间隔是物品自己写的秒数。",
            "", "| 玩家 | 晚 | 输局数 | 我方没触发占比 | 我方没触发的间隔中位 | 对方没触发占比 | 对方没触发的间隔中位 |", "|---|---|---|---|---|---|---|"]
    for bot in BOTS:
        fs = fights(rows(CFGS[0], bot))
        for d in range(1, 9):
            lost = [f for f in fs if f["day"] == d and f["winner"] == 1]
            if not lost:
                continue
            cells = []
            for side in (0, 1):
                us = [u for f in lost for u in f["units"] if u["side"] == side]
                idle = [u for u in us if u["rings"] == 0]
                cells.append(f"{100 * len(idle) / max(1, len(us)):.0f}%")
                cells.append(fmt(q([u["secs"] for u in idle], .5)))
            out.append(f"| {BOT_NAME[bot]} | {d} | {len(lost)} | " + " | ".join(cells) + " |")
    out.append("")


def table_bands(out, catalog_secs):
    out += ["### 按间隔分档（现状，三种玩家合起来，我方）", "",
            "| 档 | 324 件里几件 | 胜局每件平均触发 | 败局每件平均触发 | 胜局落下总重占比 | 败局落下总重占比 |", "|---|---|---|---|---|---|"]
    fs = [f for bot in BOTS for f in fights(rows(CFGS[0], bot))]
    tot = {0: 0, 1: 0}
    per = {}
    for f in fs:
        if f["winner"] not in (0, 1):
            continue
        for u in f["units"]:
            if u["side"] != 0:
                continue
            b = band_of(u["secs"])
            e = per.setdefault((b, f["winner"]), [0, 0, 0])
            e[0] += u["rings"]
            e[1] += 1
            e[2] += u["w"]
            tot[f["winner"]] += u["w"]
    count = {}
    for secs in catalog_secs.values():
        count[band_of(secs)] = count.get(band_of(secs), 0) + 1
    for _, _, b in BANDS:
        w, l = per.get((b, 0), [0, 0, 0]), per.get((b, 1), [0, 0, 0])
        out.append(f"| {b} | {count.get(b, 0)} | {w[0] / max(1, w[1]):.1f} | {l[0] / max(1, l[1]):.1f}"
                   f" | {100 * w[2] / max(1, tot[0]):.0f}% | {100 * l[2] / max(1, tot[1]):.0f}% |")
    out.append("")


def table_buckets(out):
    out += ["### 对方装满第一桶的时刻、从沾水到满三桶（现状，三种玩家合起来）", "",
            "| 晚 | 场数 | 第一桶 中位秒 | 第一桶 最早一成 | 沾水→三桶 中位 | 最短 |", "|---|---|---|---|---|---|"]
    fs = [f for bot in BOTS for f in fights(rows(CFGS[0], bot))]
    for d in range(1, 9):
        ds = [f for f in fs if f["day"] == d]
        first = [f["calls"][1][0] / 10 for f in ds if f["calls"][1]]
        span = [(f["calls"][1][2] - f["touch"][1]) / 10 for f in ds if len(f["calls"][1]) >= 3 and f["touch"][1] >= 0]
        out.append(f"| {d} | {len(ds)} | {fmt(q(first, .5))} | {fmt(q(first, .1))} | {fmt(q(span, .5))} | {fmt(min(span) if span else None)} |")
    out.append("")


def table_trials(out):
    out += ["### 三种改法（只算不落库）", "",
            "第 3–7 晚：输的比例、所有场次时长中位；8 秒以上物品：我方每件每场平均触发几次。",
            "", "| 玩家 | 改法 | 局数 | 第3–7晚输 | 时长中位 | 十秒内结束 | 8 秒以上物品每场触发 | 过第八晚 |", "|---|---|---|---|---|---|---|---|"]
    for bot in BOTS:
        for cfg in CFGS:
            rs = rows(cfg, bot)
            if not rs:
                continue
            fs = [f for f in fights(rs) if 3 <= f["day"] <= 7]
            lost = sum(f["winner"] == 1 for f in fs)
            secs = [f["ticks"] / 10 for f in fs]
            slow = [u["rings"] for f in fs for u in f["units"] if u["side"] == 0 and u["secs"] >= 8]
            pass8 = sum(1 for r in rs if len(r["nights"]) >= 8 and r["nights"][7] == 0)
            out.append(f"| {BOT_NAME[bot]} | {CFG_NAME[cfg]} | {len(rs)} | {100 * lost / max(1, len(fs)):.0f}% | {fmt(q(secs, .5))}"
                       f" | {100 * sum(s <= 10 for s in secs) / max(1, len(secs)):.0f}% | {sum(slow) / max(1, len(slow)):.2f} | {100 * pass8 / len(rs):.0f}% |")
    out.append("")


def main():
    """可选参数：目录 前缀 改法列表 玩家列表，例：out/pre slow base,A,B,C good,random,heavy"""
    global CFGS, BOTS
    from pathlib import Path
    if len(sys.argv) > 1:
        SRC["dir"] = Path(sys.argv[1]) if Path(sys.argv[1]).is_absolute() else OUT.parent / sys.argv[1]
        SRC["prefix"] = sys.argv[2]
        CFGS = tuple(sys.argv[3].split(","))
        BOTS = tuple(sys.argv[4].split(","))
    from heavy.lab import ctx
    from heavy import lineups as L
    cat = ctx()[1]
    secs = {i: cat.items[i].get("secs", 0) for i in L.pool_ids(cat)}
    out = []
    table_trials(out)
    table_time(out, CFGS[0])
    table_idle(out)
    table_bands(out, secs)
    table_buckets(out)
    text = "\n".join(out)
    (OUT / "slow_tables.md").write_text(text, encoding="utf-8")
    print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
