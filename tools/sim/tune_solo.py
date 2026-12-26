"""只靠一件就能赢的件压下去：第 3、4 晚架上只摆它一件，打当天的预制住户，赢的超过两成就压 12% 系数，量到线内为止。

  py -3 -X utf8 tools/sim/tune_solo.py [--rounds 5]

第 1、2 晚不量：那两晚的住户按设计放得很软（1–2 格薄货），随便一件都赢，不说明问题。
只写 data/tune.json。用 ills.solo 的量法（ills.py solo）。
"""
import argparse
import sys

import boot  # noqa: F401
import bench as B
from ills import SOLO_LINE, SOLO_TIER, job_solo
from tune import base_tunes, clamp, write

DAYS = (3, 4)
CUT = 12


def measure(lab, ids):
    import json
    from foes import FOES_DIR
    worst = {}
    for day in DAYS:
        foes = [[(u["id"], u["tier"]) for u in r["items"]]
                for r in json.loads((FOES_DIR / f"d{day}.json").read_text(encoding="utf-8"))]
        for i, v in zip(ids, lab.map(job_solo, [(i, SOLO_TIER[day], foes, day) for i in ids])):
            worst[i] = max(worst.get(i, 0), v)
    return worst


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--rounds", type=int, default=5)
    args = parser.parse_args()
    from heavy import lineups as L
    with B.open_lab() as lab:
        ids = L.pool_ids(lab.catalog)
        got = measure(lab, ids)
    for k in range(args.rounds):
        over = {i: v for i, v in got.items() if v > SOLO_LINE}
        print(f"第 {k + 1} 轮 超两成的 {len(over)} 件：" + "、".join(f"{i} {100 * v:.0f}%" for i, v in sorted(over.items(), key=lambda kv: -kv[1])))
        if not over:
            break
        tunes, items = base_tunes()
        write({i: clamp(items[i], tunes[i] * (100 - CUT) / 100) for i in over})
        with B.open_lab() as lab:        # 新系数要新开进程才吃得到
            got.update(measure(lab, list(over)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
