"""在干净检出跑一遍战斗画面验收。缺少 PASS、Godot 诊断和超时一律退回。"""
from concurrent.futures import ThreadPoolExecutor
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
    "card": ["WATER_PASS", "CARDS_DATA_PASS", "MARKS_PASS", "TIER_PASS", "COVER_PASS", "CARD_PASS"],
    "replay": ["REPLAY 14 场，错误 0"],
    "battle": ["BATTLE_PASS 14 rows="],
    "state": ["STATE_PASS"],
    "audio": ["AUDIO_PASS"],
    "clock": ["CLOCK_PASS"],
    "boards": ["BOARDS_PASS"],
    "piles": ["PILE_PASS"],
    "piao": ["PIAO_PASS"],
    "overlap": ["OVERLAP_PASS"],
    "outcome": ["OUTCOME_PASS"],
    "terms": ["TERMS_PASS"],
    "parts": ["PARTS_PASS"],
    "edge": ["QUIZ_PASS 10", "PLANK_PASS 12", "EDGE_PASS 35"],
    "impact": ["IMPACT_PASS 14", "TRACE_PASS"],
    "engine": ["FROZEN_PASS", "ENGINE_PASS 14"],
    "water": ["WATER_PASS"],
    "shape": ["SHAPE_PASS"],
    "pov": ["POV_PASS"],
    "belly": ["BELLY_PASS"],
    "bucket_sweep": ["SWEEP_PASS"],
    "block": ["BLOCK_PASS"],
    "card_tags": ["CARDTAG_PASS"],
    "perf": ["PERF_PASS"],
    "outline": ["OUTLINE_PASS"],
}
# 时限只防卡死，不当性能检查：两千场逐拍核对（water）空闲时要七十秒，battle 三十多秒；
# 几条线同时跑、机器忙时会慢一倍多（12-27 因此误报过两次），所以都放宽。
SLOW = {"water": 240, "battle": 180}
LIMIT = 120
WORKERS = 3   # 同时跑几组；每组各用自己的用户目录


def launch(root, sandbox, *args, limit=LIMIT):
    cmd = [GODOT, "--headless", "--path", root, *args]
    flags = subprocess.CREATE_NO_WINDOW | subprocess.BELOW_NORMAL_PRIORITY_CLASS if platform.system() == "Windows" else 0
    result = subprocess.run(cmd, timeout=limit, capture_output=True, text=True, encoding="utf8",
                            env=dict(os.environ, APPDATA=str(sandbox)), cwd=root, creationflags=flags)
    output = result.stdout + result.stderr
    if result.returncode or re.search(r"\b(?:ERROR|WARNING):", output):
        print(output.strip(), flush=True)
        raise SystemExit(f"{args[-1]} 检查失败，退出码 {result.returncode}")
    return output


def check(name, markers, sandbox, root=ROOT):
    output = launch(root, sandbox, "--quit-after", "4800", "-s", f"tests/view/battle/{name}_check.gd", "--", "--data", str(sandbox / "saves"), limit=SLOW.get(name, LIMIT))
    print(output.strip(), flush=True)
    if any(m not in output for m in markers):
        raise SystemExit(f"{name} 未完成")


def real_round(sandbox):
    # 真局依赖 Godot 的全局脚本类表。只在副本导入脚本，不让编辑器改工作树的 UID。
    project = Path(sandbox) / "round"
    project.mkdir()
    shutil.copy2(ROOT / "project.godot", project)
    shutil.copytree(ROOT / "src", project / "src")
    launch(project, sandbox, "--editor", "--import")
    for folder in ("data", "assets/font", "assets/art/items", "assets/art/marks", "assets/art/blocks", "assets/art/battle"):
        shutil.copytree(ROOT / folder, project / folder)
    script = project / "tests/view/battle/flow_check.gd"
    script.parent.mkdir(parents=True)
    shutil.copy2(HERE / script.name, script)
    check("flow", ["FLOW_PASS", "RETIRE_PASS", "HAND_PASS", "STAGE_PASS"], sandbox, project)


def main():
    start = time.monotonic()
    scratch = HERE / ".scratch"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as sandbox:
        # 每组用不同的用户目录，避免同时改 Godot 日志。一组不过也接着跑完，最后一起报。
        failed = []
        with ThreadPoolExecutor(max_workers=WORKERS) as pool:
            jobs = {}
            rounds = Path(sandbox) / "simulation"
            rounds.mkdir()
            jobs["flow"] = pool.submit(real_round, rounds)
            for name, markers in CASES.items():
                home = Path(sandbox) / f"home-{name}"
                home.mkdir()
                jobs[name] = pool.submit(check, name, markers, home)
            for name, job in jobs.items():
                try:
                    job.result()
                except (Exception, SystemExit) as why:
                    failed.append(name)
                    print(f"[{name}] 未通过：{str(why)[-300:]}", flush=True)
        if failed:
            raise SystemExit("没过的组：" + "、".join(failed))
    print(f"VIEW_PASS {len(CASES)+1} 组，{time.monotonic()-start:.2f} 秒")


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf8")
    main()
