"""一条命令验证界面。仅在测试目录导入，让各线源码保持原状。"""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = HERE / ".visual-check"
ENGINE = Path(os.getenv("CROUGE_GODOT") or shutil.which("godot") or
              Path(ROOT.anchor) / "Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe")


def prepare():
    OUT.mkdir(exist_ok=True)
    project = Path(tempfile.mkdtemp(prefix="preview-", dir=OUT))
    for folder in ("src/view/screens", "src/view/common", "src/view/battle", "src/shell", "src/audio", "assets/audio",
                   "src/run", "src/rules", "src/systems",
                   "tests/fixtures/views", "assets/art/items", "assets/art/scenes", "assets/art/characters", "assets/art/fx", "assets/art/blocks",
                   "assets/art/planks", "assets/art/marks", "assets/font", "art/style/characters", "art/style/items", "data"):
        if (ROOT / folder).exists():
            shutil.copytree(ROOT / folder, project / folder)
    tests = project / "tests/view/screens"
    tests.mkdir(parents=True)
    for script in HERE.glob("*.gd"):
        shutil.copy2(script, tests)
    shutil.copy2(ROOT / "project.godot", project)
    # 物品原画已逾千张，实局校验按开发态按需读 PNG。私有桌面另做逐像素验收。
    (project / "art/.gdignore").touch()
    (project / "assets/art/items/.gdignore").touch()
    run(project, "import", "--import", marker="", timeout=1200)   # 导入整份副本：机器忙时四五分钟，不算检查
    (OUT / "preview.txt").write_text(project.name, encoding="utf8")
    return project


FAILED = []


def run(project, name, *args, marker="PASS", timeout=240):
    """跑一项；不过就记下来接着跑后面的，最后统一汇总（导入失败另说，后面没法跑）。"""
    target = project if project != ROOT else OUT
    log = target / (name + ".log")
    env = dict(os.environ, APPDATA=str(target / ".appdata"))
    try:
        with log.open("wb") as dest:
            result = subprocess.run([ENGINE, "--headless", "--path", project, *args], env=env, stdout=dest,
                                    stderr=subprocess.STDOUT, timeout=timeout)   # 机器忙时 arrange_real 这类整局检查要一分多钟
        code = result.returncode
    except subprocess.TimeoutExpired:
        code = "超时"
    trace = log.read_text(encoding="utf8", errors="replace")
    if code or "ERROR" in trace or marker not in trace:
        print(trace[-3200:])
        print(f"{name} 未通过（退出码 {code}），见 {log}", flush=True)
        if not marker:
            raise RuntimeError(f"{name} 未通过，见 {log}")
        FAILED.append(name)
        return
    print(name, "导入完成" if not marker else trace.strip().splitlines()[-1], flush=True)


def main():
    OUT.mkdir(exist_ok=True)
    project = prepare() if "--prepare" in sys.argv or "--live" in sys.argv else ROOT
    print(project, flush=True)
    if "--prepare" in sys.argv:
        return
    tests = [("smoke", []), ("smoke", ["--large"]), ("inputs", []), ("stories", []), ("materials", []), ("sight", []), ("news", []), ("wordbook_check", []), ("round3", []), ("day3", []), ("day3_fixes", []), ("playtest4", []), ("playtest5", [])]
    # 打包前算好的图上数据跟图对得上（换了图没重跑 tools/art/derive_art.gd 就过不了）
    run(ROOT, "derived", "-s", "res://tests/shell/derived_check.gd", marker="DERIVED_PASS")
    if "--live" in sys.argv:
        tests.append(("live", ["1", "4"]))
        tests.append(("four_lines", []))
        tests.append(("choice_marks_check", []))
        tests.append(("side_card_check", []))
        tests.append(("outcome_say_check", []))
        tests.append(("news_real", []))
        tests.append(("arrange_real", []))
        proof = OUT / "check-main"
        proof.mkdir(exist_ok=True)
        run(project, "main-flow", "--max-fps", "120", "--quit-after", "8000",
            "-s", "res://tests/view/screens/main_flow.gd", "--", "--windowed", "--proof", proof.as_posix(),
            "--data", (proof / "saves").as_posix())
        for extra in [[], ["--large"]]:
            run(project, "real" + ("-large" if extra else ""), "--fixed-fps", "60", "--quit-after", "2000",
                "-s", "res://tests/view/screens/smoke.gd", "--", "--real", *extra)
    for test, args in tests:
        run(project, test + ("-large" if "--large" in args else ""),
            "--fixed-fps", "60", "--quit-after", "20000", "-s", f"res://tests/view/screens/{test}.gd",
            "--", *args)
    if FAILED:
        print(f"没过 {len(FAILED)} 项：{'、'.join(FAILED)}", flush=True)
        sys.exit(1)
    print("全部通过", flush=True)


if __name__ == "__main__":
    main()
