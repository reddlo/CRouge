"""在干净检出跑一遍战斗画面验收。缺少 PASS、Godot 诊断和超时一律退回。"""
from pathlib import Path
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
GODOT = os.getenv("CROUGE_GODOT") or shutil.which("godot") or (
    Path(ROOT.anchor) / "Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe")
CASES = {
    "common": ["COMMON_PASS"],
    "card": ["WATER_PASS", "CARDS_DATA_PASS", "CARD_PASS"],
    "replay": ["REPLAY 14 场，错误 0"],
    "battle": ["BATTLE_PASS 14 rows="],
    "after": ["AFTER_PASS 14 次跳转 "],
    "edge": ["QUIZ_PASS 10", "PLANK_PASS 12", "EDGE_PASS 35"],
    "impact": ["IMPACT_PASS 14", "TRACE_PASS"],
    "engine": ["FROZEN_PASS", "ENGINE_PASS 14"],
}


def check(name, markers, sandbox):
    cmd = [GODOT, "--headless", "--path", ROOT, "--quit-after", "4800",
           "-s", f"tests/view/battle/{name}_check.gd"]
    flags = subprocess.CREATE_NO_WINDOW if platform.system() == "Windows" else 0
    result = subprocess.run(cmd, timeout=55, capture_output=True, text=True, encoding="utf8",
                            env=dict(os.environ, APPDATA=sandbox), cwd=ROOT, creationflags=flags)
    output = result.stdout + result.stderr
    print(output.strip(), flush=True)
    if result.returncode or any(m not in output for m in markers) or re.search(r"\b(?:ERROR|WARNING):", output):
        raise SystemExit(f"{name} 检查失败，退出码 {result.returncode}")


def main():
    start = time.monotonic()
    scratch = HERE / ".scratch"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as sandbox:
        for name, markers in CASES.items():
            check(name, markers, sandbox)
    print(f"VIEW_PASS {len(CASES)} 组，{time.monotonic()-start:.2f} 秒")


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf8")
    main()
