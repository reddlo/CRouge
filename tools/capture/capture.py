"""通用截图工具：给一个场景、一组分辨率、一串动作，在独立 Windows 桌面里跑、截图、记帧时间和内存。
全程不抢焦点（每次运行都做焦点审计，抢了就报错），不碰系统鼠标键盘，存档写进临时用户目录。

两种用法：

1) 跑一个场景 + 动作计划（别的线一般用这个）
   py -3 tools/capture/capture.py plan 计划.json --res 1280x720,1920x1080 --out .visual-check/我的图
   计划格式见 tools/capture/driver.gd 顶上的说明；也可以直接写在命令行：
   py -3 tools/capture/capture.py plan --scene res://src/view/screens/shop.tscn \
        --actions '[{"call":"show_view","args":[{"$json":"res://tests/fixtures/views/shop.json"}]},{"wait":10},{"shot":"shop"}]'

2) 跑整个游戏（主场景或导出的 exe），把 -- 后面的参数原样交给游戏
   py -3 tools/capture/capture.py game --res 1280x720 --out .visual-check/autoplay -- --autoplay --seed 1
   py -3 tools/capture/capture.py game --exe F:/Git/LiWork/play/HeavyEnd-day1/HeavyEnd.exe -- --autoplay
   游戏模式下 --shots 自动指到每个分辨率自己的输出目录。

公共选项：--profile（不锁 60 帧，量真实帧时间）、--gpu-index N（换显卡）、--timeout 秒、--real-data（用真实用户目录，默认不用）、
--godot 引擎路径（也可设环境变量 CROUGE_GODOT）、--log-must 'TEXT'（日志里必须出现，可多次）。
每个分辨率一个子目录：截图、game.log、capture.json / report.json、overview_*.jpg 总览图，外加 run.json（进程内存峰值、焦点审计、用时）。
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

os.environ.setdefault("PYTHONIOENCODING", "utf-8")  # 子进程（renamed.py 等）的输出按 utf-8 读
for _s in (sys.stdout, sys.stderr):
    if hasattr(_s, "reconfigure"):
        _s.reconfigure(encoding="utf-8", errors="replace")  # 输出被重定向到文件时不按 GBK 炸

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))

from isolated_desktop import overview, run_isolated, sandbox_env  # noqa: E402

DEFAULT_GODOT = Path(ROOT.anchor) / "Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64.exe"


def engine(arg: str) -> Path:
    return Path(arg or os.getenv("CROUGE_GODOT") or shutil.which("godot") or DEFAULT_GODOT)


def plan_from(a: argparse.Namespace) -> dict:
    plan: dict = {}
    if a.plan:
        plan = json.loads(Path(a.plan).read_text(encoding="utf-8"))
    if a.scene:
        plan["scene"] = a.scene
    if a.actions:
        plan["actions"] = json.loads(a.actions)
    if not plan.get("actions"):
        raise SystemExit("计划里没有动作：给 计划.json 或 --actions")
    return plan


def base_args(a: argparse.Namespace, res: str, log: Path) -> list:
    timing = [] if a.profile else ["--fixed-fps", "60"]
    if a.gpu_index >= 0:
        timing += ["--gpu-index", str(a.gpu_index)]
    if a.compat:
        timing += ["--rendering-driver", "opengl3", "--rendering-method", "gl_compatibility"]
    return [*timing, "--disable-vsync", "--audio-driver", "Dummy", "--resolution", res, "--log-file", log]


def run_one(a: argparse.Namespace, res: str, folder: Path, plan_file: Path | None) -> dict:
    folder.mkdir(parents=True, exist_ok=True)
    log = folder / "game.log"
    if a.mode == "plan":
        args = [engine(a.godot), "--path", ROOT, *base_args(a, res, log),
                "-s", "res://tools/capture/driver.gd", "--", plan_file, folder]
        cwd = ROOT
    else:
        exe = Path(a.exe) if a.exe else engine(a.godot)
        project = [] if a.exe else ["--path", ROOT]
        extra = list(a.rest)
        if "--autoplay" in extra and "--shots" not in extra:  # 自动玩的截图放到这个分辨率的目录
            extra += ["--shots", folder]
        if "--windowed" not in extra:
            extra.append("--windowed")
        args = [exe, *project, *base_args(a, res, log), "--", *extra]
        cwd = exe.parent if a.exe else ROOT
    env, holder = sandbox_env(folder.parent, a.real_data)
    try:
        info = run_isolated(cwd, args, env=env, timeout=a.timeout)
    finally:
        if holder:
            holder.cleanup()
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    missing = [m for m in a.log_must if m not in text]
    if missing:
        raise RuntimeError(f"{res}：日志里没有 {missing}，见 {log}")
    if a.mode == "plan" and "CAPTURE_DONE ok=true" not in text:
        raise RuntimeError(f"{res}：截图计划没跑完，见 {log}\n{text[-2000:]}")
    info["script_errors"] = text.count("SCRIPT ERROR")
    (folder / "run.json").write_text(json.dumps(info, ensure_ascii=False, indent=1), encoding="utf-8")
    overview(folder)
    return info


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("mode", choices=["plan", "game"])
    ap.add_argument("plan", nargs="?", default="")
    ap.add_argument("--scene", default="")
    ap.add_argument("--actions", default="")
    ap.add_argument("--exe", default="")
    ap.add_argument("--res", default="1920x1080")
    ap.add_argument("--out", default=str(ROOT / ".visual-check/capture"))
    ap.add_argument("--timeout", type=float, default=240)
    ap.add_argument("--profile", action="store_true")
    ap.add_argument("--real-data", action="store_true")
    ap.add_argument("--godot", default="")
    ap.add_argument("--compat", action="store_true", help="用 OpenGL 兼容渲染器跑（比对内存用）")
    ap.add_argument("--gpu-index", type=int, default=-1, help="用第几块显卡（Godot 的 --gpu-index），量核显用")
    ap.add_argument("--log-must", action="append", default=[])
    argv = sys.argv[1:]
    rest: list = []
    if "--" in argv:
        cut = argv.index("--")
        argv, rest = argv[:cut], argv[cut + 1:]
    a = ap.parse_args(argv)
    a.rest = rest
    out = Path(a.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    plan_file = None
    if a.mode == "plan":
        plan_file = out / "plan.json"
        plan_file.write_text(json.dumps(plan_from(a), ensure_ascii=False, indent=1), encoding="utf-8")
    summary = {}
    for res in a.res.split(","):
        info = run_one(a, res.strip(), out / res.strip(), plan_file)
        summary[res] = {k: info[k] for k in ("seconds", "peak_mib", "script_errors")}
        print(f"{res}: 用时 {info['seconds']} 秒，进程内存峰值 {info['peak_mib']} MiB，"
              f"脚本错误 {info['script_errors']}，焦点 {info['focus']}")
    (out / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, TimeoutError) as e:
        print("截图失败：", e)
        sys.exit(1)
