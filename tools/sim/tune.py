"""批量校准：只写 data/tune.json，物品文件一个字不动（总纲第 8 节）。

  py -3 -X utf8 tools/sim/tune.py margin      按上次量的边际，把超出 AIM±BAND 的往回拧
  py -3 -X utf8 tools/sim/tune.py line        单天超 ±12 或三天平均超 ±6 的往 0 拧
  py -3 -X utf8 tools/sim/tune.py strong      按强阵容出现率，老出现的压下去
  py -3 -X utf8 tools/sim/tune.py family      强阵容占格越过 1.8 倍或低于 0.6 倍的族，整族挪 6%
  py -3 -X utf8 tools/sim/tune.py show        列出 tune.json 和物品文件里不一样的
  加 --skip 粘 这一族（连带这一族的桥件）不动；加 --only a,b 只拧这几件

一轮之后要重量（sim.py run marginal --changed）再拧下一轮。两把尺子轮着用，理由见原型 heavy/tune.py：
只用边际会把条件苛刻的件抬到专精阵容里爆炸，所以不接雨的系数封顶 110，强阵容里老出现的另外压。
"""
import json
import sys

import boot  # noqa: F401
from boot import DATA
import analyze as A
from bench import load, strong_of
from pool import load_tune, raw_items

TUNE = DATA / "tune.json"
LOW, TOP, TOP_REACT = 40, 170, 110
AIM, BAND = 3.0, 4.0          # 目标比白板好 3 个点，±4 以内不动
GAIN, STEP = 1.1, 25          # 每差 1 个点改 1.1%，一轮至多改 25%


def base_tunes():
    """每件现在的系数：tune.json 优先，其次物品文件。"""
    over = load_tune()
    return {it["id"]: over.get(it["id"], it.get("tune", 100)) for _, _, it in raw_items()}, \
        {it["id"]: it for _, _, it in raw_items()}


def clamp(item, value):
    top = TOP_REACT if item.get("rain") == "none" else max(TOP, item.get("tune", 100))   # 物品线自己写过更高的，许到那么高
    return int(max(LOW, min(top, round(value))))


def by_margin():
    tunes, items = base_tunes()
    marg = A.item_margins(load("marginal") or {}, [i for i in tunes if i not in boot.EXCLUDED])
    changes = {}
    for item_id, (avg, _, _) in marg.items():
        off = avg - AIM
        if abs(off) <= BAND:
            continue
        step = max(-STEP, min(STEP, -off * GAIN))
        new = clamp(items[item_id], tunes[item_id] * (100 + step) / 100)
        if new != tunes[item_id]:
            changes[item_id] = new
    return changes


STASH = {"budou", "chenweng", "jieqiuluo", "qiudou", "yacaishi", "madai", "shijiu"}   # 统筹 12-27 点名
DAY_LINE, AVG_LINE = 12, 6     # 统筹 12-27：单天超 ±12 或三天平均超 ±6 才拧，往 0 拧


def by_margin_line():
    tunes, items = base_tunes()
    marg = A.item_margins(load("marginal") or {}, [i for i in tunes if i not in boot.EXCLUDED])
    changes = {}
    for item_id, (avg, per_day, _) in marg.items():
        if item_id in STASH:          # 存了再放：前低后高，份额拉不平，以第 5 天为准，第 8 天不超 +15 就算过
            d5, d8 = per_day.get(5, 0), per_day.get(8, 0)
            if abs(d5) <= DAY_LINE and d8 <= 15:
                continue
            off = d5 if abs(d5) > DAY_LINE else (d8 - 15) / 2
            step = max(-STEP, min(STEP, -off * GAIN))
            new = clamp(items[item_id], tunes[item_id] * (100 + step) / 100)
            if new != tunes[item_id]:
                changes[item_id] = new
            continue
        if abs(avg) <= AVG_LINE and all(abs(v) <= DAY_LINE for v in per_day.values()):
            continue
        off = avg if abs(avg) > 2 else max(per_day.values(), key=abs) / 3   # 平均不偏、单天偏的，按偏的那天的三分之一拧
        step = max(-STEP, min(STEP, -off * GAIN))
        new = clamp(items[item_id], tunes[item_id] * (100 + step) / 100)
        if new != tunes[item_id]:
            changes[item_id] = new
    return changes


def by_strong(days=(3, 5, 8)):
    from heavy.lab import ctx
    catalog = ctx()[1]
    tunes, items = base_tunes()
    strong = {d: strong_of(d, catalog) for d in days}
    seen = {}
    for got in A.item_presence(strong).values():
        for item_id, pct in got.items():
            seen[item_id] = max(seen.get(item_id, 0), pct)
    changes = {}
    for item_id, pct in seen.items():
        step = -15 if pct > 50 else -10 if pct > 35 else -6 if pct > 25 else 0
        new = clamp(items[item_id], tunes[item_id] * (100 + step) / 100)
        if step and new != tunes[item_id]:
            changes[item_id] = new
    return changes


FAM_HI, FAM_LO, FAM_STEP = 1.8, 0.6, 6     # 强阵容占格 ÷ 池子占格的线（统筹 12-26 定），越线整族挪 6%


def by_family(days=(3, 5, 8)):
    """强阵容里占格超过 1.8 倍的族整族压 6%，低于 0.6 倍的整族抬 6%（不接雨的不抬）。"""
    from heavy.lab import ctx
    from heavy import lineups as L
    catalog = ctx()[1]
    tunes, items = base_tunes()
    strong = {d: strong_of(d, catalog) for d in days}
    share = A.fam_share(strong, catalog, L.pool_ids(catalog))
    changes = {}
    for fam, (got, pool) in share.items():
        ratio = got / pool if pool else 1
        step = -FAM_STEP if ratio > FAM_HI else FAM_STEP if ratio < FAM_LO else 0
        if not step:
            continue
        print(f"  {fam} 族 {ratio:.2f} 倍 → 整族 {step:+d}%")
        for item_id, it in items.items():
            if it["fam"] != fam or item_id in boot.EXCLUDED or (step > 0 and it.get("rain") == "none"):
                continue
            new = clamp(it, tunes[item_id] * (100 + step) / 100)
            if new != tunes[item_id]:
                changes[item_id] = new
    return changes


def write(changes):
    over = json.loads(TUNE.read_text(encoding="utf-8")) if TUNE.exists() else {}
    over.update(changes)
    body = "{\n" + ",\n".join(f'"{k}":{v}' for k, v in sorted(over.items())) + "\n}\n"
    TUNE.write_text(body, encoding="utf-8", newline="\n")


def main():
    how = sys.argv[1] if len(sys.argv) > 1 else "show"
    skip = set(sys.argv[sys.argv.index("--skip") + 1]) if "--skip" in sys.argv else set()   # 例：--skip 粘
    _, items = base_tunes()
    if how == "show":
        for k, v in sorted(load_tune().items()):
            print(f"{items[k]['name'] if k in items else k}({k}) {items.get(k, {}).get('tune')} → {v}")
        return 0
    changes = by_margin() if how == "margin" else by_margin_line() if how == "line" else by_strong() if how == "strong" else by_family()
    changes = {k: v for k, v in changes.items() if items[k]["fam"] not in skip and items[k].get("fam2") not in skip}
    if "--only" in sys.argv:          # 例：--only jian,nipen  只拧这几件（别的件存着的边际是旧的时候用）
        only = set(sys.argv[sys.argv.index("--only") + 1].split(","))
        changes = {k: v for k, v in changes.items() if k in only}
    write(changes)
    print(f"{how}：改了 {len(changes)} 件")
    for k, v in sorted(changes.items(), key=lambda kv: kv[1]):
        print(f"  {items[k]['name']} → {v}")
    print("--items " + ",".join(sorted(changes)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
