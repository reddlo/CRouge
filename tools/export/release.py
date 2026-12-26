"""一条命令出包：从干净的提交导出 Windows 64 位独立版，验证，放进 play/ 下一个新文件夹。

    py -3 tools/export/release.py                         # 从 origin/feat/v2 出包，文件夹名按日期
    py -3 tools/export/release.py --name HeavyEnd-day1    # 指定文件夹名（已存在就停，不覆盖）
    py -3 tools/export/release.py --ref origin/reddlo/v2-shell --skip-play

步骤（任何一步出错立刻停，play/ 里不留半成品）：
 1. git fetch，在 build/ 下开一个临时 worktree，签出 --ref（干净，不带本地改动）
 2. 导入资源、跑全部脚本编译检查（tests/compile_all.gd，有就跑）
 3. 按 export_presets.cfg 用自定义模板导出，版本号 = project.godot 的版本 + 提交数
 4. 把 exe 和 LICENSES、制作名单、说明拷进 build/ 里的待发目录
 5. 验证：把待发目录整个拷到一个新的空目录，换掉用户目录（APPDATA 等），不带引擎、不带开发目录，
    在独立桌面里启动，自动从标题打一整局（用画面上的真按钮）；报错、卡死、抢焦点都算失败
 6. 都过了才拷到 play/<名字>/。play/ 里已有的东西一律不动。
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

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/capture"))

from isolated_desktop import overview, run_isolated, sandbox_env  # noqa: E402

GODOT = Path(os.getenv("CROUGE_GODOT_CONSOLE") or "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe")
TEMPLATES = Path("F:/Tools/Godot/export_templates_4.8/x")
BUILD = Path(os.getenv("CROUGE_BUILD") or "F:/Git/LiWork/build")
PLAY = Path(os.getenv("CROUGE_PLAY") or "F:/Git/LiWork/play")
EXE = "HeavyEnd.exe"


def sh(args: list, cwd: Path, timeout: int = 600, check: bool = True) -> subprocess.CompletedProcess:
    print("  $", " ".join(str(a) for a in args))
    r = subprocess.run([str(a) for a in args], cwd=cwd, capture_output=True, text=True,
                       encoding="utf-8", errors="replace", timeout=timeout)
    if check and r.returncode != 0:
        tail = (r.stdout + r.stderr)[-3000:]
        raise RuntimeError(f"命令失败（{r.returncode}）：{args[0]}\n{tail}")
    return r


def clean_tree(ref: str, stamp: str) -> Path:
    print("[1] 签出干净的", ref)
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


def patch_preset(tree: Path, version: str) -> None:
    path = tree / "export_presets.cfg"
    if not path.exists():
        raise RuntimeError(f"{path} 不存在：这个提交还没有导出设置（外壳线的分支合进去了吗？）")
    text = path.read_text(encoding="utf-8")
    text = re.sub(r'application/(file|product)_version="[^"]*"', lambda m: f'application/{m.group(1)}_version="{version}"', text)
    text = text.replace("F:/Tools/Godot/export_templates_4.8/x", TEMPLATES.as_posix())
    path.write_text(text, encoding="utf-8")


def check_and_export(tree: Path, stage: Path, version: str) -> None:
    print("[2] 导入资源、编译检查")
    sh([GODOT, "--headless", "--path", tree, "--import"], tree, timeout=900)
    if (tree / "tests/compile_all.gd").exists():
        r = sh([GODOT, "--headless", "--path", tree, "-s", "res://tests/compile_all.gd"], tree, check=False)
        if r.returncode != 0 or "SCRIPT ERROR" in r.stdout + r.stderr:
            raise RuntimeError("脚本编译检查没过：\n" + (r.stdout + r.stderr)[-3000:])
    print("[3] 导出", version)
    patch_preset(tree, version)
    stage.mkdir(parents=True)
    r = sh([GODOT, "--headless", "--path", tree, "--export-release", "Windows", stage / EXE], tree, timeout=900, check=False)
    if r.returncode != 0 or not (stage / EXE).exists():
        raise RuntimeError("导出失败：\n" + (r.stdout + r.stderr)[-3000:])


def add_papers(tree: Path, stage: Path, version: str, ref: str) -> None:
    print("[4] 许可和说明")
    if (tree / "LICENSES").exists():
        shutil.copytree(tree / "LICENSES", stage / "LICENSES")
    (stage / "LICENSES").mkdir(exist_ok=True)
    for extra in sorted((tree / "tools/audio/LICENSES").glob("*.md")):  # 声音线维护的来源表，原样带上
        shutil.copy2(extra, stage / "LICENSES" / extra.name)
    for name in ("CREDITS.txt", "README-player.txt"):
        src = HERE / name if not (tree / "tools/export" / name).exists() else tree / "tools/export" / name
        if src.exists():
            target = "说明.txt" if name == "README-player.txt" else name
            text = src.read_text(encoding="utf-8").replace("{version}", version)
            (stage / target).write_text(text, encoding="utf-8-sig")
    commit = sh(["git", "rev-parse", "--short", "HEAD"], tree).stdout.strip()
    (stage / "build.json").write_text(json.dumps({"version": version, "ref": ref, "commit": commit,
        "built": dt.datetime.now().isoformat(timespec="seconds")}, ensure_ascii=False, indent=1), encoding="utf-8")


def verify(stage: Path, stamp: str, resolution: str, timeout: int, seed: int = 3) -> dict:
    print("[5] 在干净目录、换掉的用户目录、独立桌面里自动打一局")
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
    args = [game / EXE, "--resolution", resolution, "--disable-vsync", "--audio-driver", "Dummy", "--log-file", log,
            "--", "--autoplay", "--windowed", "--seed", str(seed), "--shots", shots]
    try:
        info = run_isolated(game, args, env=env, timeout=timeout)
    except Exception as e:
        raise RuntimeError(f"验证没过：{e}\n日志：{log}") from e
    finally:
        if holder:
            holder.cleanup()
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    if "AUTOPLAY_DONE ok=true" not in text:
        raise RuntimeError(f"自动打一局没过，日志：{log}\n" + text[-2500:])
    report = json.loads((shots / "report.json").read_text(encoding="utf-8"))
    sync = shots / "sync" / "sync.json"
    if sync.exists():
        s = json.loads(sync.read_text(encoding="utf-8"))
        report["sync"] = {k: s[k] for k in ("falls", "worst_gap_s", "max_clock_step_s", "ok")}
    overview(shots)
    info.update({"room": str(room), "log": str(log), "report": report})
    print(f"  通过：{report['screens']} 张画面，{report['steps']} 下点击，用时 {info['seconds']} 秒，内存峰值 {info['peak_mib']} MiB")
    return info


def publish(stage: Path, name: str, info: dict) -> Path:
    target = PLAY / name
    if target.exists():
        raise RuntimeError(f"{target} 已经有了，不覆盖。换个 --name。")
    print("[6] 放到", target)
    PLAY.mkdir(parents=True, exist_ok=True)
    shutil.copytree(stage, target)
    keep = {k: info[k] for k in ("seconds", "peak_mib", "focus")}
    keep["report"] = info["report"]
    (target / "verify.json").write_text(json.dumps(keep, ensure_ascii=False, indent=1), encoding="utf-8")
    return target


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ref", default="origin/feat/v2")
    ap.add_argument("--name", default="")
    ap.add_argument("--resolution", default="1280x720")
    ap.add_argument("--seed", type=int, default=3, help="自动打一局用的种子")
    ap.add_argument("--timeout", type=int, default=1500, help="自动打一局最多等几秒")
    ap.add_argument("--skip-play", action="store_true", help="只导出验证，不放进 play/")
    ap.add_argument("--keep-tree", action="store_true")
    a = ap.parse_args()
    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
    name = a.name or f"HeavyEnd-{stamp}"
    if (PLAY / name).exists() and not a.skip_play:
        print(f"{PLAY / name} 已经有了，不覆盖。换个 --name。")
        return 2
    BUILD.mkdir(parents=True, exist_ok=True)
    tree = clean_tree(a.ref, stamp)
    stage = BUILD / f"stage-{stamp}"
    try:
        version = version_of(tree)
        check_and_export(tree, stage, version)
        add_papers(tree, stage, version, a.ref)
    finally:
        if not a.keep_tree:
            drop_tree(tree)
    info = verify(stage, stamp, a.resolution, a.timeout, a.seed)
    if a.skip_play:
        print("只验证，没放进 play/。待发目录：", stage)
        return 0
    target = publish(stage, name, info)
    print("好了：", target / EXE)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except RuntimeError as e:
        print("出包失败：", e)
        sys.exit(1)
