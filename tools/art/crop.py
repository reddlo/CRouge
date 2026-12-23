"""按美术规范 4.4 裁切场景、头像和界面图。依赖 Pillow >= 9.1。

python tools/art/crop.py scene_campfire raw.png
python tools/art/crop.py portrait_vani raw.png --top 0
python tools/art/crop.py ui_panel_bg raw.png
"""

import argparse
import re
from pathlib import Path

from PIL import Image, ImageOps


ROOT = Path(__file__).resolve().parents[2] / "visual/assets/art"
# 原图尺寸、默认上裁像素、保留高度、成品尺寸
PRESETS = {
    "scenes": ((1536, 1024), 80, 864, (1920, 1080)),
    "portraits": ((1024, 1536), 64, 1280, (768, 960)),
    # 先取居中的等比例区域，再一次缩到目标大小。
    "ui_panel_bg": ((1024, 1536), 31, 1475, (750, 1080)),
    "ui_card_bg": ((1536, 1024), 279, 466, (660, 200)),
}
TRANSPARENT = {
    "ui_brush_divider": (660, 24),
    "ui_option_mark": (48, 48),
    **{f"icon_{name}": (128, 128) for name in ("coin", "weight", "knot", "pact")},
}


def cutout(image, asset_id):
    rgba = image.convert("RGBA")
    # 原图的透明区有稀疏的低 alpha 杂点，不能直接用它们确定笔触边界。
    alpha = rgba.getchannel("A").point(lambda a: 0 if a <= 16 else a)
    if not alpha.getbbox() or alpha.getextrema()[0] > 0:
        raise ValueError("需要带透明背景和非空主体的原图")
    rgba.putalpha(alpha)
    target = TRANSPARENT[asset_id]
    if asset_id == "ui_brush_divider":
        return rgba.crop(alpha.getbbox()).resize(target, Image.Resampling.LANCZOS)
    if asset_id == "ui_option_mark":
        rgba = rgba.crop(alpha.getbbox())
    return ImageOps.pad(rgba, target, method=Image.Resampling.LANCZOS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("asset_id")
    parser.add_argument("source", type=Path)
    parser.add_argument("--top", type=int, help="覆盖默认上裁像素数")
    args = parser.parse_args()
    if args.asset_id in TRANSPARENT or args.asset_id in ("ui_panel_bg", "ui_card_bg"):
        kind = "ui"
    elif args.asset_id == "title_bg" or re.fullmatch(r"scene_[a-z0-9_]+", args.asset_id):
        kind = "scenes"
    elif re.fullmatch(r"portrait_[a-z0-9_]+", args.asset_id):
        kind = "portraits"
    else:
        parser.error("未知素材 id")
    dest = ROOT / kind / (args.asset_id + ".png")
    if args.source.resolve() == dest.resolve():
        parser.error("原图与成品不能同路径")
    with Image.open(args.source) as image:
        if args.asset_id in TRANSPARENT:
            if args.top is not None:
                parser.error("透明素材不支持 --top")
            result = cutout(image, args.asset_id)
        else:
            size, default_top, height, target = PRESETS[args.asset_id if kind == "ui" else kind]
            top = default_top if args.top is None else args.top
            if not 0 <= top <= size[1] - height:
                parser.error("裁切区域超出原图")
            if image.size != size:
                parser.error(f"需要原图尺寸 {size}，实际为 {image.size}")
            if image.convert("RGBA").getchannel("A").getextrema()[0] != 255:
                parser.error("原图需完全不透明")
            crop = image.convert("RGB").crop((0, top, size[0], top + height))
            result = crop.resize(target, Image.Resampling.LANCZOS)
        dest.parent.mkdir(parents=True, exist_ok=True)
        result.save(dest)
    print(dest, result.size)


if __name__ == "__main__":
    main()
