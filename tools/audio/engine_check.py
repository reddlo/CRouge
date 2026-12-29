"""声音的引擎检查，一条命令跑完，约一分钟。只用标准库，不要声音制作依赖。

    py -3 -X utf8 tools/audio/engine_check.py [--godot <Godot 控制台版路径>] [--jobs 4]

每个脚本各起一个无头 Godot（不出声：无头用哑声卡），最多同时 --jobs 个，进程设低优先级。
一项算过要同时满足：退出码 0、输出里有它的通过标记、没有 SCRIPT ERROR / Parse Error / ERROR:、没超时。
三条都看：退出码、通过标记、报错字样。缺一样都可能让「脚本根本没跑起来」混过去。
全过退出码 0，否则 1。
"""
import argparse
import os
import re
import subprocess
import sys
import time
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GODOT = "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
# (脚本, 通过标记)
CHECKS = [
    ("res://tools/audio/test.gd", r"声音 \d+ 项断言，0 错误"),
    ("res://tools/audio/review_test.gd", r"声音审查回归 \d+ 项，0 错误"),
    ("res://tools/audio/pause_test.gd", r"暂停试听 \d+ 项，0 错误"),
    ("res://tools/audio/day_probe.gd", r"白天总线实测通过"),
    ("res://tools/audio/probe.gd", r"总线实测通过"),
    ("res://tools/audio/step_probe.gd", r"音乐保持 true"),
    ("res://tests/deep/audio_deep.gd", r"声音深查 \d+ 条，失败 0 条"),
    ("res://tests/view/battle/audio_check.gd", r"AUDIO_PASS"),
]
BAD = re.compile(r"SCRIPT ERROR|Parse Error|^ERROR:|Failed to load script", re.M)
TIMEOUT = 120


def run(godot: str, script: str, marker: str) -> tuple[str, bool, str, float]:
    started = time.monotonic()
    flags = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0)
    cmd = [godot, "--headless", "--audio-driver", "Dummy", "--path", str(ROOT), "--script", script]
    try:
        with tempfile.TemporaryDirectory(prefix="heavy-audio-") as home:
            env = dict(os.environ, APPDATA=home, LOCALAPPDATA=home, XDG_DATA_HOME=home)
            r = subprocess.run([*cmd, "--", "--data", home], capture_output=True, text=True,
                               encoding="utf8", errors="replace", env=env, timeout=TIMEOUT, creationflags=flags)
    except subprocess.TimeoutExpired:
        return script, False, f"超时 {TIMEOUT} 秒", time.monotonic() - started
    except OSError as exc:
        return script, False, str(exc), time.monotonic() - started
    out = r.stdout + "\n" + r.stderr
    why = []
    if r.returncode != 0:
        why.append(f"退出码 {r.returncode}")
    if not re.search(marker, out):
        why.append("没有通过标记")
    bad = BAD.findall(out)
    if bad:
        why.append("报错 " + "、".join(sorted(set(bad))))
    tail = "\n".join(line for line in out.splitlines() if line.strip() and not line.startswith("   ")) [-1500:]
    return script, not why, "；".join(why) + ("\n" + tail if why else ""), time.monotonic() - started


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--godot", default=os.environ.get("GODOT") or GODOT)
    p.add_argument("--jobs", type=int, default=4)
    a = p.parse_args()
    if not Path(a.godot).exists():
        print(f"找不到 Godot：{a.godot}", file=sys.stderr)
        return 1
    started = time.monotonic()
    with ThreadPoolExecutor(max_workers=min(4, max(1, a.jobs))) as pool:
        results = list(pool.map(lambda c: run(a.godot, *c), CHECKS))
    failed = 0
    for script, ok, detail, secs in results:
        print(f"{'过' if ok else '没过'}  {script}  {secs:.0f} 秒")
        if not ok:
            failed += 1
            print("    " + detail.replace("\n", "\n    "))
    print(f"声音引擎检查 {len(results)} 项，没过 {failed} 项，用时 {time.monotonic() - started:.0f} 秒")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
