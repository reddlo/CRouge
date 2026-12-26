"""从提手的图做应用图标：只取剪影（不是纸白的像素全涂墨色），放在纸色底上，出 icon.ico（多尺寸）和 icon.png。

用法：py -3 tools/export/make_icon.py
"""
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SOURCE = ROOT / "art/style/characters/handle-idle.png"
INK = (24, 25, 38, 255)
PAPER = (255, 252, 243, 255)
SIZES = [16, 24, 32, 48, 64, 128, 256]


def silhouette(src: Path) -> Image.Image:
    with Image.open(src) as im:
        rgba = im.convert("RGBA")
    mask = Image.new("L", rgba.size, 0)
    px, out = rgba.load(), mask.load()
    for y in range(rgba.height):
        for x in range(rgba.width):
            r, g, b, a = px[x, y]
            if a > 128 and (r + g + b) < 600:  # 墨、紫、绿都算身体；纸白和透明不算
                out[x, y] = 255
    box = mask.getbbox()
    return mask.crop(box)


def compose(mask: Image.Image, size: int = 1024) -> Image.Image:
    icon = Image.new("RGBA", (size, size), PAPER)
    pad = size * 0.1
    scale = min((size - 2 * pad) / mask.width, (size - 2 * pad) / mask.height)
    fitted = mask.resize((round(mask.width * scale), round(mask.height * scale)), Image.Resampling.LANCZOS)
    ink = Image.new("RGBA", fitted.size, INK)
    icon.paste(ink, ((size - fitted.width) // 2, (size - fitted.height) // 2), fitted)
    return icon


def main() -> None:
    icon = compose(silhouette(SOURCE))
    icon.resize((256, 256), Image.Resampling.LANCZOS).save(HERE / "icon.png")
    icon.save(HERE / "icon.ico", sizes=[(s, s) for s in SIZES])
    print("icon.ico", (HERE / "icon.ico").stat().st_size, "bytes")


if __name__ == "__main__":
    main()
