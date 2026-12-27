"""难度档（第 1 档起，给赢过的人）的对手：以现在 data/foes 为第 0 档，每套另写 by_rank {"1","2","3"}。

  py -3 -X utf8 tools/sim/rank_foes.py out/d3.s0 out/d4.s0 ...     （s0 = 改坡度之前的旧阵容）

第 3–5 晚：件数和份额从第 0 档按比例插到旧阵容（统筹 12-27：旧份额大约就是第 3 档）。
第 6–8 晚：坡度时这几晚反而加强过，旧阵容不比第 0 档难，就按份额每档多 STEP_68。
花招件不拿、不跨★线；by_rank 里只放 items 和 pts_pct，招和话照第 0 档。
"""
import json
import sys
from pathlib import Path

import boot  # noqa: F401
from foes import FOES_DIR
from heavy import lineups as L
from heavy.lab import ctx
from retier import retier, star_lock

STEP_68 = 0.12
FRAC = {1: 0.5, 2: 0.8, 3: 1.0}   # 第 3–5 晚往旧阵容插的比例：会摆的在旧阵容上第 3–5 晚才开始输，线性插第 1、2 档太松（12-27 量）


def shrink(items, keys, keep):
    items = list(items)
    while len(items) > keep:
        idx = [k for k in range(len(items) - 1, -1, -1) if items[k]["id"] not in keys]
        if not idx:
            break
        items.pop(idx[0])
    return items


def main():
    rules, cat = ctx()
    for path in sys.argv[1:]:
        old = {r["id"]: r for r in json.loads(Path(path).read_text(encoding="utf-8"))}
        day = int(Path(path).name[1])
        p = FOES_DIR / f"d{day}.json"
        rows = json.loads(p.read_text(encoding="utf-8"))
        base = L.tier_points(day, rules)
        for r in rows:
            o = old[r["id"]]
            keys = r.get("key", [])
            r["by_rank"] = {}
            for k in (1, 2, 3):
                if day <= 5:
                    n = round(len(r["items"]) + (len(o["items"]) - len(r["items"])) * FRAC[k])
                    pts = round(r["pts_pct"] + (o["pts_pct"] - r["pts_pct"]) * FRAC[k])
                    src = shrink(o["items"], keys, n)
                else:
                    pts = round(r["pts_pct"] * (1 + STEP_68 * k))
                    src = r["items"]
                items = retier(src, base * pts // 100, cat, star_lock(src, keys, cat))
                r["by_rank"][str(k)] = {"pts_pct": pts, "items": items}
        body = "[\n" + ",\n".join(json.dumps(x, ensure_ascii=False) for x in rows) + "\n]\n"
        p.write_text(body, encoding="utf-8", newline="\n")
        print(f"第{day}晚 by_rank 写好：第 3 档件数 " + " ".join(str(len(r['by_rank']['3']['items'])) for r in rows))
    return 0


if __name__ == "__main__":
    sys.exit(main())
