"""应用图标（统筹 12-28 定稿「甲」）：art/src/world/v3/icon-甲.svg 是大图，icon-甲-32.svg、icon-甲-16.svg 是小尺寸专画的简化版。
256、128、64、48 用大图，32、24 用 32 版，16 用 16 版。一次出齐四处：

    tools/export/icon.png、icon.ico        打包用的那一份（256 的 PNG、全套 ICO）
    assets/promo/handle.ico                exe 自带的图标（export_presets 的 application/icon）
    assets/icon/handle-window.ico          窗口左上角和任务栏（16 到 64 五档，src/shell/main.gd 读）
    assets/icon/handle-512.png             没有 ICO 时的窗口图标

    PYTHONPATH=art/src/items/.scratch/lib py -3 tools/export/make_icon.py
"""
from io import BytesIO
from pathlib import Path

import resvg_py
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SRC = ROOT / "art/src/world/v3"
BIG = SRC / "icon-甲.svg"
MID = SRC / "icon-甲-32.svg"
SMALL = SRC / "icon-甲-16.svg"
ALL = [16, 24, 32, 48, 64, 128, 256]
WINDOW = [16, 24, 32, 48, 64]


def source(size: int) -> Path:
    if size <= 16:
        return SMALL
    if size <= 32:
        return MID
    return BIG


def render(svg: Path, size: int) -> Image.Image:
    data = resvg_py.svg_to_bytes(svg_string=svg.read_text(encoding="utf-8"), width=size, height=size, skip_system_fonts=True)
    im = Image.open(BytesIO(bytes(data))).convert("RGBA")
    if im.size != (size, size):
        im = im.resize((size, size), Image.Resampling.LANCZOS)
    return im


def save_ico(path: Path, sizes: list[int]) -> None:
    frames = [render(source(s), s) for s in sizes]
    frames[-1].save(path, format="ICO", sizes=[(s, s) for s in sizes], append_images=frames[:-1])
    with Image.open(path) as im:
        got = sorted(im.info.get("sizes", []))
    assert got == sorted((s, s) for s in sizes), (path, got)
    print(path.relative_to(ROOT), [s for s, _ in got])


def main() -> None:
    render(BIG, 256).save(HERE / "icon.png")
    save_ico(HERE / "icon.ico", ALL)
    save_ico(ROOT / "assets/promo/handle.ico", ALL)
    save_ico(ROOT / "assets/icon/handle-window.ico", WINDOW)
    render(BIG, 512).save(ROOT / "assets/icon/handle-512.png")
    print("assets/icon/handle-512.png")


if __name__ == "__main__":
    main()
