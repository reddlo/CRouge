"""构筑和数值平衡的量具入口：成批起 Godot 打整局，至多 4 个进程、低优先级。

  py -3 -X utf8 tools/sim/balance/drive.py base --runs 100 --tag b0          第 0 档三种玩家（和模拟台同一把尺子：第一局、种子 901 起）
  py -3 -X utf8 tools/sim/balance/drive.py pro --runs 100 --tag fam_滚 --fam 滚   第三局以后的规则，强开一族、只买这一族
  py -3 -X utf8 tools/sim/balance/drive.py pro --runs 100 --tag all            不限族的会摆玩家（第三局以后的规则）
  py -3 -X utf8 tools/sim/balance/drive.py pro --runs 100 --tag no_plank --no plank   关掉一套系统（plank part nest quest dent bridge）
  py -3 -X utf8 tools/sim/balance/drive.py show <tag> [<tag>…]                 把存下的结果印成表

结果一局一行存在 tools/sim/out/bal/<tag>_<k>.jsonl，不进库。区间一律是 Wilson 95%。
"""
import argparse
import json
import math
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "tools" / "sim" / "out" / "bal"
GODOT = "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
PROCS = 4


def godot(script, args, timeout=7200):
    cmd = [GODOT, "--headless", "--path", str(ROOT), "-s", script, "--"] + [str(a) for a in args]
    got = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout,
                         creationflags=getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0))
    return [line for line in (got.stdout + got.stderr).splitlines() if "ERROR" in line]


def wilson(k, n):
    """(中点, 下, 上)，都是 0–1。"""
    if n == 0:
        return 0.0, 0.0, 1.0
    z = 1.96
    p = k / n
    den = 1 + z * z / n
    mid = (p + z * z / (2 * n)) / den
    half = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / den
    return p, max(0.0, mid - half), min(1.0, mid + half)


def fan(script, runs, seed0, tag, extra, procs=PROCS):
    OUT.mkdir(parents=True, exist_ok=True)
    per = math.ceil(runs / procs)
    jobs = [(seed0 + k * per, min(per, runs - k * per)) for k in range(procs) if runs - k * per > 0]
    outs = [OUT / f"{tag}_{k}.jsonl" for k in range(len(jobs))]
    for o in OUT.glob(f"{tag}_*.jsonl"):
        o.unlink()
    with ThreadPoolExecutor(len(jobs)) as ex:
        futs = [ex.submit(godot, script, ["--mode", "run", "--seed", s, "--runs", n, "--out", o] + list(extra))
                for (s, n), o in zip(jobs, outs)]
        errs = [e for f in futs for e in f.result()]
    return errs


def load(tag):
    rows = []
    for o in sorted(OUT.glob(f"{tag}_*.jsonl")):
        for line in o.read_text(encoding="utf-8").splitlines():
            if line.strip():
                rows.append(json.loads(line))
    return rows


def stats(rows):
    n = len(rows)
    pass8 = sum(1 for r in rows if len(r["nights"]) >= 8 and r["nights"][7] == 0)
    by_day = {}
    for r in rows:
        for d, w in enumerate(r["nights"], 1):
            by_day.setdefault(d, []).append(w)
    return {"n": n, "pass8": pass8, "p": wilson(pass8, n),
            "lose": {d: (sum(ws), len(ws)) for d, ws in sorted(by_day.items())},
            "problems": [r["problem"] for r in rows if r.get("problem")],
            "errors": sum(int(r.get("battle_errors", 0)) for r in rows)}


def line(tag, st):
    p, lo, hi = st["p"]
    lose = " ".join(f"{100 * k / max(1, m):3.0f}" for k, m in st["lose"].values())
    return f"{tag:<22} n={st['n']:<4} 过第八晚 {100 * p:5.1f}% [{100 * lo:4.1f},{100 * hi:4.1f}]  每晚输% {lose}  卡住 {len(st['problems'])} 报错 {st['errors']}"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=("base", "pro", "show"))
    ap.add_argument("tags", nargs="*")
    ap.add_argument("--runs", type=int, default=100)
    ap.add_argument("--seed", type=int, default=901)
    ap.add_argument("--tag", default="x")
    ap.add_argument("--fam", default="")
    ap.add_argument("--pure", action="store_true", help="只买主族是它的，不买桥件")
    ap.add_argument("--no", default="", help="关掉的系统，逗号分开：plank part nest quest dent bridge")
    ap.add_argument("--first", action="store_true", help="按第一局的规则（默认第三局以后）")
    ap.add_argument("--freeze", type=int, default=0, help="一招鲜：这一天打完以后只买架上已有的同名件")
    ap.add_argument("--bots", default="good,vet_滚,random")
    ap.add_argument("--rank", type=int, default=0, help="难度档（只对 base 管用）；对手取 by_rank 里至多第 3 档")
    ap.add_argument("--hard", action="store_true", help="base：不算头一局的放软，量第二局起第 0 档的线")
    ap.add_argument("--unwon", action="store_true", help="base：第二局起、还没赢下过第八晚的那一段")
    ap.add_argument("--only", default="", help="只买这几件（逗号分开），量一套固定阵容")
    ap.add_argument("--extra", default="")
    args = ap.parse_args()
    t = time.time()
    if args.cmd == "base":
        for bot in args.bots.split(","):
            extra = ["--rank", args.rank, "--bot", bot] + (["--fast"] if bot == "good" else [])
            if args.hard:
                extra.append("--hard")
            if args.unwon:
                extra.append("--unwon")
            if args.rank > 0:
                extra += ["--foe-rank", min(3, args.rank)]
            tag = f"{args.tag}_{bot}"
            errs = fan("tools/sim/smart.gd", args.runs, args.seed, tag, extra)
            print(line(tag, stats(load(tag))), errs[:3], flush=True)
    elif args.cmd == "pro":
        extra = []
        for k in ("fam", "no", "only"):
            if getattr(args, k):
                extra += [f"--{k}", getattr(args, k)]
        if args.pure:
            extra.append("--pure")
        if args.first:
            extra.append("--first")
        if args.freeze:
            extra += ["--freeze", args.freeze]
        extra += args.extra.split()
        errs = fan("tools/sim/balance/run.gd", args.runs, args.seed, args.tag, extra)
        print(line(args.tag, stats(load(args.tag))), errs[:3], flush=True)
    else:
        for tag in args.tags:
            print(line(tag, stats(load(tag))))
    print(f"用了 {time.time() - t:.0f} 秒", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
