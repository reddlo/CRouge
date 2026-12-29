"""把 tools/sim/out/bal 里的整局结果印成诊断报告用的表（Markdown）。

  py -3 -X utf8 tools/sim/balance/report.py [--prefix a] > 表.md
"""
import argparse
import math
import sys
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import drive  # noqa: E402
import items  # noqa: E402

FAMS = ("滚", "摞", "粘", "顶", "溢", "憋", "套", "捎", "攒", "晃", "捞")
SYS = (("plank", "木板"), ("part", "配件"), ("nest", "放进肚里"), ("quest", "委托"), ("dent", "强化"), ("bridge", "桥件"),
       ("all", "五套系统全关"))


def merged(tags):
    rows = []
    for t in tags:
        rows += drive.load(t)
    return rows


def pct(k, n):
    p, lo, hi = drive.wilson(k, n)
    return f"{100 * p:.0f}% [{100 * lo:.0f}, {100 * hi:.0f}]"


def nights(rows, days=(5, 6, 7, 8)):
    out = []
    for d in days:
        ws = [r["nights"][d - 1] for r in rows if len(r["nights"]) >= d]
        out.append(f"{100 * sum(ws) / max(1, len(ws)):.0f}")
    return " / ".join(out)


def diff(a, b):
    """两组过第八晚比例之差（百分点）和 95% 区间半宽。"""
    pa, pb = a["pass8"] / a["n"], b["pass8"] / b["n"]
    half = 1.96 * math.sqrt(pa * (1 - pa) / a["n"] + pb * (1 - pb) / b["n"])
    return 100 * (pa - pb), 100 * half


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--prefix", default="a")
    ap.add_argument("--base", default="b")
    args = ap.parse_args()
    px = args.prefix
    tags_of = lambda name: [t for t in (f"{px}_{name}", f"{px}2_{name}") if drive.load(t)]

    print("### 第 0 档三种玩家（第一局规则）\n\n| 玩家 | 局数 | 过第八晚 | 每晚输 %（1–8） |\n|---|---|---|---|")
    for bot, cn in (("good", "会摆的（BotGood 快档）"), ("vet_滚", "滚球老手"), ("random", "随手的")):
        rows = drive.load(f"{args.base}_{bot}")
        if rows:
            st = drive.stats(rows)
            print(f"| {cn} | {st['n']} | {pct(st['pass8'], st['n'])} | {nights(rows, range(1, 9))} |")

    allr = merged(tags_of("all"))
    sa = drive.stats(allr)
    print(f"\n### 各族专精（第三局以后的规则）\n\n不限族的会摆玩家：{sa['n']} 局，过第八晚 {pct(sa['pass8'], sa['n'])}，第 5–8 晚输 {nights(allr)}。\n")
    print("| 族 | 局数 | 过第八晚 | 和不限族比 | 第 5／6／7／8 晚输 % | 第八晚本族占格 |\n|---|---|---|---|---|---|")
    fam_rows = []
    for f in FAMS:
        rows = merged(tags_of(f"fam_{f}"))
        if not rows:
            continue
        st = drive.stats(rows)
        d, h = diff(st, sa)
        r8 = [r for r in rows if len(r["shelves"]) >= 8]
        share = sum(r["shelves"][7]["mine"] / max(1, r["shelves"][7]["cells"]) for r in r8) / max(1, len(r8))
        fam_rows.append((st["pass8"] / st["n"], f"| {f} | {st['n']} | {pct(st['pass8'], st['n'])} | {d:+.0f} ±{h:.0f} | {nights(rows)} | {100 * share:.0f}% |"))
    for _, line in sorted(fam_rows, reverse=True):
        print(line)
    if fam_rows:
        ps = [p for p, _ in fam_rows]
        print(f"\n最强和最弱相差 {100 * (max(ps) - min(ps)):.0f} 个百分点；十一族平均 {100 * sum(ps) / len(ps):.0f}%；最弱是不限族的 {100 * min(ps) / (sa['pass8'] / sa['n']):.0f}%。")

    print("\n### 关掉一套系统\n\n| 关掉 | 局数 | 过第八晚 | 和全开比（负数 = 这套系统在帮忙） | 第 5／6／7／8 晚输 % |\n|---|---|---|---|---|")
    for key, cn in SYS:
        rows = merged(tags_of(f"no_{key}"))
        if not rows:
            continue
        st = drive.stats(rows)
        d, h = diff(st, sa)
        print(f"| {cn} | {st['n']} | {pct(st['pass8'], st['n'])} | {d:+.0f} ±{h:.0f} | {nights(rows)} |")
    for name, cn in (("freeze3", "第 3 晚后只买架上已有的同名件"),):
        rows = merged(tags_of(name))
        if rows:
            st = drive.stats(rows)
            d, h = diff(st, sa)
            print(f"\n{cn}：{st['n']} 局，过第八晚 {pct(st['pass8'], st['n'])}，和不限的比 {d:+.0f} ±{h:.0f}，第 5–8 晚输 {nights(rows)}。")

    use = defaultdict(int)
    for r in allr:
        for k, v in r.get("used", {}).items():
            use[k] += v
    print("\n不限族玩家每局平均用到：" + "、".join(f"{k} {v / max(1, len(allr)):.1f}" for k, v in sorted(use.items())))

    # 逐件
    rows = items.collect(f"{px}")
    tab = items.table(rows, 20)
    print(f"\n### 逐件（{len(rows)} 局合计）\n")
    strong = [t for t in tab if t["late_d"] is not None and t["late_n"] >= 20 and (t["late_d"] >= 40 or (t["late_d"] >= 28 and (t["take"] or 0) >= 0.55 and t["seen"] >= 20))]
    strong.sort(key=lambda t: -t["late_d"])
    head = "| 物品 | 族 | 格 | 见到买得起 | 拿率 | 上架晚数 | 换白板（全程） | 换白板（第 6–8 晚） |\n|---|---|---|---|---|---|---|---|"
    row = lambda t: f"| {t['name']} `{t['id']}` | {t['fam']} | {t['cells']} | {t['seen']} | {'—' if t['take'] is None else '%.0f%%' % (100 * t['take'])} | {t['nights']} | {'—' if t['d'] is None else '%+.0f' % t['d']} | {'—' if t['late_d'] is None else '%+.0f（%d 晚）' % (t['late_d'], t['late_n'])} |"
    print("**明显过强**（第 6–8 晚换成白板掉 40 点以上；或掉 28 点以上且见到多半就拿）\n\n" + head)
    for t in strong:
        print(row(t))
    dead = [t for t in tab if t["nights"] >= 30 and t["d"] is not None and t["d"] <= 3]
    dead.sort(key=lambda t: t["d"])
    print("\n**上架了也等于白板**（上架 30 晚以上，换成白板胜率掉不到 3 点）\n\n" + head)
    for t in dead:
        print(row(t))
    shun = [t for t in tab if t["seen"] >= 20 and t["take"] <= 0.2 and t not in dead]
    shun.sort(key=lambda t: t["take"])
    print("\n**见到也不拿**（见到且买得起 20 次以上，拿率不到两成）\n\n" + head)
    for t in shun:
        print(row(t))
    never = [t for t in tab if t["seen"] < 8]
    print(f"\n没量到的（见到不足 8 次）{len(never)} 件：" + "、".join(t["name"] for t in never))

    print("\n**各族物品平均**\n\n| 族（按主族） | 件数 | 平均拿率 | 平均换白板（全程） | 平均换白板（第 6–8 晚） |\n|---|---|---|---|---|")
    by = defaultdict(list)
    for t in tab:
        by[t["fam"][0]].append(t)
    for f in FAMS:
        ts = by[f]
        tk = [t["take"] for t in ts if t["seen"] >= 12]
        dd = [t["d"] for t in ts if t["d"] is not None]
        ld = [t["late_d"] for t in ts if t["late_d"] is not None]
        avg = lambda v: sum(v) / max(1, len(v))
        print(f"| {f} | {len(ts)} | {100 * avg(tk):.0f}% | {avg(dd):+.1f} | {avg(ld):+.1f} |")


if __name__ == "__main__":
    main()
