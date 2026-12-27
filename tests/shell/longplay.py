"""长跑验收：新档连打多局、每种页面退出重进、三种坏档。真外壳、真界面（按钮走进程内入口），独立桌面、低优先级。

    py -3 -X utf8 tests/shell/longplay.py                 # 全部：两条长跑（会摆的、随手的各 4 局）+ 坏档
    py -3 -X utf8 tests/shell/longplay.py --only smart    # 只跑一条：smart / greedy / bad
    py -3 -X utf8 tests/shell/longplay.py --runs 2        # 每条少打几局（调试用）

一律 --data 临时目录（默认 F:/Git/LiWork/tmp-review/longplay/…，可用 --out 换），不碰主人的真存档。
每条长跑是一串进程：自动玩每走到一种没试过的页面就记下局面、走外壳的「保存并退出」；下一个进程点「继续」，
进来后跟记下的逐项对（exit_plan.gd）。最多 3 个进程同时跑（两条长跑 + 坏档）。
结果写 <out>/longplay.json 和一张表 <out>/longplay.md；任何一项不过，退出码非零。
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/capture"))
from isolated_desktop import run_isolated, sandbox_env  # noqa: E402

ENGINE = Path(os.getenv("CROUGE_GODOT") or Path(ROOT.anchor) / "Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe")
KINDS = ["开场", "地图", "商店", "木板店", "配件店", "改装台", "事件", "托付", "睡前", "战斗中", "战斗结算", "过夜", "结局", "图鉴"]
OLD = {"day2": "a5983180", "day4": "02723660"}   # 发出去过的两个包（play/HeavyEnd-dayN/build.json）
REAL_SAVE = Path(os.environ.get("APPDATA", "")) / "HeavyEnd" / "heavyend"


def game_args(log: Path, data: Path, extra: list) -> list:
    return [ENGINE, "--path", ROOT, "--fixed-fps", "60", "--disable-vsync", "--audio-driver", "Dummy",
            "--resolution", "1280x720", "--log-file", log, "--", "--autoplay", "--windowed", "--data", data.as_posix(),
            "--watch", "0", *extra]


def launch(folder: Path, data: Path, extra: list, timeout: float, name: str) -> dict:
    """跑一个进程；超时算被杀（坏档那条故意用）。回 {info, log, report, checks, says}。"""
    assert REAL_SAVE.resolve() != data.resolve(), "不许碰主人的真存档"
    log = folder / f"{name}.log"
    env, holder = sandbox_env(folder)
    started = time.monotonic()
    info: dict = {}
    try:
        info = run_isolated(ROOT, game_args(log, data, extra), env=env, timeout=timeout)
    except TimeoutError as e:
        info = {"killed": True, "why": str(e)}
    except RuntimeError as e:
        info = {"failed": True, "why": str(e)[:600]}
    except Exception as e:   # 超时硬杀以后 run_isolated 收尾再杀一次会报「拒绝访问」：进程已经没了，照被杀算
        info = {"killed": True, "why": repr(e)[:300]}
    finally:
        if holder:
            holder.cleanup()
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    reports = [json.loads(line.split(" ", 1)[1]) for line in text.splitlines() if line.startswith("AUTOPLAY_REPORT ")]
    return {"info": info, "seconds": round(time.monotonic() - started, 1), "log": str(log),
            "report": reports[-1] if reports else {}, "done": "AUTOPLAY_DONE" in text,
            "leave": re.findall(r"EXIT_LEAVE (\S+)", text),
            "checks": [json.loads(m) for m in re.findall(r"EXIT_CHECK \S+ (\{.*\})", text)],
            "says": re.findall(r"SHELL_(?:SAY|ASK) (.+)", text),
            "hitches": re.findall(r"PROBE_HITCH (.+)", text),
            "script_errors": text.count("SCRIPT ERROR"), "crash": "出错面板弹出" in text}


def chain(out: Path, bot: str, seed: int, runs: int, name: str = "", leave: bool = True) -> dict:
    """一条长跑：同一个 --data 一串进程，直到打满 runs 局。leave=False 时一个进程一口气打完（量内存涨不涨）。"""
    folder = out / (name or bot)
    shutil.rmtree(folder, ignore_errors=True)
    data = folder / "data"
    data.mkdir(parents=True)
    exits = folder / "exits.json"
    if not leave:
        exits.write_text(json.dumps({"todo": [], "done": {}}), encoding="utf-8")
    extra = ["--runs", str(runs), "--seed", str(seed), "--exits", exits.as_posix()]
    if bot == "smart":
        extra += ["--bot", "smart"]
    procs = []
    for n in range(len(KINDS) + runs * 2 + 6):
        r = launch(folder, data, extra, 900, f"p{n:02d}")
        procs.append(r)
        print(f"[{bot}] 进程 {n}：{r['seconds']}s 退出在 {r['leave'] or '打完'} 对上 {[c.get('ok') for c in r['checks']]}", flush=True)
        if r["done"] or r["info"].get("failed") or r["info"].get("killed") or not r["leave"]:
            break
    plan = json.loads(exits.read_text(encoding="utf-8")) if exits.exists() else {}
    result = {"bot": name or bot, "procs": procs, "plan": plan, "leave": leave}
    (folder / "chain.json").write_text(json.dumps(result, ensure_ascii=False), encoding="utf-8")
    return result


def old_saves(out: Path) -> dict[str, Path]:
    """用那两个包当时的骨架打一局，存下第 2、3 天清早的真存档（gen_old_saves.gd），放进 tests/shell/old_saves。"""
    keep = HERE / "old_saves_kept"   # day2、day4 跟现在的内容版本一样，局照接（day1、day1b 那批在 old_saves，按规定不接）
    keep.mkdir(exist_ok=True)
    found = {}
    for tag, commit in OLD.items():
        have = sorted(keep.glob(f"{tag}-d*-map.json"))
        if not have:
            tree = Path(tempfile.mkdtemp(prefix=f"old-{tag}-", dir=out))
            subprocess.run(["git", "-C", ROOT, "worktree", "add", "--detach", tree, commit], check=True, capture_output=True)
            try:
                shutil.copy2(HERE / "gen_old_saves.gd", tree / "gen_old_saves.gd")
                subprocess.run([ENGINE, "--headless", "--path", tree, "--import"], capture_output=True, timeout=600)
                subprocess.run([ENGINE, "--headless", "--path", tree, "-s", "res://gen_old_saves.gd", "--", keep.as_posix(), tag],
                               capture_output=True, timeout=600)
            finally:
                subprocess.run(["git", "-C", ROOT, "worktree", "remove", "--force", tree], capture_output=True)
            have = sorted(keep.glob(f"{tag}-d*-map.json"))
        if have:
            found[tag] = have[-1]
    return found


def bad(out: Path) -> dict:
    """三种坏情况：写到一半被杀、存档截断、旧包的存档。都要能进游戏、给一句人话、不白屏不报错。"""
    folder = out / "bad"
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    cases = {}

    def run_case(name: str, prepare, screens: int = 10) -> None:
        data = folder / name / "data"
        data.mkdir(parents=True)
        prepare(data)
        shots = folder / name / "shots"
        plan = folder / name / "exits.json"
        plan.write_text(json.dumps({"todo": [], "done": {}}), encoding="utf-8")
        # 进来以后再往下走十张画面就收（只看接不接得上，不用打完一局）
        args = ["--runs", str(meta_runs(data) + 1), "--resume", "--exits", plan.as_posix(), "--shots", shots.as_posix(), "--seed", "5",
                "--max-screens", str(screens)]
        r = launch(folder / name, data, args, 600, "resume")
        rep = r["report"]
        cases[name] = {"ok": r["done"] and r["script_errors"] == 0 and not r["crash"] and rep.get("screens", 0) > 3,
                       "says": r["says"][:4], "screens": rep.get("screens", 0), "first": first_shot(shots),
                       "errors": rep.get("errors"), "script_errors": r["script_errors"], "seconds": r["seconds"], "log": r["log"]}
        print(f"[bad] {name}: {'过' if cases[name]['ok'] else '不过'} {r['says'][:2]}", flush=True)

    # 1. 真杀进程：打着打着在第 25、40 秒硬杀两回，再起来接着打
    live = folder / "killed" / "data"
    live.mkdir(parents=True)
    (folder / "killed" / "k.json").write_text(json.dumps({"todo": [], "done": {}}), encoding="utf-8")
    kills = []
    for n, secs in enumerate([15, 22]):   # 一局一分钟上下，赶在打完以前杀
        r = launch(folder / "killed", live, ["--runs", "1", "--seed", "3", "--exits", (folder / "killed" / "k.json").as_posix(), "--resume"],
                   secs, f"kill{n}")
        kills.append(r["info"].get("killed", False))
    run_case("after-kill", lambda d: shutil.copytree(live, d, dirs_exist_ok=True))
    cases["after-kill"]["kills"] = kills
    good = live / "run.json"

    # 2. 写到一半：.tmp 只写了一半，正式档还在
    def half_tmp(d: Path) -> None:
        shutil.copytree(live, d, dirs_exist_ok=True)
        text = good.read_text(encoding="utf-8")
        (d / "run.json.tmp").write_text(text[: len(text) // 2], encoding="utf-8")
    run_case("half-tmp", half_tmp)

    # 3. 改名改到一半：旧档已挪成 .bak，新档还在 .tmp，正式档没有
    def mid_rename(d: Path) -> None:
        shutil.copytree(live, d, dirs_exist_ok=True)
        (d / "run.json").replace(d / "run.json.tmp")
    run_case("mid-rename", mid_rename)

    # 4. 存档截断（有上一版）、存档截断（没有上一版）
    def cut(d: Path, keep_bak: bool) -> None:
        shutil.copytree(live, d, dirs_exist_ok=True)
        text = (d / "run.json").read_text(encoding="utf-8")
        (d / "run.json").write_text(text[: len(text) // 3], encoding="utf-8")
        if not keep_bak:
            for f in ("run.json.bak", "run.json.tmp"):
                (d / f).unlink(missing_ok=True)
    run_case("cut-with-bak", lambda d: cut(d, True))
    run_case("cut-no-bak", lambda d: cut(d, False))

    # 5. 旧包的存档
    for tag, file in old_saves(out).items():
        run_case(f"old-{tag}", lambda d, f=file: shutil.copy2(f, d / "run.json"), 40)   # 旧档接上以后多走一段
    return cases


def meta_runs(data: Path) -> int:
    f = data / "meta.json"
    try:
        return int(json.loads(f.read_text(encoding="utf-8")).get("runs", 0))
    except Exception:
        return 0


def first_shot(shots: Path) -> str:
    pngs = sorted(shots.glob("*.png")) if shots.exists() else []
    return str(pngs[0]) if pngs else ""


def summarize(out: Path, chains: list, bad_cases: dict) -> bool:
    rows, ok_all = [], True
    for c in chains:
        done = c["plan"].get("done", {})
        # 每局用时：从上一局收场到这一局收场之间所有进程的墙钟（含退出重进时每次开机那几秒）
        runs, acc, relaunch = [], 0.0, 0
        for p in c["procs"]:
            acc += p["seconds"]
            relaunch += 1
            ended = p["report"].get("runs", [])
            for i, r in enumerate(ended):
                # 同一个进程里打完好几局：后面几局用进程里量的那一局用时，头一局拿剩下的墙钟
                later = sum(float(x.get("secs", 0)) for x in ended[i + 1:])
                runs.append(dict(r, wall=round(acc - later, 1) if i == 0 else float(r.get("secs", 0)), launches=relaunch if i == 0 else 0))
                if i == 0:
                    acc, relaunch = later, 0
            acc = 0.0 if ended else acc
        perf: dict = {}
        for p in c["procs"]:
            for g, st in p["report"].get("perf", {}).get("groups", {}).items():
                ph = g.split("/")[0]
                fm = st.get("frame_ms", {})
                if fm.get("n", 0) >= 3:
                    a = perf.setdefault(ph, {"n": 0, "sum": 0.0, "max": 0.0})
                    a["n"] += fm["n"]
                    a["sum"] += fm["avg"] * fm["n"]
                    a["max"] = max(a["max"], fm["max"])
        errs = sum(p["script_errors"] for p in c["procs"])
        crashes = sum(1 for p in c["procs"] if p["crash"] or p["info"].get("failed") or p["info"].get("killed"))
        finished = any(p["done"] for p in c["procs"])
        missing = [k for k in KINDS if k not in done] if c.get("leave", True) else []
        bad_exits = {k: v for k, v in done.items() if not v.get("ok")}
        ok = finished and errs == 0 and crashes == 0 and not bad_exits
        ok_all &= ok
        hitches = [h for p in c["procs"] for h in p.get("hitches", [])]
        rows.append({"hitches": hitches, "bot": c["bot"], "ok": ok, "finished": finished, "runs": runs, "script_errors": errs, "crashes": crashes,
                     "exits_ok": [k for k, v in done.items() if v.get("ok")], "exits_bad": bad_exits, "exits_missing": missing,
                     "perf": {k: {"avg": round(v["sum"] / v["n"], 2), "max": round(v["max"], 1)} for k, v in perf.items()},
                     "procs": len(c["procs"])})
    for name, case in bad_cases.items():
        ok_all &= bool(case["ok"])
    result = {"chains": rows, "bad": bad_cases, "ok": ok_all}
    (out / "longplay.json").write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")
    lines = ["# 长跑验收", "", "| 项 | 结果 | 说明 |", "|---|---|---|"]
    for r in rows:
        lines.append(f"| {r['bot']} 打满 {len(r['runs'])} 局 | {'过' if r['finished'] else '不过'} | 进程 {r['procs']} 个，脚本报错 {r['script_errors']}，崩 {r['crashes']} |")
        for run in r["runs"]:
            lines.append(f"| {r['bot']} 第 {run['run']} 局 | 第 {run['day']} 天 · {run['ending'] or '—'} | {run['wall']} 秒（{run['launches']} 次启动），报错累计 {run['errors']}，收场时内存 {run['static_mib']} MiB / 显存 {run['video_mib']} MiB |")
        lines.append(f"| {r['bot']} 退出重进 | {'过' if not r['exits_bad'] else '不过'} | 对上 {len(r['exits_ok'])} 种：{'、'.join(r['exits_ok'])}；不对 {list(r['exits_bad'])}；没走到 {r['exits_missing']} |")
        for h in r["hitches"][:8]:
            lines.append(f"| {r['bot']} 卡顿 | {h.split(' ')[0]} ms | {h[:160]} |")
        for ph, st in sorted(r["perf"].items()):
            lines.append(f"| {r['bot']} 帧 {ph} | 平均 {st['avg']} ms | 最慢 {st['max']} ms |")
    for name, case in bad_cases.items():
        lines.append(f"| 坏档 {name} | {'过' if case['ok'] else '不过'} | {'；'.join(case['says'][:2]) or '（没出话）'}，进了 {case['screens']} 张画面 |")
    (out / "longplay.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return ok_all


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="F:/Git/LiWork/tmp-review/longplay")
    p.add_argument("--runs", type=int, default=4, help="每条长跑打几局（两条加起来就是总局数）")
    p.add_argument("--only", choices=["smart", "greedy", "bad", "endurance"])
    a = p.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    jobs = {"smart": lambda: chain(out, "smart", 11, a.runs), "greedy": lambda: chain(out, "greedy", 23, a.runs), "bad": lambda: bad(out),
            "endurance": lambda: chain(out, "greedy", 31, a.runs * 2, "endurance", leave=False)}   # 一个进程连打 8 局：第 1 局和第 8 局收场的内存
    if a.only:
        jobs = {a.only: jobs[a.only]}
    results: dict = {}
    with ThreadPoolExecutor(max_workers=3) as pool:   # 最多 3 个游戏进程
        futures = {k: pool.submit(f) for k, f in jobs.items()}
        for k, f in futures.items():
            try:
                results[k] = f.result()
            except Exception as e:   # 一条挂了不拖累别的，表里照写
                print(f"[{k}] 脚本出错：{e!r}", flush=True)
                results[k] = {"bot": k, "procs": [], "plan": {}, "error": repr(e)} if k != "bad" else {"脚本出错": {"ok": False, "says": [repr(e)], "screens": 0}}
    # 只重跑一条时，另一条用上次留下的结果（各自目录下的 chain.json）
    for k in ("smart", "greedy", "endurance"):
        f = out / k / "chain.json"
        if k not in results and f.exists():
            results[k] = json.loads(f.read_text(encoding="utf-8"))
    chains = [results[k] for k in ("smart", "greedy", "endurance") if k in results]
    return 0 if summarize(out, chains, results.get("bad", {})) else 1


if __name__ == "__main__":
    sys.exit(main())
