"""用外壳的独立桌面和焦点审计。Godot 子视口按真像素截图，可超过用户显示器分辨率。"""
import json
import os
import re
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


def batch(folder, pages, index):
    log = folder / f"proof-{index:02}.log"
    project = ROOT
    main = "--main" in pages
    if main:
        pages.remove("--main")
    if main or any(page.startswith("real-") for page in pages):
        project = OUT / (OUT / "preview.txt").read_text(encoding="utf8").strip()
    args = [ENGINE, "--disable-vsync", "--fixed-fps", "60", "--audio-driver", "Dummy",
            "--borderless", "--resolution", "480x270", "--log-file", log, "--quit-after", "800",
            "-s", "res://tests/view/screens/smoke.gd", "--", "@" + str(folder), *pages, "--data", (folder/"saves").as_posix()]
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
    (folder / f"run-{index:02}.json").write_text(json.dumps(audit, ensure_ascii=False, indent=1), encoding="utf8")
    print(folder.name, index, audit, flush=True)
    trace = log.read_text(encoding="utf8")
    if "ERROR" in trace or "PASS" not in trace or audit["exit"] or audit["focus"]["stolen"]:
        raise RuntimeError(f"检查未完成，见 {log}")
    return audit, trace


def samples():
    text = (HERE / "samples.gd").read_text(encoding="utf8")
    groups = re.findall(r"const (?:REST|FIRST|EXTRA) := (\[.*?\])", text, flags=re.S)
    assert len(groups) == 3
    names = [key for group in groups for key in json.loads(group)]
    assert len(set(names)) == len(names)
    return names


def capture(mode, pages):
    folder = OUT / mode
    folder.mkdir(exist_ok=True, parents=True)
    main = "--main" in pages
    if not pages:
        pages = samples()
    batches = [pages.copy()] if main else [pages[i:i+32] for i in range(0, len(pages), 32)]
    audits, traces = zip(*(batch(folder, part, i) for i, part in enumerate(batches)))
    info = {"exit": max(a["exit"] for a in audits), "focus": {"stolen": any(a["focus"]["stolen"] for a in audits)},
            "batches": audits, "pages": pages}
    (folder / "run.json").write_text(json.dumps(info, ensure_ascii=False, indent=1), encoding="utf8")
    (folder / "proof.log").write_text("\n".join(traces), encoding="utf8")
    size = tuple(map(int, mode.split("-")[0].split("x")))
    files = list(folder.glob("*.png"))
    assert files and all((folder / (p+".png")).is_file() for p in pages if p != "--main")
    for path in files:
        with Image.open(path) as image:
            assert image.size == size, (path, image.size)
    print("通过", len(files), "张")


if __name__ == "__main__":
    capture(sys.argv[1], sys.argv[2:])
