"""每晚战斗时长和每天结束剩的金币（smart.py run 存的 out/runs_<bot>_*.jsonl，要带 fights 字段）。

  py -3 -X utf8 tools/sim/fights.py smart good
"""
import glob
import json
import sys

from boot import OUT


def rows(bot):
    out = []
    for f in glob.glob(str(OUT / f"runs_{bot}_*.jsonl")):
        for line in open(f, encoding="utf-8"):
            if line.strip():
                out.append(json.loads(line))
    return out


def med(xs):
    xs = sorted(xs)
    return xs[len(xs) // 2] if xs else 0


def main():
    for bot in sys.argv[1:]:
        rs = rows(bot)
        n = len(rs)
        pass8 = sum(1 for r in rs if len(r["nights"]) >= 8 and r["nights"][7] == 0)
        lose37 = sum(sum(1 for d, w in enumerate(r["nights"], 1) if 3 <= d <= 7 and w == 1) for r in rs) / max(1, n)
        print(f"== {bot}：{n} 局，过第八晚 {100 * pass8 / max(1, n):.1f}%，第 3–7 晚平均输 {lose37:.2f} 晚")
        print("晚 | 场数 | 输 | 中位秒 | 十秒内 | 四十秒耗满 | 开打前剩金币中位 | 剩金币九成")
        for d in range(1, 9):
            fs = [f for r in rs for f in r.get("fights", []) if f["day"] == d]
            if not fs:
                continue
            secs = [f["ticks"] / 10 for f in fs]
            money = [f["money"] for f in fs]
            lost = sum(f["winner"] == 1 for f in fs)
            print(f"{d} | {len(fs)} | {100 * lost / len(fs):.0f}% | {med(secs):.1f} | {100 * sum(s <= 10 for s in secs) / len(fs):.0f}%"
                  f" | {100 * sum(s >= 40 for s in secs) / len(fs):.0f}% | {med(money)} | {sorted(money)[len(money) * 9 // 10]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
