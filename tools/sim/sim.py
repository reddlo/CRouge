"""模拟台入口。用法见 tools/sim/README.md。

  py -3 -X utf8 tools/sim/sim.py check                 入库检查，不打仗，出报告
  py -3 -X utf8 tools/sim/sim.py run <步> [--days 3,5,8] [--changed] [--items a,b]
  py -3 -X utf8 tools/sim/sim.py report [--days ...]    把存下的结果写成报告（缺的步不补）
  py -3 -X utf8 tools/sim/sim.py all [--days ...]       一步步全跑，再写报告

步：greedy marginal position evolve strong synergy days carry
"""
import argparse
import datetime
import sys
import time

import boot
from boot import REPORTS

STEPS = ("greedy", "marginal", "position", "evolve", "strong", "synergy", "days", "carry")


def day_list(text):
    return tuple(int(x) for x in text.split(","))


def say(text):
    print(text, flush=True)


def gate_now():
    from gate import run_gate
    from heavy.lab import ctx
    return run_gate(ctx()[1])


def pick_ids(args, catalog):
    import pool
    from heavy import lineups as L
    ids = L.pool_ids(catalog)
    if args.items:
        want = set(args.items.split(","))
        return [i for i in ids if i in want]
    if args.changed:
        changed = pool.changed_since_git(args.since) if args.since else pool.changed_since_snapshot()
        return [i for i in ids if i in changed]
    return ids


def run_step(step, lab, args, ids):
    import bench as B
    days = args.days
    if step == "greedy":
        for d in days:
            B.greedy(lab, d, 24, seed=d * 100, fresh=args.fresh)
            B.greedy(lab, d, 12, seed=d * 100 + 5000, fresh=args.fresh)
            say(f"  第{d}天 贪心阵容好了")
    elif step == "marginal":
        B.marginals(lab, days, ids, log=say)
        import pool
        pool.save_snapshot(set(ids))
    elif step == "position":
        B.positions(lab, [d for d in days if d >= 4], ids, log=say)
    elif step == "evolve":
        for d in days:
            B.evolve_day(lab, d, runs=args.evolve_runs, log=say)
    elif step == "strong":
        got = B.load("strong_scores") or {}
        for d in days:
            got[str(d)] = B.score_strong(lab, d)
            B.save("strong_scores", got)
            say(f"  第{d}天 强阵容逐件拆完")
    elif step == "synergy":
        got = B.load("synergy") or {}
        for d in days:
            got[str(d)] = B.synergy(lab, d)
            B.save("synergy", got)
            say(f"  第{d}天 联动量完")
    elif step == "days":
        got = B.load("days") or {}
        got.update(B.days_table(lab, days, log=say))
        B.save("days", got)
    elif step == "carry":
        got = B.load("carry") or {}
        for d in days:
            got[str(d)] = B.carry(lab, d)
            B.save("carry", got)


def write_report(args, name):
    import report
    from heavy import lineups as L
    from heavy.lab import ctx
    catalog = ctx()[1]
    ids = L.pool_ids(catalog)
    notes = [f"命令：`py -3 -X utf8 tools/sim/sim.py {' '.join(sys.argv[1:])}`。",
             f"池子：能上场的 {len(ids)} 件。跳过：带 needs 的 {len(boot.NEEDS)} 件（零件在收编），"
             f"id 跨文件重复的 {len(boot.DUPLICATED)} 个（{'、'.join(sorted(boot.DUPLICATED)) or '无'}）。"]
    if boot.SKIPPED:
        notes.append("原型 ext 里已被 heavy 收编的同名零件，以 heavy 为准：" +
                     "、".join(f"{s}:{k}" for s, _, k in boot.SKIPPED) + "。")
    notes.append(f"量的天：{','.join(map(str, args.days))}。数字都是自动对局量出来的，托付、凹痕、换件、板材、提法还没进对局。")
    path = REPORTS / f"{datetime.date.today().isoformat()}-{name}.md"
    return report.write(path, catalog, ids, gate_now(), notes, args.days)


def main():
    parser = argparse.ArgumentParser(description="《沉的那头》模拟台")
    parser.add_argument("cmd", choices=("check", "run", "report", "all"))
    parser.add_argument("step", nargs="?", choices=STEPS)
    parser.add_argument("--days", type=day_list, default=(3, 5, 8))
    parser.add_argument("--changed", action="store_true", help="只量上次量过以后改过的物品")
    parser.add_argument("--since", default=None, help="和这个 git 提交比，找改过的物品")
    parser.add_argument("--items", default=None, help="只量这几件，逗号隔开的 id")
    parser.add_argument("--procs", type=int, default=5)
    parser.add_argument("--evolve-runs", type=int, default=6, help="每天独立演化几轮，族占比要稳就加到 10")
    parser.add_argument("--fresh", action="store_true", help="贪心阵容重算，不用存盘的")
    parser.add_argument("--name", default="全池", help="报告文件名后半")
    args = parser.parse_args()
    start = time.time()
    if args.cmd == "check":
        findings, _ = gate_now()
        path = write_report(args, args.name if args.name != "全池" else "入库检查")
        say(f"错 {findings.count('错')} 条，提醒 {findings.count('提醒')} 条 → {path}")
        return 1 if findings.count("错") else 0
    if args.cmd in ("run", "all"):
        import bench as B
        steps = [args.step] if args.cmd == "run" else list(STEPS)
        if args.cmd == "run" and not args.step:
            parser.error("run 要写哪一步")
        with B.open_lab(args.procs) as lab:
            ids = pick_ids(args, lab.catalog)
            for step in steps:
                t = time.time()
                say(f"[{step}] 开始")
                run_step(step, lab, args, ids)
                say(f"[{step}] 用了 {time.time() - t:.0f} 秒")
    if args.cmd in ("report", "all"):
        say(f"报告 → {write_report(args, args.name)}")
    say(f"共 {time.time() - start:.0f} 秒")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
