"""从任意提交重建试玩副本（带远程的手），放到 F:/Git/LiWork/playtest/heavyend-r2/。

    py -3 tools/hand/build_playtest.py [--ref origin/feat/v2] [--out F:/Git/LiWork/playtest/heavyend-r2]

副本里只有 HeavyEnd.exe、play.sh、hand.py、players/（截图）。存档、日志、报错在旁边的 <副本名>-private/，玩家看不到。
手的脚本只在这里拷进临时 worktree 的 res://_hand/ 并注册自动加载；正式出包（tools/export/release.py）不经过这一步。
有人正在玩（exe 被占着）就不重建。已有的截图和存档不动。
"""
from __future__ import annotations

import argparse
import datetime as dt
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GODOT = "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
BUILD = Path("F:/Git/LiWork/build")


def sh(args, cwd, timeout=900):
    r = subprocess.run([str(a) for a in args], cwd=cwd, capture_output=True, text=True, creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS, encoding="utf-8",
                       errors="replace", timeout=timeout)
    if r.returncode:
        raise RuntimeError(f"{args[0]} 失败：{(r.stdout + r.stderr)[-2000:]}")
    return r


def add_hand(tree: Path) -> None:
    (tree / "_hand").mkdir()
    shutil.copy2(HERE / "hand.gd", tree / "_hand/hand.gd")
    proj = tree / "project.godot"
    text = proj.read_text(encoding="utf-8")
    line = 'Hand="*res://_hand/hand.gd"\n'
    text = text.replace("[autoload]\n", "[autoload]\n" + line) if "[autoload]" in text else text + "\n[autoload]\n\n" + line
    proj.write_text(text, encoding="utf-8")


def check_art(tree: Path, exe: Path) -> None:
    """打好的 .bc7z 每一张都要在包里（包里的文件表是明文路径）。"""
    made = [p.relative_to(tree).as_posix() for p in (tree / "assets/art").rglob("*.bc7z")]
    blob = exe.read_bytes()
    lost = [m for m in made if m.encode() not in blob]
    if not made or lost:
        raise RuntimeError(f"场景和界面的图没进包：打了 {len(made)} 张，缺 {len(lost)} 张 {lost[:5]}")
    print(f"场景和界面的图 {len(made)} 张都在包里")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ref", default="origin/feat/v2")
    ap.add_argument("--out", default="F:/Git/LiWork/playtest/heavyend-r2")
    a = ap.parse_args()
    out = Path(a.out)
    exe = out / "HeavyEnd.exe"
    if exe.exists():
        try:
            exe.rename(exe)  # 有人在玩时改不了名
        except OSError:
            print("有人正在玩（exe 被占着），先让大家 stop 再重建。")
            return 1
    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
    tree = BUILD / f"hand-{stamp}"
    sh(["git", "fetch", "-q", "origin"], ROOT)
    sh(["git", "worktree", "add", "--detach", "-f", tree, a.ref], ROOT)
    try:
        commit = sh(["git", "rev-parse", "--short", "HEAD"], tree).stdout.strip()
        add_hand(tree)
        sh([GODOT, "--headless", "--path", tree, "--import"], tree)
        # 跟 tools/export/release.py 同一步：场景和界面大图打成 .bc7z，源 PNG 不进包；漏了的话玩家看到的全是空底（12-28 出过）
        sh([GODOT, "--headless", "--path", tree, "-s", "res://tools/art/pack_art.gd"], tree)
        stage = BUILD / f"hand-stage-{stamp}"
        stage.mkdir()
        r = subprocess.run([GODOT, "--headless", "--path", str(tree), "--export-release", "Windows", str(stage / "HeavyEnd.exe")],
                           capture_output=True, text=True, creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS, encoding="utf-8", errors="replace", timeout=900)
        if not (stage / "HeavyEnd.exe").exists():
            raise RuntimeError("导出失败：" + (r.stdout + r.stderr)[-2000:])
        check_art(tree, stage / "HeavyEnd.exe")
    finally:
        sh(["git", "worktree", "remove", "--force", tree], ROOT)
    out.mkdir(parents=True, exist_ok=True)
    shutil.copy2(stage / "HeavyEnd.exe", exe)
    shutil.copy2(HERE / "hand.py", out / "hand.py")
    shutil.copy2(HERE / "play.sh", out / "play.sh")
    (out / "players").mkdir(exist_ok=True)
    private = out.parent / (out.name + "-private")
    private.mkdir(exist_ok=True)
    (private / "build.txt").write_text(f"{a.ref} {commit} {stamp}\n", encoding="utf-8")
    shutil.rmtree(stage, ignore_errors=True)
    print(f"好了：{out}（{a.ref} = {commit}）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
