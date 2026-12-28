"""第 0 档的坡度（统筹 12-28）：会摆的玩家每晚输的比例要一点点变难，不许第 6 晚一夜翻倍。

  py -3 -X utf8 tools/sim/slope0.py 3=0.6 4=0.7 5=0.85 6=x0.96

第 3–5 晚：「天=比例」，第 0 档的件数和份额从「减过陪衬的最轻一版」往「改坡度前的旧阵容」
插这么多；两头（最轻一版、旧阵容）头一次跑时记在 tools/sim/slope0_base.json，重跑不会越插越重。
第 1、2、3 档：旧阵容的件，份额是旧份额 ×1、×1.12、×1.24（照同样的形状往上抬）。
第 6–8 晚：「天=x倍数」，第 0 档份额乘这个数；第 1–3 档照 rank_foes 的规矩每档多 12%。
花招件不拿、不跨★线，招和话不动。
"""
import json
import sys

import boot  # noqa: F401
from boot import ROOT
from foes import FOES_DIR
from heavy import lineups as L
from heavy.lab import ctx
from rank_foes import STEP_68, shrink
from retier import retier, star_lock

BASE = ROOT / "tools" / "sim" / "slope0_base.json"
UP = {1: 1.0, 2: 1.12, 3: 1.24}


def main():
    rules, cat = ctx()
    keep = json.loads(BASE.read_text(encoding="utf-8")) if BASE.exists() else {}
    for spec in sys.argv[1:]:
        d, v = spec.split("=")
        day = int(d)
        p = FOES_DIR / f"d{day}.json"
        rows = json.loads(p.read_text(encoding="utf-8"))
        base = L.tier_points(day, rules)
        for r in rows:
            keys = r.get("key", [])
            lock = lambda src: star_lock(src, keys, cat)
            if v.startswith("x"):
                lite = keep.setdefault(r["id"], {"pts_pct": r["pts_pct"]})
                r["pts_pct"] = max(1, round(lite["pts_pct"] * float(v[1:])))
                r["items"] = retier(r["items"], base * r["pts_pct"] // 100, cat, lock(r["items"]))
                for k in (1, 2, 3):
                    pts = round(r["pts_pct"] * (1 + STEP_68 * k))
                    r["by_rank"][str(k)] = {"pts_pct": pts, "items": retier(r["items"], base * pts // 100, cat, lock(r["items"]))}
                continue
            lite = keep.setdefault(r["id"], {"pts_pct": r["pts_pct"], "n": len(r["items"]), "old": r["by_rank"]["3"]})
            o = lite["old"]
            f = float(v)
            n = round(lite["n"] + (len(o["items"]) - lite["n"]) * f)
            r["pts_pct"] = round(lite["pts_pct"] + (o["pts_pct"] - lite["pts_pct"]) * f)
            src = shrink(o["items"], keys, n)
            r["items"] = retier(src, base * r["pts_pct"] // 100, cat, lock(src))
            for k in (1, 2, 3):
                pts = round(o["pts_pct"] * UP[k])
                r["by_rank"][str(k)] = {"pts_pct": pts, "items": retier(o["items"], base * pts // 100, cat, lock(o["items"]))}
        body = "[\n" + ",\n".join(json.dumps(x, ensure_ascii=False) for x in rows) + "\n]\n"
        p.write_text(body, encoding="utf-8", newline="\n")
        print(f"第{day}晚 {v}：件数 " + " ".join(str(len(r['items'])) for r in rows) + "；份额 " + " ".join(str(r['pts_pct']) for r in rows))
    BASE.write_text(json.dumps(keep, ensure_ascii=False, indent=0), encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
