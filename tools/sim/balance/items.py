"""逐件看：把整局记录里的「逛摊买没买」和「换成白板还赢不赢」按物品汇总。

  py -3 -X utf8 tools/sim/balance/items.py a_ [--min 12] [--json out.json]     汇总所有以 a_ 开头的结果

两把尺子，都来自真打当晚对手的整局：
  拿率 = 见到且买得起的次数里买下的比例（电脑买不买是试打今晚对手比出来的）；
  换白板 = 它在架上的那些晚上，原样赢的比例 − 换成同大小同档白板赢的比例（百分点）。
"""
import argparse
import glob
import json
import sys
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import drive  # noqa: E402


def catalog():
    out = {}
    for f in sorted(glob.glob(str(drive.ROOT / "data" / "items" / "*.json"))):
        for it in json.loads(Path(f).read_text(encoding="utf-8")):
            out[it["id"]] = it
    return out


def collect(prefix, skip=("a_no_", "a_freeze")):
    rows = []
    tags = sorted({p.name.rsplit("_", 1)[0] for p in drive.OUT.glob(f"{prefix}*.jsonl")})
    for tag in tags:
        if any(tag.startswith(s) for s in skip):
            continue
        rows += drive.load(tag)
    return rows


def tally(rows):
    seen = defaultdict(lambda: [0, 0])          # id → [买得起见过, 买了]
    marg = defaultdict(lambda: [0, 0, 0])       # id → [上架晚数, 原样赢, 白板赢]
    late = defaultdict(lambda: [0, 0, 0])       # 第 6–8 晚
    for r in rows:
        for k, can, bought in r.get("offers", []):
            _, _, iid, _ = k.split("|")
            if can:
                seen[iid][0] += 1
                seen[iid][1] += bought
        for day, iid, _tier, base, blank in r.get("marg", []):
            for tab in ([marg, late] if day >= 6 else [marg]):
                tab[iid][0] += 1
                tab[iid][1] += base
                tab[iid][2] += blank
    return seen, marg, late


def table(rows, min_n=12):
    cat = catalog()
    seen, marg, late = tally(rows)
    out = []
    for iid, it in cat.items():
        s, m, lt = seen[iid], marg[iid], late[iid]
        out.append({"id": iid, "name": it["name"], "fam": it["fam"] + ("×" + it["fam2"] if it["fam2"] else ""), "cells": it["cells"],
                    "role": it["role"], "seen": s[0], "take": s[1] / s[0] if s[0] else None,
                    "nights": m[0], "d": 100 * (m[1] - m[2]) / m[0] if m[0] >= min_n else None,
                    "late_n": lt[0], "late_d": 100 * (lt[1] - lt[2]) / lt[0] if lt[0] >= min_n else None})
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("prefix")
    ap.add_argument("--min", type=int, default=12)
    ap.add_argument("--json", default="")
    args = ap.parse_args()
    rows = collect(args.prefix)
    tab = table(rows, args.min)
    if args.json:
        Path(args.json).write_text(json.dumps(tab, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{len(rows)} 局；量到拿率的 {sum(1 for t in tab if t['seen'] >= args.min)} 件，量到换白板的 {sum(1 for t in tab if t['d'] is not None)} 件")
    ok = [t for t in tab if t["seen"] >= args.min]
    ok.sort(key=lambda t: t["take"])
    fmt = lambda t: f"{t['name']}({t['id']}) {t['fam']} {t['cells']}格 见{t['seen']} 拿{100 * t['take']:.0f}% 上架{t['nights']}晚 换白板{'%+.0f' % t['d'] if t['d'] is not None else '—'} 后三晚{'%+.0f' % t['late_d'] if t['late_d'] is not None else '—'}"
    print("—— 拿率最低 40 件 ——")
    for t in ok[:40]:
        print(fmt(t))
    print("—— 拿率最高 30 件 ——")
    for t in ok[-30:]:
        print(fmt(t))
    dd = [t for t in tab if t["d"] is not None]
    dd.sort(key=lambda t: t["d"])
    print("—— 换白板最差 25 件 ——")
    for t in dd[:25]:
        print(fmt(t))
    print("—— 换白板最好 25 件 ——")
    for t in dd[-25:]:
        print(fmt(t))


if __name__ == "__main__":
    main()
