"""引导整局验收：真外壳（main.tscn）、真按钮、真存档（临时目录），headless，两趟并行，各一分半上下。

    py -3 tools/guide/check.py            # 照提示做一整局 + 不理提示一整局
    py -3 tools/guide/check.py --seed 6   # 换种子（默认 6：这个种子照提示做，16 条全出）

过的标准：
- 照提示做（--follow）那一局：guide.json 里每一条都亮出来过、都收掉了；战斗里的几句都停过；
- 不理提示那一局：照常打完，亮过的每一条都收掉了；
- 两局都没有脚本错误；提示指的地方都在画面上、牌子没盖住它指的东西、没出画面（自动玩每换一屏查一次）。
逐步做、退出重进、Skip、第二局、旧存档这些在 tests/shell/t_guide.gd（py -3 tools/test_all.py 开场小课）。
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

for _s in (sys.stdout, sys.stderr):
    if hasattr(_s, "reconfigure"):
        _s.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parents[2]
GODOT = os.getenv("CROUGE_GODOT_CONSOLE") or "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
OUT = ROOT / ".scratch" / "guide-check"


def play(name: str, seed: int, extra: list) -> dict:
    data = OUT / name
    if data.exists():
        shutil.rmtree(data)
    data.mkdir(parents=True)
    log = OUT / (name + ".log")
    cmd = [GODOT, "--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", "--",
           "--autoplay", "--guide", "--bot", "smart", "--seed", str(seed), "--windowed", "--fresh",
           "--data", data.as_posix() + "/", *extra]
    with open(log, "w", encoding="utf-8", errors="replace") as f:
        subprocess.call(cmd, cwd=ROOT, stdout=f, stderr=subprocess.STDOUT, creationflags=0x00004000, timeout=600)
    text = log.read_text(encoding="utf-8", errors="replace")
    m = re.search(r"AUTOPLAY_REPORT (.*)", text)
    if not m:
        return {"name": name, "bad": [f"没出报告，见 {log}"]}
    r = json.loads(m.group(1))
    on = [g["id"] for g in r["guide"] if g.get("on")]
    off = {g["id"]: g["off"] for g in r["guide"] if "off" in g}
    return {"name": name, "on": on, "off": off, "coach": [c["key"] for c in r["coach"]], "report": r,
            "bad": list(r["problems"]) + ([f"脚本错误 {r['script_errors']} 条"] if r["script_errors"] else [])
                   + [f"{i} 亮过没收掉" for i in on if i not in off]}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--seed", type=int, default=6)
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    steps = json.loads((ROOT / "data/story/guide.json").read_text(encoding="utf-8"))["steps"]
    ids = [s["id"] for s in steps]
    with ThreadPoolExecutor(max_workers=2) as pool:
        follow, ignore = pool.map(lambda x: play(*x), [("follow", a.seed, ["--follow"]), ("ignore", a.seed, [])])
    for r in (follow, ignore):
        if "on" in r:
            end = r["report"]["outcomes"][-1] if r["report"]["outcomes"] else {}
            print(f"{r['name']}：打到第 {end.get('day', '?')} 天，亮过 {len(r['on'])} 条，战斗里停过 {' '.join(r['coach'])}")
            print("  " + "  ".join(f"{i}:{r['off'].get(i, '没收')}" for i in r["on"]))
    missing = [i for i in ids if i not in follow.get("on", [])]
    if missing:
        follow["bad"].append("照提示做的那一局没亮过：" + " ".join(missing) + "（换了提示数据或货的抽法以后，换个种子或看判据）")
    want = {"trigger", "fill", "nails"} - set(follow.get("coach", []))
    if want:
        follow["bad"].append("战斗里没停过：" + " ".join(sorted(want)))
    bad = [f"{r['name']}：{b}" for r in (follow, ignore) for b in r["bad"]]
    for b in bad:
        print("没过  " + b)
    print("引导整局验收：" + ("全过" if not bad else f"{len(bad)} 处没过") + f"（日志和存档在 {OUT}）")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
