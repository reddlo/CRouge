"""三条老毛病专门重量（细则 20.7）：滚族偏强、一门大炮、第八天大件占便宜。

  py -3 -X utf8 tools/sim/ills.py families --days 5,8   单族专精循环赛
  py -3 -X utf8 tools/sim/ills.py cannon --days 3,5,8   最贵的一件占终局压力多少、挂哪、把钱摊平会怎样
  py -3 -X utf8 tools/sim/ills.py nobig --days 3,5,8    不许用三格件的种群打全开的
  py -3 -X utf8 tools/sim/ills.py solo --days 1,2,3,4  只靠一件打当天预制住户，赢的不许超过两成
  py -3 -X utf8 tools/sim/ills.py report                写 docs/reports/<日期>-三条老毛病.md

结果存 tools/sim/out/ills.json。只量，不改规则、不改单价。
"""
import argparse
import datetime
import sys

import boot  # noqa: F401
from boot import REPORTS
import bench as B
from heavy import lineups as L
from heavy.lab import evolve, job_score
from pool import FAMS


def store(key, value):
    got = B.load("ills") or {}
    got[key] = value
    B.save("ills", got)


def family_round(lab, day, seeds=(1, 2), keep=4, log=print):
    catalog = lab.catalog
    best = {}
    for fam in FAMS:
        only = {i for i, it in catalog.items.items() if fam in (it.get("fam"), it.get("fam2"))}
        best[fam] = [g for s in seeds for g in evolve(lab, day, seed=100 + s, pop=32, gens=12, foes=16, only=only)[:keep]]
        log(f"  第{day}天 {fam}族专精：{L.describe(best[fam][0], catalog)}")
    names = list(best)
    jobs = [(g, best[b], day) for a in names for b in names for g in best[a]]
    scores, table, k = lab.map(job_score, jobs, 1), {}, 0
    for a in names:
        for b in names:
            size = len(best[a])
            table[f"{a}{b}"] = sum(scores[k:k + size]) / size
            k += size
    mean = {a: sum(table[f"{a}{b}"] for b in names if b != a) / (len(names) - 1) for a in names}
    return {"mean": mean, "table": table, "top": {f: L.describe(best[f][0], catalog) for f in names}}


def flatten(genes, day, catalog, rules):
    from heavy.experiments import flatten as flat
    return flat(genes, day, catalog, rules)


def cannon(lab, day):
    """强阵容：终局压力集中度（bench.carry），加上把同样的钱摊平到每件上胜率掉多少。"""
    catalog, rules = lab.catalog, lab.rules
    tops = [run[0] for run in B.strong_of(day, catalog)]
    panel = B.greedy(lab, day, 24, seed=day * 100 + 9000) + tops
    now = lab.map(job_score, [(g, panel, day) for g in tops], 1)
    flat = lab.map(job_score, [(flatten(g, day, catalog, rules), panel, day) for g in tops], 1)
    out = B.carry(lab, day)
    out["胜率"] = sum(now) / len(now)
    out["摊平以后"] = sum(flat) / len(flat)
    return out


def nobig(lab, day, seeds=(21, 22, 23, 24)):
    catalog = lab.catalog
    small = {i for i in L.pool_ids(catalog) if catalog.items[i]["cells"] < 3}
    full = [g for run in B.strong_of(day, catalog) for g in run]
    mine = [g for s in seeds for g in evolve(lab, day, seed=s, pop=40, gens=16, foes=16, only=small)[:4]]
    got = lab.map(job_score, [(g, full, day) for g in mine], 1)
    big_cells = sum(catalog.items[i]["cells"] for g in full for i, _ in g if catalog.items[i]["cells"] == 3)
    all_cells = sum(catalog.items[i]["cells"] for g in full for i, _ in g)
    pool_big = sum(3 for i in L.pool_ids(catalog) if catalog.items[i]["cells"] == 3)
    pool_all = sum(catalog.items[i]["cells"] for i in L.pool_ids(catalog))
    return {"不用大件的胜率": sum(got) / len(got), "强阵容大件占格": big_cells / max(1, all_cells),
            "池子大件占格": pool_big / pool_all}


SOLO_TIER = {1: 0, 2: 0, 3: 1, 4: 1}
SOLO_LINE = 0.20


def job_solo(job):
    """架上只摆一件（试遍每个位置取最好的），打当天的预制住户，返回胜率。"""
    item_id, tier, foes, day = job
    rules, catalog = ctx_()
    size = catalog.items[item_id]["cells"]
    best = 0.0
    for k in range(rules.cells_by_day[day - 1] - size + 1):
        best = max(best, job_score(([None] * k + [(item_id, tier)], foes, day)))
    return best


def ctx_():
    from heavy.lab import ctx
    return ctx()


def solo(lab, day):
    """前四天：只靠一件就能赢预制住户的场次。超过两成的列出来，三格件单列。"""
    import json as _json
    from foes import FOES_DIR
    foes = [[(u["id"], u["tier"]) for u in r["items"]]
            for r in _json.loads((FOES_DIR / f"d{day}.json").read_text(encoding="utf-8"))]
    ids = L.pool_ids(lab.catalog)
    got = lab.map(job_solo, [(i, SOLO_TIER[day], foes, day) for i in ids])
    return {i: g for i, g in zip(ids, got)}


def write_report():
    got = B.load("ills") or {}
    out = [f"# 三条老毛病重量 {datetime.date.today().isoformat()}", "",
           "细则 20.7 留下的三条：滚族偏强；一门大炮挂梢段、别的都伺候它；第八天大件占便宜。只量，规则和单价的建议写在末尾，不自己改。", ""]
    for key in sorted(k for k in got if k.startswith("families")):
        day = key.split("_")[1]
        r = got[key]
        out += [f"## 单族专精循环赛 第 {day} 天", "",
                "每族只许用本族和带本族的桥件，各演化两轮各留四套，再十一族循环对打。", "",
                "| 族 | 打其余十族平均胜率 | 头名阵容 |", "|---|---|---|"]
        for fam, m in sorted(r["mean"].items(), key=lambda kv: -kv[1]):
            out.append(f"| {fam} | {100 * m:.0f}% | {r['top'][fam]} |")
        out.append("")
    cannons = {k.split("_")[1]: v for k, v in got.items() if k.startswith("cannon")}
    if cannons:
        out += ["## 一门大炮", "", "| 天 | 最大一件占终局压力（中位／九成） | 最贵的一件挂在 | 强阵容胜率 | 同样的钱摊平以后 |",
                "|---|---|---|---|---|"]
        for day, c in sorted(cannons.items()):
            out.append(f"| {day} | {100 * c.get('中位', 0):.0f}%／{100 * c.get('九成', 0):.0f}% | {c.get('最贵的挂在')} | "
                       f"{100 * c['胜率']:.0f}% | {100 * c['摊平以后']:.0f}% |")
        out.append("")
    bigs = {k.split("_")[1]: v for k, v in got.items() if k.startswith("nobig")}
    if bigs:
        out += ["## 大件占不占便宜", "", "不许用三格件的种群单独演化，再打全开的强阵容。50% 就是大件不占便宜。", "",
                "| 天 | 不用大件的胜率 | 强阵容里大件占格 | 池子里大件占格 |", "|---|---|---|---|"]
        for day, c in sorted(bigs.items()):
            out.append(f"| {day} | {100 * c['不用大件的胜率']:.0f}% | {100 * c['强阵容大件占格']:.0f}% | {100 * c['池子大件占格']:.0f}% |")
        out.append("")
    path = REPORTS / f"{datetime.date.today().isoformat()}-三条老毛病.md"
    path.write_text("\n".join(out), encoding="utf-8", newline="\n")
    return path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("cmd", choices=("families", "cannon", "nobig", "solo", "report"))
    parser.add_argument("--days", default="5,8")
    parser.add_argument("--procs", type=int, default=5)
    args = parser.parse_args()
    if args.cmd == "report":
        print(write_report())
        return 0
    days = [int(x) for x in args.days.split(",")]
    with B.open_lab(args.procs) as lab:
        for day in days:
            if args.cmd == "families":
                store(f"families_{day}", family_round(lab, day))
            elif args.cmd == "solo":
                got = solo(lab, day)
                store(f"solo_{day}", got)
                over = sorted(((v, i) for i, v in got.items() if v > SOLO_LINE), reverse=True)
                print(f"第 {day} 天只靠一件赢过两成的：" + "、".join(
                    f"{lab.catalog.items[i]['name']}{lab.catalog.items[i]['cells']}格 {100 * v:.0f}%" for v, i in over))
            elif args.cmd == "cannon":
                store(f"cannon_{day}", cannon(lab, day))
            else:
                store(f"nobig_{day}", nobig(lab, day))
            print(f"第 {day} 天 {args.cmd} 量完", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
