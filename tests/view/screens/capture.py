"""用外壳的独立桌面和焦点审计。Godot 子视口按真像素截图，可超过用户显示器分辨率。"""
import json
import os
from pathlib import Path
import shutil
import sys

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = HERE / ".visual-check"
sys.path.insert(0, str(ROOT / "tools/capture"))
from isolated_desktop import run_isolated, sandbox_env

ENGINE = Path(os.getenv("CROUGE_GODOT") or shutil.which("godot") or
              Path(ROOT.anchor) / "Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64.exe")


def capture(mode, pages):
    folder = OUT / mode
    folder.mkdir(exist_ok=True, parents=True)
    log = folder / "proof.log"
    project = ROOT
    main = "--main" in pages
    if main:
        pages.remove("--main")
    if main or any(page.startswith("real-") for page in pages):
        project = OUT / (OUT / "preview.txt").read_text(encoding="utf8").strip()
    args = [ENGINE, "--disable-vsync", "--fixed-fps", "60", "--audio-driver", "Dummy",
            "--borderless", "--resolution", "480x270", "--log-file", log, "--quit-after", "800",
            "-s", "res://tests/view/screens/smoke.gd", "--", "@" + str(folder), *pages]
    if main:
        args = args[:args.index("-s")] + ["-s", "res://tests/view/screens/main_flow.gd", "--", "--proof",
                                           folder.as_posix(), "--data", (folder / "saves").as_posix(), "--windowed"]
        if pages:
            args += ["--cases", ",".join(pages)]
    env, holder = sandbox_env(OUT)
    try:
        audit = run_isolated(project, args, env=env, timeout=60)
    finally:
        if holder:
            holder.cleanup()
    (folder / "run.json").write_text(json.dumps(audit, ensure_ascii=False, indent=1), encoding="utf8")
    print(mode, audit)
    trace = log.read_text(encoding="utf8")
    if "ERROR" in trace or "PASS" not in trace or audit["exit"] or audit["focus"]["stolen"]:
        raise RuntimeError(f"检查未完成，见 {log}")
    size = tuple(map(int, mode.split("-")[0].split("x")))
    files = list(folder.glob("*.png"))
    assert files and all((folder / (p+".png")).is_file() for p in pages)
    for path in files:
        with Image.open(path) as image:
            assert image.size == size, (path, image.size)
    print("通过", len(files), "张")


if __name__ == "__main__":
    capture(sys.argv[1], sys.argv[2:])
