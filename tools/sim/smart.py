"""用骨架线的会摆玩家（BotSmart）量预制住户。并行起 Godot 跑 tools/sim/smart.gd。

  py -3 -X utf8 tools/sim/smart.py run --runs 64            整局：每晚换成预制住户，第 3–7 晚输几晚、过第八晚几成
  py -3 -X utf8 tools/sim/smart.py eval --days 3,4,5,6      逐套：存下的开打前状态里，BotSmart 重摆后住户赢几成、照原样赢几成
  py -3 -X utf8 tools/sim/smart.py summary                  把上面两样汇总印出来

run 会顺带把每晚开打前的状态存进 tools/sim/out/snaps/，eval 读它们；先 run 再 eval。
误差：整局和逐套的比例都给 95% 区间（正态近似，±1.96·√(p(1−p)/n)）。
"""
import argparse
import json
import math
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

from boot import OUT, ROOT

GODOT = "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
SNAPS = OUT / "snaps"            # 会摆的玩家（BotSmart）存的
CASUAL = OUT / "snaps_casual"     # 随手玩家（BotBrain random：随手买、随手摆、不重摆）存的
PROCS = 4          # 主人在用这台电脑：批量进程至多 4 个（统筹 12-28）


def godot(args, timeout=3600):
    cmd = [GODOT, "--headless", "--path", str(ROOT), "-s", "tools/sim/smart.gd", "--"] + args
    got = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout,
                         creationflags=getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0))
    errs = [line for line in (got.stdout + got.stderr).splitlines() if "ERROR" in line or "SCRIPT" in line]
    return got.returncode, errs


def ci(p, n):
    return 1.96 * math.sqrt(max(p * (1 - p), 1e-9) / max(n, 1))


# ---------- run ----------

def run_runs(runs, seed0=1, rank=0, tag="runs", procs=PROCS, bot="smart", snaps=None, extra=()):
    snaps = snaps or {"smart": SNAPS, "random": CASUAL}.get(bot, OUT / f"snaps_{bot}")
    snaps.mkdir(parents=True, exist_ok=True)
    per = math.ceil(runs / procs)
    jobs = [(seed0 + k * per, min(per, runs - k * per)) for k in range(procs) if runs - k * per > 0]
    outs = [OUT / f"{tag}_{k}.jsonl" for k in range(len(jobs))]
    with ThreadPoolExecutor(len(jobs)) as ex:
        futs = [ex.submit(godot, ["--mode", "run", "--seed", str(s), "--runs", str(n), "--rank", str(rank),
                                  "--snaps", str(snaps), "--out", str(o), "--bot", bot] + list(extra)) for (s, n), o in zip(jobs, outs)]
        errs = [e for f in futs for e in f.result()[1]]
    rows = [json.loads(line) for o in outs if o.exists() for line in o.read_text(encoding="utf-8").splitlines()]
    return rows, errs


def run_stats(rows):
    n = len(rows)
    lose37 = [sum(1 for d, w in enumerate(r["nights"], 1) if 3 <= d <= 7 and w == 1) for r in rows]
    reached8 = [r for r in rows if len(r["nights"]) >= 8]
    pass8 = sum(1 for r in reached8 if r["nights"][7] == 0)
    by_day = {}
    for r in rows:
        for d, w in enumerate(r["nights"], 1):
            by_day.setdefault(d, []).append(w)
    out = {"局数": n, "第3到7晚平均输": sum(lose37) / n, "走到第八晚": len(reached8),
           "过第八晚(全部局)": pass8 / n, "过第八晚±": ci(pass8 / n, n),
           "各晚玩家输的比例": {d: (sum(w == 1 for w in ws) / len(ws), len(ws)) for d, ws in sorted(by_day.items())},
           "打法": styles(rows),
           "问题": [r["problem"] for r in rows if r["problem"]] + [f"{r['seed']} 战斗报错 {r['battle_errors']}" for r in rows if r["battle_errors"]]}
    return out


def styles(rows):
    """「放肚里」（架上有件套着东西）和「留空格」（开打前架子没摆满）在赢下第八晚的局里出现过没有。"""
    won = [r for r in rows if len(r["nights"]) >= 8 and r["nights"][7] == 0]
    out = {"赢下第八晚的局": len(won)}
    for name, key in (("放肚里", "nested"), ("留空格", "gaps")):
        any_night = sum(1 for r in won if any(sh.get(key, 0) > 0 for sh in r.get("shelves", [])))
        last = sum(1 for r in won if r.get("shelves") and r["shelves"][-1].get(key, 0) > 0)
        allr = sum(1 for r in rows if any(sh.get(key, 0) > 0 for sh in r.get("shelves", [])))
        out[name] = {"赢的局里哪晚用过": any_night, "赢的局第八晚用着": last, "全部局里用过": allr}
    return out


# ---------- eval ----------

def eval_day(day, foes_path, max_n=24, procs=PROCS, tag=None, casual=False, wild=False):
    """把 foes_path 里的每一套拆给几个进程量。返回 {id: {n, res}}。"""
    rows = json.loads(foes_path.read_text(encoding="utf-8"))
    parts = [rows[k::procs] for k in range(procs) if rows[k::procs]]
    ins, outs = [], []
    for k, part in enumerate(parts):
        p = OUT / f"eval_in_d{day}_{tag or 'x'}_{k}.json"
        p.write_text(json.dumps(part, ensure_ascii=False), encoding="utf-8")
        ins.append(p)
        outs.append(OUT / f"eval_out_d{day}_{tag or 'x'}_{k}.jsonl")
    with ThreadPoolExecutor(len(parts)) as ex:
        extra = (["--habit-only"] if casual else []) + (["--wild"] if wild else [])
        futs = [ex.submit(godot, ["--mode", "eval", "--day", str(day), "--foes", str(i),
                                  "--snaps", str(CASUAL if casual else SNAPS),
                                  "--out", str(o), "--max", str(max_n)] + extra) for i, o in zip(ins, outs)]
        errs = [e for f in futs for e in f.result()[1]]
    got = {}
    for o in outs:
        for line in o.read_text(encoding="utf-8").splitlines():
            r = json.loads(line)
            got[r["id"]] = r
    return got, errs


def foe_rates(r):
    """[(住户赢的比例（重摆后）, 照原样时住户赢的比例)]，每个变体一组。"""
    n = max(1, r["n"])
    return [(1 - x["adapt2"] / (2 * n), 1 - x["habit2"] / (2 * n)) for x in r["res"]]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("cmd", choices=("run", "eval"))
    parser.add_argument("--runs", type=int, default=64)
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--rank", type=int, default=0)
    parser.add_argument("--days", default="3,4,5,6")
    parser.add_argument("--max", type=int, default=24)
    parser.add_argument("--trial", default="", help="试改法：head=5,call=40（只算不落库）")
    parser.add_argument("--foe-rank", default="", help="对手用 by_rank 的这一档")
    parser.add_argument("--fast", action="store_true", help="BotGood 快档（少试摆法、不试两件一起）")
    parser.add_argument("--game-foes", action="store_true", help="对手照游戏自己挑，不轮换预制住户")
    parser.add_argument("--detail", action="store_true", help="每晚带日志重打，记每件触发和每桶时刻")
    parser.add_argument("--tag", default="", help="结果文件名后缀，默认 runs_<bot>")
    parser.add_argument("--bot", default="smart", help="smart 会摆的；story 见事就去少逛摊；random 随手玩家")
    args = parser.parse_args()
    t = time.time()
    if args.cmd == "run":
        extra = (["--trial", args.trial] if args.trial else []) + (["--detail"] if args.detail else []) + (["--game-foes"] if args.game_foes else []) + (["--fast"] if args.fast else []) + (["--foe-rank", args.foe_rank] if args.foe_rank else [])
        rows, errs = run_runs(args.runs, args.seed, args.rank, bot=args.bot, tag=args.tag or f"runs_{args.bot}",
                              extra=extra, snaps=OUT / "snaps_x" if args.tag else None)
        stats = run_stats(rows)
        (OUT / "smart_run.json").write_text(json.dumps(stats, ensure_ascii=False, indent=1), encoding="utf-8")
        print(json.dumps(stats, ensure_ascii=False, indent=1))
        print("Godot 报错：", errs[:10])
    else:
        from foes import FOES_DIR
        for day in [int(x) for x in args.days.split(",")]:
            got, errs = eval_day(day, FOES_DIR / f"d{day}.json", args.max)
            for fid, r in sorted(got.items()):
                (win, habit), = foe_rates(r)[:1]
                print(f"{fid} n={r['n']} 住户赢 重摆后 {100 * win:.0f}% 照原样 {100 * habit:.0f}% 收益 {100 * (habit - win):+.0f}")
            print("Godot 报错：", errs[:10])
    print(f"用了 {time.time() - t:.0f} 秒")
    return 0


if __name__ == "__main__":
    sys.exit(main())
