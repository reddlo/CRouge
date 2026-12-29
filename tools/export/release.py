"""一条命令出包：从干净的提交导出 Windows 64 位独立版，过一道道硬关卡，全过才放进 play/ 下一个新文件夹。

    py -3 tools/export/release.py                         # 从 origin/feat/v2 出包，文件夹名按日期
    py -3 tools/export/release.py --name HeavyEnd-day2    # 指定文件夹名（已存在就停，不覆盖）
    py -3 tools/export/release.py --ref origin/reddlo/v2-shell --skip-play

关卡（任何一关没过：退出码 1，play/ 里什么都不放；最后总打印一张关卡表，同时写进 gates.json）：
  签出      git fetch，在 build/ 下开临时 worktree 签出 --ref（干净，不带本地改动）
  导入      导入资源，输出里不许有 ERROR
  编译      tests/compile_all.gd 全部脚本编译通过；旧编号对照表和 git 历史一致（renamed.py --check）
  内容      tools/export/content_check.py：编号和名字不重复、缺图、各处引用找得到、旧编号对照表
  外壳测试  tests/shell/run.gd（含两个发出去的包的真存档样例）
  整局（编辑器引擎，多种子） 编辑器引擎 headless、会摆的玩家打至少三颗种子，要凑齐「打到第八晚结局」和
            「输满三晚」两种收场，每颗再开第二局走到第二天确认跨局记录接得上；二十颗凑不齐算没过。
            脚本错误和报错以这几遍为准；打到第八晚的那颗种子再交给发行 exe 那遍
  导出      按 export_presets.cfg 用自定义模板导出，版本号 = project.godot 的版本 + 提交数
  焦点前提  独立桌面之外要有一个前台窗口（最多等两分钟，不动主人的窗口）；等不到记「没验」，不拦
  整局      把待发目录拷到新的空目录、换掉用户目录、不带引擎，在独立桌面里从标题用真按钮打一整局：
            报错、脚本错误、卡死、文字溢出全为零，最后回到标题
  声画      连续四十帧的落块，送声音的时刻和画面碰板对得上
  焦点      全程没有窗口被我们抢到前台；前台换了几次、什么时候换的都记下
  内存和帧时间（只报数，不拦） 同一个用户目录再开一次（着色器缓存热了），冷开机、第二次开机的工作集峰值和后半段各报一组，
            再报帧时间；上线标准是「中配流畅，报实测」，不设内存门槛
  放包      play/<名字>/ 必须是新文件夹；play/ 里已有的一律不动
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

os.environ.setdefault("PYTHONIOENCODING", "utf-8")  # 子进程（renamed.py 等）的输出按 utf-8 读
for _s in (sys.stdout, sys.stderr):
    if hasattr(_s, "reconfigure"):
        _s.reconfigure(encoding="utf-8", errors="replace")  # 输出被重定向到文件时不按 GBK 炸

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/capture"))
sys.path.insert(0, str(HERE))

from isolated_desktop import overview, run_isolated, sandbox_env, wait_for_foreground  # noqa: E402

GODOT = Path(os.getenv("CROUGE_GODOT_CONSOLE") or "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe")
TEMPLATES = Path("F:/Tools/Godot/export_templates_4.8/x")
BUILD = Path(os.getenv("CROUGE_BUILD") or "F:/Git/LiWork/build")
PLAY = Path(os.getenv("CROUGE_PLAY") or "F:/Git/LiWork/play")
EXE = "HeavyEnd.exe"


class Gates:
    """关卡表：每关 名字、结果（过／没过／没验）、数字、说明、前 20 条原文。"""

    def __init__(self) -> None:
        self.rows: list[dict] = []

    def add(self, name: str, ok: bool | None, number: str = "", note: str = "", lines: list | None = None) -> bool:
        lines = [str(x) for x in (lines or [])]
        self.rows.append({"关卡": name, "结果": "过" if ok else ("没验" if ok is None else "没过"),
                          "数字": number, "说明": note, "原文": lines[:20], "原文总数": len(lines)})
        mark = {True: "过  ", False: "没过", None: "没验"}[ok]
        print(f"  [{mark}] {name}  {number}  {note}", flush=True)
        for x in lines[:20]:
            print("         ", x)
        return ok is not False

    def failed(self) -> bool:
        return any(r["结果"] == "没过" for r in self.rows)

    def table(self) -> str:
        out = ["", "关卡表", "-" * 72]
        for r in self.rows:
            out.append(f"{r['关卡']}｜{r['结果']}｜{r['数字']}｜{r['说明']}")
        out.append("-" * 72)
        out.append("结论：" + ("没过，不放包" if self.failed() else "全过"))
        return "\n".join(out)


def sh(args: list, cwd: Path, timeout: int = 600, check: bool = True) -> subprocess.CompletedProcess:
    r = subprocess.run([str(a) for a in args], cwd=cwd, capture_output=True, text=True, creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS,
                       encoding="utf-8", errors="replace", timeout=timeout)
    if check and r.returncode != 0:
        raise RuntimeError(f"命令失败（{r.returncode}）：{' '.join(str(a) for a in args)}\n{(r.stdout + r.stderr)[-3000:]}")
    return r


def clean_tree(ref: str, stamp: str) -> Path:
    sh(["git", "fetch", "-q", "origin"], ROOT)
    tree = BUILD / f"src-{stamp}"
    sh(["git", "worktree", "add", "--detach", "-f", tree, ref], ROOT)
    return tree


def drop_tree(tree: Path) -> None:
    sh(["git", "worktree", "remove", "--force", tree], ROOT, check=False)
    shutil.rmtree(tree, ignore_errors=True)


def version_of(tree: Path) -> str:
    text = (tree / "project.godot").read_text(encoding="utf-8")
    m = re.search(r'config/version="([0-9.]+)"', text)
    base = (m.group(1) if m else "0.0.0").split(".")
    count = sh(["git", "rev-list", "--count", "HEAD"], tree).stdout.strip()
    return ".".join((base + ["0", "0", "0"])[:3] + [count])


def gate_compile(g: Gates, tree: Path) -> bool:
    imp = sh([GODOT, "--headless", "--path", tree, "--import"], tree, timeout=900, check=False)
    bad_imp = [ln for ln in (imp.stdout + imp.stderr).splitlines() if "ERROR" in ln]
    g.add("导入", imp.returncode == 0 and not bad_imp, f"{len(bad_imp)} 条错", "资源导入", bad_imp)
    if not (tree / "tests/compile_all.gd").exists():
        return g.add("编译", False, "", "tests/compile_all.gd 不存在")
    r = sh([GODOT, "--headless", "--path", tree, "-s", "res://tests/compile_all.gd"], tree, check=False)
    bad = [ln for ln in (r.stdout + r.stderr).splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    ok = g.add("编译", r.returncode == 0 and not bad, f"{len(bad)} 条错", "全部脚本编译检查", bad)
    rn = sh([sys.executable, tree / "tools/export/renamed.py", "--check"], tree, check=False)
    return g.add("旧编号对照表和历史一致", rn.returncode == 0, "", rn.stdout.strip()[-200:]) and ok and not bad_imp


def gate_content(g: Gates, tree: Path) -> bool:
    from content_check import run as content_run
    ok = True
    for c in content_run(tree):
        note = f"提醒 {len(c['warnings'])} 条" if c["warnings"] else ""
        lines = c["errors"] + [f"（提醒）{w}" for w in c["warnings"]]
        ok = g.add("内容：" + c["name"], c["ok"], f"查了 {c['n']}", note, lines) and ok
    return ok


def gate_shell_tests(g: Gates, tree: Path) -> bool:
    r = sh([GODOT, "--headless", "--path", tree, "-s", "res://tests/shell/run.gd"], tree, check=False)
    text = r.stdout + r.stderr
    m = re.search(r"外壳测试 (\d+) 条，失败 (\d+) 条", text)
    bad = [ln for ln in text.splitlines() if ln.startswith("失败：") or "SCRIPT ERROR" in ln]
    return g.add("外壳测试", r.returncode == 0 and bool(m) and not bad, m.group(0) if m else "没跑完", "", bad)


def _editor_run(tree: Path, seed: int) -> dict:
    """编辑器引擎 headless 打一颗种子：会摆的玩家打完一局，再开第二局走到第二天。回报告（打不完回空）。"""
    data = Path(tempfile.mkdtemp(prefix="editor-play-", dir=BUILD))
    log = data / "editor.log"
    r = sh([GODOT, "--headless", "--path", tree, "--log-file", log, "--", "--autoplay", "--windowed", "--bot", "smart",
            "--watch", "none", "--runs", "2", "--stop-day", "2", "--seed", str(seed), "--data", data.as_posix(), "--fresh"],
           tree, timeout=900, check=False)
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else r.stdout + r.stderr
    m = re.search(r"AUTOPLAY_REPORT (.*)", text)
    rep = json.loads(m.group(1)) if m else {}
    rep["_bad_lines"] = [ln for ln in text.splitlines() if "SCRIPT ERROR" in ln or ln.startswith("ERROR")][:20]
    rep["_seed"] = seed
    shutil.rmtree(data, ignore_errors=True)
    return rep


def _judge(s: int, rep: dict, seen: dict, bad: list) -> None:
    out = rep.get("outcomes", [])
    if not out:
        bad.append(f"种子 {s}：没打完一局（{rep.get('problems', [])[:2]}）")
    else:
        kind = "输满三晚" if out[0]["high"] >= 3 else ("第八晚" if out[0]["day"] >= 8 else "")
        if kind and seen[kind] is None:
            seen[kind] = s
    if rep.get("script_errors") or rep.get("errors") or rep.get("problems"):
        bad.append(f"种子 {s}：脚本错误 {rep.get('script_errors')}、报错 {rep.get('errors')}、{rep.get('problems', [])[:2]}")
        bad += rep.get("_bad_lines", [])[:5]
    ma = rep.get("meta_after", {})
    if out and (ma.get("runs") != 1 or rep.get("ended_at") != "map"):
        bad.append(f"种子 {s}：第二局没接上（跨局记录 {ma}，停在 {rep.get('ended_at')}）")


def gate_editor_play(g: Gates, tree: Path, seed: int) -> int:
    """编辑器引擎（调试版）打整局（审查外壳 0；统筹定）：发行模板遇到取缺失键、对空值调方法不报脚本错误，
    所以脚本错误和报错以这几遍为准。至少三颗种子，要凑齐两种收场：打到第八晚结局的、输满三晚的；
    每颗都要接着开第二局走到第二天、跨局记录记上一局。凑不齐就换种子，换到二十颗还不齐算没过。
    回打到第八晚的那颗种子（给发行 exe 那遍用），没找到回原种子。"""
    seen = {"第八晚": None, "输满三晚": None}
    bad: list = []
    tried = []
    from concurrent.futures import ThreadPoolExecutor
    batch = 4  # 一次并排开四颗（这条线同时不超过 5 个进程，低优先级）
    for start in range(seed, seed + 20, batch):
        seeds = list(range(start, min(start + batch, seed + 20)))
        with ThreadPoolExecutor(len(seeds)) as pool:
            reports = list(pool.map(lambda x: _editor_run(tree, x), seeds))
        for s, rep in zip(seeds, reports):
            tried.append(s)
            _judge(s, rep, seen, bad)
        if len(tried) >= 3 and all(seen.values()):
            break
    ok = all(seen.values()) and not bad
    note = f"试了 {len(tried)} 颗种子；第八晚收场：{seen['第八晚']}，输满三晚：{seen['输满三晚']}；第二局都接上第二天"
    g.add("整局（编辑器引擎，多种子）", ok, f"坏 {len(bad)} 条", note, bad)
    return seen["第八晚"] or seed


def gate_export(g: Gates, tree: Path, stage: Path, version: str) -> bool:
    path = tree / "export_presets.cfg"
    if not path.exists():
        return g.add("导出", False, "", "export_presets.cfg 不存在")
    text = path.read_text(encoding="utf-8")
    text = re.sub(r'application/(file|product)_version="[^"]*"', lambda m: f'application/{m.group(1)}_version="{version}"', text)
    path.write_text(text.replace("F:/Tools/Godot/export_templates_4.8/x", TEMPLATES.as_posix()), encoding="utf-8")
    stage.mkdir(parents=True)
    # 场景大图打成 .bc7z（导入的 BC7 数据原样 + zstd），包里不带场景 PNG 的导入结果（见 tools/art/pack_art.gd）
    pack = sh([GODOT, "--headless", "--path", tree, "-s", "res://tools/art/pack_art.gd"], tree, timeout=600, check=False)
    packed = [ln for ln in (pack.stdout + pack.stderr).splitlines() if ln.startswith("PACK_")]
    if pack.returncode != 0:
        return g.add("导出", False, "", "场景大图打包没过", packed)
    r = sh([GODOT, "--headless", "--path", tree, "--export-release", "Windows", stage / EXE], tree, timeout=900, check=False)
    exe = stage / EXE
    ok = r.returncode == 0 and exe.exists()
    size = f"{exe.stat().st_size / 1048576:.0f} MiB" if exe.exists() else ""
    errs = [ln for ln in (r.stdout + r.stderr).splitlines() if "ERROR" in ln]
    return g.add("导出", ok and not errs, size, f"版本 {version}，导出时报错 {len(errs)} 条", errs)


def add_papers(tree: Path, stage: Path, version: str, ref: str) -> None:
    if (tree / "LICENSES").exists():
        shutil.copytree(tree / "LICENSES", stage / "LICENSES")
    (stage / "LICENSES").mkdir(exist_ok=True)
    for extra in sorted((tree / "tools/audio/LICENSES").glob("*.md")):  # 声音线维护的来源表，原样带上
        shutil.copy2(extra, stage / "LICENSES" / extra.name)
    for name, target in (("CREDITS.txt", "CREDITS.txt"), ("README-player.txt", "README.txt")):
        src = tree / "tools/export" / name
        if src.exists():
            (stage / target).write_text(src.read_text(encoding="utf-8").replace("{version}", version), encoding="utf-8-sig")
    commit = sh(["git", "rev-parse", "--short", "HEAD"], tree).stdout.strip()
    (stage / "build.json").write_text(json.dumps({"version": version, "ref": ref, "commit": commit,
        "built": dt.datetime.now().isoformat(timespec="seconds")}, ensure_ascii=False, indent=1), encoding="utf-8")


def play_once(stage: Path, stamp: str, a: argparse.Namespace) -> dict:
    room = Path(tempfile.mkdtemp(prefix=f"verify-{stamp}-", dir=BUILD))
    game = room / "game"
    shutil.copytree(stage, game)
    shots = room / "shots"
    env, holder = sandbox_env(room)
    env["PATH"] = os.pathsep.join(p for p in env.get("PATH", "").split(os.pathsep) if "godot" not in p.lower())
    for k in [k for k in env if k.startswith("CROUGE")]:
        env.pop(k)
    log = room / "game.log"
    # 独立桌面不可见，开着垂直同步时每帧会卡在呈现上，所以验证时关掉；玩家那边照设置来。
    args = [game / EXE, "--resolution", a.resolution, "--disable-vsync", "--audio-driver", "Dummy", "--log-file", log,
            "--", "--autoplay", "--windowed", "--bot", "smart", "--seed", str(a.seed), "--shots", shots]
    info: dict = {"room": str(room), "log": str(log)}
    try:
        info.update(run_isolated(game, args, env=env, timeout=a.timeout))
        # 第二次开机：同一个用户目录（着色器缓存已经热了），另开一份存档再打一遍，只记内存和帧时间
        warm_args = [x if x != shots else room / "shots-warm" for x in args]
        warm_args = [x if x != log else room / "game-warm.log" for x in warm_args]
        warm = run_isolated(game, warm_args, env=env, timeout=a.timeout)
        info["warm"] = {"peak_mib": warm.get("peak_mib"), "ws_log": warm.get("ws_log", [])}
        wr = room / "shots-warm" / "report.json"
        info["warm"]["report"] = json.loads(wr.read_text(encoding="utf-8")) if wr.exists() else {}
    except Exception as e:  # 退出码非零、超时、抢焦点：照样往下收集，交给关卡判
        info["run_error"] = str(e)[:600]
    finally:
        if holder:
            holder.cleanup()
    report_path = shots / "report.json"
    info["report"] = json.loads(report_path.read_text(encoding="utf-8")) if report_path.exists() else {}
    sync = shots / "sync" / "sync.json"
    info["sync"] = json.loads(sync.read_text(encoding="utf-8")) if sync.exists() else {}
    if shots.exists():
        overview(shots)
    return info


def gate_play(g: Gates, info: dict) -> None:
    r = info.get("report", {})
    if not r:
        g.add("整局", False, "", "没有报告：" + info.get("run_error", "进程没写 report.json"), [info.get("log", "")])
        return
    texts = [f"{n} 次：{t}" for t, n in r.get("error_texts", {}).items()]
    day = max([int(k.split("/d")[1]) for k in r.get("perf", {}).get("groups", {}) if "/d" in k] or [0])
    counts = (f"报错 {r.get('errors')}、脚本错误 {r.get('script_errors')}、"
              f"卡死等 {len(r.get('problems', []))}、溢出 {len(r.get('overflow', []))}")
    ok = not any([r.get("errors"), r.get("script_errors"), r.get("problems"), r.get("overflow"), info.get("run_error")]) \
        and r.get("ended_at") == "title"
    note = (f"{r.get('screens')} 张画面，打到第 {day} 天，最后停在 {r.get('ended_at')}，"
            f"{info.get('seconds', '?')} 秒，内存峰值 {info.get('peak_mib', '?')} MiB")
    extra = [info["run_error"]] if info.get("run_error") else []
    g.add("整局", ok, counts, note, texts + r.get("problems", []) + r.get("overflow", []) + extra)


def gate_sync(g: Gates, info: dict) -> None:
    s = info.get("sync", {})
    if not s:
        g.add("声画", False, "", "没截到落块那四十帧")
        return
    g.add("声画", bool(s.get("ok")), f"落块 {s.get('falls')} 次，最大差 {s.get('worst_gap_s')} 秒",
          f"一帧时钟步长 {s.get('max_clock_step_s')} 秒")


def _plateau(ws_log: list) -> float:
    w = [x[1] for x in ws_log]
    w = w[len(w) // 4:] or w
    return round(sorted(w)[len(w) // 2], 1) if w else 0.0


def _frame(report: dict) -> str:
    g = report.get("perf", {}).get("groups", {})
    p95 = sorted(v["frame_ms"]["p95"] for v in g.values() if v.get("frame_ms", {}).get("n", 0) > 3)
    mx = max((v["frame_ms"]["max"] for v in g.values() if v.get("frame_ms", {}).get("n", 0) > 3), default=0)
    b8 = g.get("battle/d8", {}).get("frame_ms", {})
    return (f"各画面 p95 中位 {p95[len(p95) // 2] if p95 else '?'} 毫秒，{_longest(report, mx)}"
            + (f"，第八晚战斗 p95 {b8.get('p95')} 毫秒" if b8 else ""))


def _longest(report: dict, raw: float) -> str:
    """最长一帧扣掉机器人在想（parts.机器人）和验收截图（parts.截图）：这两样不是玩家会碰到的卡。
    慢帧（超过 33 毫秒）才逐帧记了各段；一帧都没有就是都不到 33。"""
    best, where = 0.0, ""
    for x in report.get("slow_frames", []):
        parts = x.get("parts", {}) or {}
        ms = float(x.get("ms", 0)) - float(parts.get("机器人", 0)) - float(parts.get("截图", 0))
        if ms > best:
            best, where = ms, f"{x.get('group', '?')} 第 {x.get('since', '?')} 帧"
    if not where:
        return f"最长一帧不到 33 毫秒（含机器人和截图 {raw} 毫秒）"
    return f"最长一帧 {best:.1f} 毫秒（扣掉机器人和截图，{where}；含它们 {raw} 毫秒）"


## 上线标准是「中配流畅，报实测帧时间和内存」（统筹定，650 作废）：这一行只报数，不拦。
def gate_memory(g: Gates, info: dict) -> None:
    w = info.get("warm", {})
    note = (f"冷开机：峰值 {info.get('peak_mib')} MiB、后半段 {_plateau(info.get('ws_log', []))} MiB；"
            f"第二次开机：峰值 {w.get('peak_mib')} MiB、后半段 {_plateau(w.get('ws_log', []))} MiB；"
            f"{_frame(info.get('report', {}))}")
    g.add("内存和帧时间（只报数）", True, "", note)


def gate_focus(g: Gates, info: dict, had_foreground: bool) -> None:
    f = info.get("focus", {})
    if not f:
        g.add("焦点", False, "", "没有焦点记录")
        return
    stolen = f.get("stolen", [])
    note = f"前台换了 {f.get('changes')} 次" + ("，都不是我们换的" if f.get("changes") and not stolen else "")
    log = [json.dumps(x, ensure_ascii=False) for x in f.get("log", [])]
    if not had_foreground:
        g.add("焦点", None if not stolen else False, f"抢 {len(stolen)} 次",
              "开始时没有前台窗口，「有没有被换掉」没验，只查了有没有落到我们身上；" + note, log)
    else:
        g.add("焦点", not stolen, f"抢 {len(stolen)} 次", note, log)


def publish(stage: Path, name: str, info: dict, g: Gates) -> None:
    target = PLAY / name
    if target.exists():
        g.add("放包", False, "", f"{target} 已经有了，不覆盖")
        return
    g.add("放包", True, "", str(target / EXE))
    PLAY.mkdir(parents=True, exist_ok=True)
    shutil.copytree(stage, target)
    keep = {k: info.get(k) for k in ("seconds", "peak_mib", "focus", "report", "room")}
    keep["sync"] = {k: info.get("sync", {}).get(k) for k in ("falls", "worst_gap_s", "max_clock_step_s", "ok")}
    keep["gates"] = g.rows
    (target / "verify.json").write_text(json.dumps(keep, ensure_ascii=False, indent=1), encoding="utf-8")


def build(a: argparse.Namespace, g: Gates, stamp: str, stage: Path) -> bool:
    try:
        tree = clean_tree(a.ref, stamp)
    except RuntimeError as e:
        return g.add("签出", False, "", str(e)[:300])
    g.add("签出", True, sh(["git", "rev-parse", "--short", "HEAD"], tree).stdout.strip(), a.ref)
    try:
        version = version_of(tree)
        ok = gate_compile(g, tree)
        ok = gate_content(g, tree) and ok
        ok = gate_shell_tests(g, tree) and ok
        a.seed = gate_editor_play(g, tree, a.seed)  # 没过记在关卡表里，main 按 g.failed() 拦
        if not gate_export(g, tree, stage, version):
            return False
        add_papers(tree, stage, version, a.ref)
        return ok
    finally:
        if not a.keep_tree:
            drop_tree(tree)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ref", default="origin/feat/v2")
    ap.add_argument("--name", default="")
    ap.add_argument("--resolution", default="1280x720")
    ap.add_argument("--seed", type=int, default=6, help="自动打一局用的种子")
    ap.add_argument("--timeout", type=int, default=1500, help="自动打一局最多等几秒")
    ap.add_argument("--focus-wait", type=int, default=120, help="等前台窗口最多几秒")
    ap.add_argument("--skip-play", action="store_true", help="只过关卡，不放进 play/")
    ap.add_argument("--keep-tree", action="store_true")
    a = ap.parse_args()
    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
    name = a.name or f"HeavyEnd-{stamp}"
    g = Gates()
    if (PLAY / name).exists() and not a.skip_play:
        g.add("放包", False, "", f"{PLAY / name} 已经有了，不覆盖。换个 --name。")
        print(g.table())
        return 1
    BUILD.mkdir(parents=True, exist_ok=True)
    stage = BUILD / f"stage-{stamp}"
    built = build(a, g, stamp, stage)
    if (stage / EXE).exists():
        fg = wait_for_foreground(a.focus_wait)
        g.add("焦点前提", True if fg else None, "", "有前台窗口" if fg else f"等了 {a.focus_wait} 秒没有前台窗口")
        info = play_once(stage, stamp, a)
        gate_play(g, info)
        gate_sync(g, info)
        gate_focus(g, info, bool(fg))
        gate_memory(g, info)
        if not g.failed() and built and not a.skip_play:
            publish(stage, name, info, g)
        (stage / "gates.json").write_text(json.dumps(g.rows, ensure_ascii=False, indent=1), encoding="utf-8")
    print(g.table())
    if g.failed() or not built:
        print("没放包。待查：", stage)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
