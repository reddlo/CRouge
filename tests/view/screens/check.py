"""一条命令验证界面。仅在测试目录导入，让各线源码保持原状。

--live 时分四组并行跑（各组自己的用户目录、截图目录和日志，互不共用），一组不过也接着跑完，最后汇总；每组报用时。
导入副本时先把开发目录里已经导入好的结果（.godot/imported，物品图除外）拷过去，引擎只补导入变了的。
"""
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = HERE / ".visual-check"
ENGINE = Path(os.getenv("CROUGE_GODOT") or shutil.which("godot") or
              Path(ROOT.anchor) / "Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe")
LOW = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0)
FOLDERS = ("src/view/screens", "src/view/common", "src/view/battle", "src/shell", "src/audio", "assets/audio",
           "src/run", "src/rules", "src/systems",
           "tests/fixtures/views", "assets/art/items", "assets/art/scenes", "assets/art/characters", "assets/art/fx", "assets/art/blocks", "assets/art/battle", "assets/art/ui",
           "assets/art/planks", "assets/art/marks", "assets/font", "art/style/characters", "art/style/items", "data")


def prepare():
    OUT.mkdir(exist_ok=True)
    project = Path(tempfile.mkdtemp(prefix="preview-", dir=OUT))
    for folder in FOLDERS:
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
    reused = reuse_imports(project)
    started = time.monotonic()
    run(project, "import", "--import", marker="", timeout=1200)   # 拷了现成的导入结果只补变了的；拷不到时整份导入，机器忙时四五分钟
    print(f"导入副本 {time.monotonic() - started:.0f} 秒（拷来现成的导入结果 {reused} 份）", flush=True)
    (OUT / "preview.txt").write_text(project.name, encoding="utf8")
    return project


def reuse_imports(project: Path) -> int:
    """开发目录导入过的结果按 .import 清单拷进副本（同一个 res:// 路径，文件名一样），连同 .md5，引擎看源文件没变就不重导。"""
    src = ROOT / ".godot/imported"
    if not src.is_dir():
        return 0
    dest = project / ".godot/imported"
    dest.mkdir(parents=True, exist_ok=True)
    n = 0
    for folder in FOLDERS:
        if folder in ("assets/art/items", "art/style/characters", "art/style/items"):
            continue
        for manifest in (project / folder).rglob("*.import"):
            text = manifest.read_text(encoding="utf8", errors="replace")
            for name in re.findall(r'"res://\.godot/imported/([^"]+)"', text):
                stem = re.match(r"(.*-[0-9a-f]{32})", name)
                for f in (src / name, *([src / (stem.group(1) + ".md5")] if stem else [])):
                    if f.exists() and not (dest / f.name).exists():
                        link_or_copy(f, dest / f.name)
                        n += 1
    return n


def link_or_copy(src: Path, dest: Path) -> None:
    """同一块盘上建硬链接（场景大图的导入结果一份十几兆，拷要一分多钟）；建不了就拷。
    源文件没变引擎不会重写它；真重导也是同一份源图导出同样的结果。"""
    try:
        os.link(src, dest)
    except OSError:
        shutil.copy2(src, dest)


FAILED = []
_lock = threading.Lock()


def run(project, name, *args, marker="PASS", timeout=240, appdata=".appdata"):
    """跑一项；不过就记下来接着跑后面的，最后统一汇总（导入失败另说，后面没法跑）。"""
    target = project if project != ROOT else OUT
    log = target / (name + ".log")
    env = dict(os.environ, APPDATA=str(target / appdata))
    started = time.monotonic()
    try:
        with log.open("wb") as dest:
            result = subprocess.run([ENGINE, "--headless", "--path", project, *args], env=env, stdout=dest,
                                    stderr=subprocess.STDOUT, timeout=timeout, creationflags=LOW)   # 机器忙时 arrange_real 这类整局检查要一分多钟
        code = result.returncode
    except subprocess.TimeoutExpired:
        code = "超时"
    spent = time.monotonic() - started
    trace = log.read_text(encoding="utf8", errors="replace")
    with _lock:
        if code or "ERROR" in trace or marker not in trace:
            print(trace[-3200:])
            print(f"{name} 未通过（退出码 {code}，{spent:.0f} 秒），见 {log}", flush=True)
            if not marker:
                raise RuntimeError(f"{name} 未通过，见 {log}")
            FAILED.append(name)
            return spent
        print(name, "导入完成" if not marker else trace.strip().splitlines()[-1], f"（{spent:.0f} 秒）", flush=True)
    return spent


def screen_test(test, args):
    """tests/view/screens 下的一项：(显示名, 引擎参数)。"""
    return (test + ("-large" if "--large" in args else ""),
            ["--fixed-fps", "60", "--quit-after", "20000", "-s", f"res://tests/view/screens/{test}.gd", "--", *args, "--data", (OUT/"saves"/test).as_posix()])


def live_groups(project):
    """四组，各组用时大致相当；截图目录、用户目录各组自己的。"""
    proof = OUT / "check-main"
    proof.mkdir(exist_ok=True)
    main_flow = []
    for suffix in ("", "-large"):
        # main_flow.gd 按证明目录的 -large 后缀开大字号，两档各用自己的存档。
        folder = proof.with_name(proof.name + suffix)
        folder.mkdir(exist_ok=True)
        main_flow.append(("main-flow" + suffix, ["--max-fps", "120", "--quit-after", "8000", "-s",
                          "res://tests/view/screens/main_flow.gd", "--", "--windowed", "--proof",
                          folder.as_posix(), "--data", (folder / "saves").as_posix()]))
    real = [("real" + ("-large" if extra else ""), ["--fixed-fps", "60", "--quit-after", "2000",
             "-s", "res://tests/view/screens/smoke.gd", "--", "--real", *extra, "--data", (proof/("saves-large" if extra else "saves-normal")).as_posix()]) for extra in ([], ["--large"])]
    s = screen_test
    return {
        # 量过的单项用时（四组同跑时）：arrange_real 108、choice_marks_check 78、four_lines 63、live 47，其余都在 25 秒以内
        "甲": [s("arrange_real", []), s("sight", []), s("news_real", []), s("playtest4", [])],
        "乙": [s("choice_marks_check", []), s("smoke", []), s("smoke", ["--large"]), s("inputs", [])],
        "丙": [s("four_lines", []), *main_flow, *real, s("live", ["1", "4"])],
        "丁": [s("side_card_check", []), s("outcome_say_check", []), s("stories", []), s("materials", []), s("news", []),
              s("wordbook_check", []), s("round3", []), s("day3", []), s("day3_fixes", []), s("playtest5", []), s("playtest7", [])],
    }


def run_group(project, label, items):
    started = time.monotonic()
    parts = []
    for name, args in items:
        parts.append(f"{name} {run(project, name, *args, appdata=f'.appdata-{label}'):.0f}")
    return label, time.monotonic() - started, parts


def main():
    OUT.mkdir(exist_ok=True)
    started = time.monotonic()
    if "--prepare" in sys.argv:
        print(prepare(), flush=True)
        return
    # 打包前算好的图上数据跟图对得上（换了图没重跑 tools/art/derive_art.gd 就过不了）。只读开发目录，跟准备副本同时跑
    derived = threading.Thread(target=run, args=(ROOT, "derived", "-s", "res://tests/shell/derived_check.gd"),
                               kwargs={"marker": "DERIVED_PASS"})
    derived.start()
    project = prepare() if "--live" in sys.argv else ROOT
    print(project, f"（准备好 {time.monotonic() - started:.0f} 秒）", flush=True)
    if "--live" in sys.argv:
        # 缓存命中时副本可能先准备好，等资源校验退出再开四组，避免同时起第五个 Godot。
        derived.join()
        groups = live_groups(project)
        with ThreadPoolExecutor(max_workers=len(groups)) as pool:
            done = list(pool.map(lambda g: run_group(project, g, groups[g]), groups))
        for label, spent, parts in done:
            print(f"{label}组 {spent:.0f} 秒：{'，'.join(parts)}", flush=True)
    else:
        tests = [("smoke", []), ("smoke", ["--large"]), ("inputs", []), ("stories", []), ("materials", []), ("sight", []), ("news", []),
                 ("wordbook_check", []), ("round3", []), ("day3", []), ("day3_fixes", []), ("playtest4", []), ("playtest5", []), ("playtest7", [])]
        for test, args in tests:
            name, engine_args = screen_test(test, args)
            run(project, name, *engine_args)
        derived.join()
    print(f"界面检查共 {time.monotonic() - started:.0f} 秒", flush=True)
    if FAILED:
        print(f"没过 {len(FAILED)} 项：{'、'.join(FAILED)}", flush=True)
        sys.exit(1)
    print("全部通过", flush=True)


if __name__ == "__main__":
    main()
