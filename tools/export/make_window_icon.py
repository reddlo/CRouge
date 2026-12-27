"""窗口和任务栏用的图标：只放 16、24、32、48、64 五档（都是简化画法），系统缩不到 256 那档的细节，任务栏不糊。
exe 自带的仍用 assets/promo/handle.ico 全套（资源管理器的大图标要 256）。

    py -3 tools/export/make_window_icon.py   →  assets/icon/handle-window.ico
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/promo"
OUT = ROOT / "assets/icon/handle-window.ico"


def frame(size: int) -> Image.Image:
    p = SRC / f"handle-{size}.png"
    if p.exists():
        return Image.open(p).convert("RGBA")
    return Image.open(SRC / "handle-32.png").convert("RGBA").resize((size, size), Image.Resampling.LANCZOS) \
        if size < 32 else Image.open(SRC / "handle-48.png").convert("RGBA").resize((size, size), Image.Resampling.LANCZOS)


def main() -> None:
    sizes = [16, 24, 32, 48, 64]
    frames = [frame(s) for s in sizes]
    frames[-1].save(OUT, format="ICO", sizes=[(s, s) for s in sizes], append_images=frames[:-1])
    with Image.open(OUT) as im:
        print(OUT, sorted(im.info.get("sizes", [])))


if __name__ == "__main__":
    main()
