"""把原型的真实对局导成 tests/fixtures/battles/*.json，给画面和引擎核对用。"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from heavy import lineups as L                       # noqa: E402
from heavy.engine import run_battle                  # noqa: E402
from heavy.lab import ctx, random_set                # noqa: E402
from heavy.rules import FIXTURES, PROTO              # noqa: E402

OUT = FIXTURES / "battles"


def save(name, day, me, foe, note, nails=0):
    rules, catalog = ctx()
    line = rules.water_line[day - 1]
    r = run_battle(me, foe, line, catalog, rules, nails=nails, log=True)
    data = {"note": note, "day": day, "line": line, "nails": nails, "me": me, "foe": foe,
            "result": {"winner": r.winner, "reason": r.reason, "ticks": r.ticks, "pressure": list(r.pressure)},
            "log": r.events}
    (OUT / f"{name}.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    breaks = sum(1 for e in r.events if e["k"] == "断")
    print(f"{name}: 赢 {r.winner} {r.reason} {r.ticks / 10} 秒 断 {breaks} 次 日志 {len(r.events)} 条")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rules, catalog = ctx()
    for day in (1, 2, 3, 5, 8):
        for seed in range(2):
            a, b = (L.to_side(g, day, rules, catalog) for g in random_set(seed * 7 + day, day, 2, catalog, rules))
            save(f"day{day}-{seed}", day, a, b, "随机阵容")
    evolved = json.loads((PROTO / "evolved.json").read_text(encoding="utf-8"))
    for day in ("3", "5", "8"):
        teams = [[None if g is None else tuple(g) for g in t] for t in (evolved[day][0][0], evolved[day][2][0])]
        a, b = (L.to_side(g, int(day), rules, catalog) for g in teams)
        save(f"strong{day}", int(day), a, b, "演化出来的强阵容互打")
    a = L.to_side([None if g is None else tuple(g) for g in evolved["8"][0][0]], 8, rules, catalog)
    b = L.to_side(random_set(3, 8, 1, catalog, rules)[0], 8, rules, catalog)
    save("nails", 8, a, b, "第八晚，封口四根钉", nails=4)


main()
