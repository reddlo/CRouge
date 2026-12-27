"""难度坡度：第 3–8 晚的对手拿掉陪衬、再按份额重分档次（花招件不拿、不跨★线）。

  py -3 -X utf8 tools/sim/slope.py 3=3:0.5,4=4:0.6,5=5:0.7      第 3 晚每套至多留 3 件、份额乘 0.5……
  py -3 -X utf8 tools/sim/slope.py 6=:1.1                         件数不动，份额乘 1.1

拿掉的是最外头、招里没点名的件；拿掉以后份额再乘，档次照 retier 重分。招和话照 foes.write_day 的规矩留着。
"""
import json
import sys

import boot  # noqa: F401
from foes import FOES_DIR, write_day
from heavy import lineups as L
from heavy.lab import ctx
from retier import retier, star_lock


def main():
    rules, cat = ctx()
    for spec in sys.argv[1:]:
        d, rest = spec.split("=")
        keep, f = rest.split(":")
        day = int(d)
        rows = json.loads((FOES_DIR / f"d{day}.json").read_text(encoding="utf-8"))
        base = L.tier_points(day, rules)
        for r in rows:
            items = list(r["items"])
            if keep:
                while len(items) > int(keep):
                    idx = [k for k in range(len(items) - 1, -1, -1) if items[k]["id"] not in r.get("key", [])]
                    if not idx:
                        break
                    items.pop(idx[0])
            r["pts_pct"] = max(1, round(r["pts_pct"] * float(f)))
            r["items"] = retier(items, base * r["pts_pct"] // 100, cat, star_lock(items, r.get("key", []), cat))
        write_day(day, rows)
        print(f"第{day}晚 至多 {keep or '不限'} 件、份额 ×{f}：件数 " + " ".join(str(len(r['items'])) for r in rows)
              + "；份额 " + " ".join(str(r["pts_pct"]) for r in rows))
    return 0


if __name__ == "__main__":
    sys.exit(main())
