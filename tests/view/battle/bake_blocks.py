"""把 12 张母版的可见区排成一版，保持方、圆、软、气各三种刻法。"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "art/style/blocks"
DST = ROOT / "assets/art/blocks/press.png"
CELL = 416


def bake():
    sheet = Image.new("RGBA", (CELL * 3, CELL * 4))
    for row, kind in enumerate(("square", "round", "soft", "air")):
        for col, variant in enumerate("sml"):
            path = SRC / f"{kind}-{variant}.png"
            with Image.open(path) as image:
                sprite = image.crop(image.getbbox())
            # 每个格子留出 8 px 透明边，防止缩小时串色。绘制时按各形的高宽比还原。
            sprite = sprite.resize((CELL-16, CELL-16), Image.Resampling.LANCZOS)
            sheet.alpha_composite(sprite, (col * CELL + 8, row * CELL + 8))
    DST.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(DST)


if __name__ == "__main__":
    bake()
