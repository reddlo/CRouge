"""引导走查：在独立桌面里开真外壳，照计划点、拖、截图。不抢焦点、不出声，存档只写进 --data 临时目录。

    py -3 tools/guide/walk.py 计划.json [--res 1280x720,3840x2160] [--out .scratch/guide/名字] [--headless]

计划格式见 tools/guide/walk.gd 顶上。每个分辨率一个子目录：截图、trail.jsonl（每一步之后那一屏的提示）、game.log。
计划里的 args.data 不用写，这里每次给一个新的空目录（<输出>/<分辨率>/data/）。
计划里的 "files" 是开机前先摆进那个目录的文件（设置、拷来的旧存档）。
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

for _s in (sys.stdout, sys.stderr):
    if hasattr(_s, "reconfigure"):
        _s.reconfigure(encoding="utf-8", errors="replace")

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/capture"))

GODOT = Path(os.getenv("CROUGE_GODOT") or "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64.exe")
GODOT_CONSOLE = Path(os.getenv("CROUGE_GODOT_CONSOLE") or "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe")


def run_one(plan: dict, res: str, folder: Path, headless: bool, timeout: float, keep_data: bool) -> dict:
    data = folder / "data"
    if data.exists() and not keep_data:
        shutil.rmtree(data)
    data.mkdir(parents=True, exist_ok=True)
    for old in folder.glob("*.png"):
        old.unlink()
    plan = json.loads(json.dumps(plan))
    # 开机前先摆进存档目录的文件：{"settings.json": {...}} 直接写；值是 "@路径" 的照抄那个文件（旧存档只许这样拷着用）
    for name, content in plan.pop("files", {}).items():
        if isinstance(content, str) and content.startswith("@"):
            shutil.copyfile(content[1:], data / name)
        else:
            (data / name).write_text(json.dumps(content, ensure_ascii=False), encoding="utf-8")
    plan.setdefault("scene", "res://src/shell/main.tscn")
    plan.setdefault("args", {})
    plan["args"].update({"data": data.as_posix() + "/", "windowed": True})
    plan_file = folder / "plan.json"
    plan_file.write_text(json.dumps(plan, ensure_ascii=False, indent=1), encoding="utf-8")
    log = folder / "game.log"
    common = ["--path", ROOT, "--fixed-fps", "60", "--disable-vsync", "--audio-driver", "Dummy", "--resolution", res,
              "--log-file", log, "-s", "res://tools/guide/walk.gd", "--", plan_file, folder]
    if headless:
        code = subprocess.call([str(a) for a in [GODOT_CONSOLE, "--headless", *common]], cwd=ROOT,
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=timeout,
                               creationflags=0x00004000)
        info = {"exit": code}
    else:
        from isolated_desktop import overview, run_isolated, sandbox_env
        env, holder = sandbox_env(folder)
        try:
            info = run_isolated(ROOT, [GODOT, *common], env=env, timeout=timeout)
        finally:
            if holder:
                holder.cleanup()
        overview(folder)
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    info["script_errors"] = text.count("SCRIPT ERROR")
    info["done"] = "CAPTURE_DONE ok=true" in text
    if not info["done"]:
        raise RuntimeError(f"{res}：计划没走完，见 {log}\n{text[-1500:]}")
    return info


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("plan")
    ap.add_argument("--res", default="1280x720")
    ap.add_argument("--out", default="")
    ap.add_argument("--headless", action="store_true")
    ap.add_argument("--keep-data", action="store_true", help="不清空上一次的存档目录（接着上一次走）")
    ap.add_argument("--timeout", type=float, default=300)
    a = ap.parse_args()
    plan = json.loads(Path(a.plan).read_text(encoding="utf-8"))
    out = Path(a.out or ROOT / ".scratch/guide" / Path(a.plan).stem).resolve()
    bad = 0
    for res in a.res.split(","):
        folder = out / res.strip()
        folder.mkdir(parents=True, exist_ok=True)
        try:
            info = run_one(plan, res.strip(), folder, a.headless, a.timeout, a.keep_data)
            print(f"{res}: 走完，脚本错误 {info['script_errors']}，{folder}")
            bad += info["script_errors"]
        except (RuntimeError, TimeoutError, subprocess.TimeoutExpired) as e:
            print(f"{res}: 没走完：{e}")
            bad += 1
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
