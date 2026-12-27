"""小图标换进游戏后截图：木板店、配件店、改装台、物品卡、架子、战斗里的木板和小图标、图鉴，三套尺寸。

    py -3 -B art/src/marks/v3/shots.py <批名>

先跑 godot --import 和 tex_check（assets/art/marks 四组逐张核对导入缓存），核对不过不截图。
画面截图在 tests/view/screens 的独立桌面里拍，战斗在 tests/view/battle/isolated_desktop.py 里拍（wood、marks 两套），
全部转成 jpg 放到 art/src/marks/v3/shots/<批名>/。拍完要逐张打开看。
"""

import os
import subprocess
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
GODOT = os.getenv("GODOT") or "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
# 木板店（拿起一块木板）、配件店和改装台（倒倒）、挑强化、物品卡、架子上带强化和缺陷的物品、卸缺陷、图鉴
PAGES = ["plank", "shop-dao", "dao-parts", "dao-lining", "install", "swap", "dent-pick", "examine",
         "rack-full", "flaw", "seen", "marks"]
MODES = [("1280x720", False), ("1280x720-large", True), ("3840x2160", False)]
BATTLE = ["wood", "marks"]
GROUPS = ["planks", "parts", "dents", "flaws"]


def run(cmd, timeout):
    env = {**os.environ, "PYTHONIOENCODING": "utf-8"}
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
                          timeout=timeout, env=env)


def tex_check():
    r = run([GODOT, "--headless", "--path", str(ROOT), "-s", "res://art/src/items/v3/tex_check.gd", "--",
             *[f"dir:res://assets/art/marks/{g}" for g in GROUPS]], timeout=1200)
    lines = [line for line in r.stdout.splitlines() if line.startswith("TEX_")]
    print("\n".join(lines[-5:]))
    if r.returncode or not any(line.startswith("TEX_OK") for line in lines):
        raise SystemExit("游戏里加载的小图标和 assets 里的 png 对不上，不截图")


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    out = HERE / "shots" / sys.argv[1]
    out.mkdir(parents=True, exist_ok=True)
    print("重新导入工程")
    run([GODOT, "--headless", "--path", str(ROOT), "--import"], timeout=1800)
    tex_check()
    for mode, large in MODES:
        r = run([sys.executable, "tests/view/screens/capture.py", mode, *PAGES], timeout=900)
        if "通过" not in r.stdout:
            raise SystemExit(r.stdout[-2000:] + r.stderr[-2000:])
        for page in PAGES:
            Image.open(ROOT / f"tests/view/screens/.visual-check/{mode}/{page}.png").convert("RGB").save(
                out / f"{mode}-{page}.jpg", quality=90)
        res = mode.split("-")[0]
        for suite in BATTLE:
            label = "marks-large" if large else "marks"
            r = run([sys.executable, "tests/view/battle/isolated_desktop.py", res, suite, "--label", label,
                     *(["--large"] if large else [])], timeout=900)
            if r.returncode:
                raise SystemExit(r.stdout[-2000:] + r.stderr[-2000:])
            for src in sorted((ROOT / f"tests/view/battle/.visual-check/{label}/{res}/{suite}").glob("*.png")):
                Image.open(src).convert("RGB").save(out / f"{mode}-battle-{suite}-{src.stem}.jpg", quality=90)
    print("截图在", out, "；逐张打开看过再报")


if __name__ == "__main__":
    main()
