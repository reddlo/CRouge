"""按美术规范 4.4 裁切场景、头像和对白底纹。依赖 Pillow >= 9.1。

python tools/art/crop.py scene_campfire raw.png
python tools/art/crop.py portrait_vani raw.png --top 0
python tools/art/crop.py ui_panel_bg raw.png
"""

import argparse
import re
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[2] / "visual/assets/art"
# 原图尺寸、默认上裁像素、保留高度、成品尺寸
PRESETS = {
    "scenes": ((1536, 1024), 80, 864, (1920, 1080)),
    "portraits": ((1024, 1536), 64, 1280, (768, 960)),
    # 先取居中的等比例区域，再一次缩到目标大小。
    "ui": ((1024, 1536), 31, 1475, (750, 1080)),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("asset_id")
    parser.add_argument("source", type=Path)
    parser.add_argument("--top", type=int, help="覆盖默认上裁像素数")
    args = parser.parse_args()
    if args.asset_id == "ui_panel_bg":
        kind = "ui"
    elif args.asset_id == "title_bg" or re.fullmatch(r"scene_[a-z0-9_]+", args.asset_id):
        kind = "scenes"
    elif re.fullmatch(r"portrait_[a-z0-9_]+", args.asset_id):
        kind = "portraits"
    else:
        parser.error("仅支持 scene_*、portrait_*、title_bg 和 ui_panel_bg")
    size, default_top, height, target = PRESETS[kind]
    top = default_top if args.top is None else args.top
    if not 0 <= top <= size[1] - height:
        parser.error("裁切区域超出原图")
    dest = ROOT / kind / (args.asset_id + ".png")
    if args.source.resolve() == dest.resolve():
        parser.error("原图与成品不能同路径")
    with Image.open(args.source) as image:
        if image.size != size:
            parser.error(f"需要原图尺寸 {size}，实际为 {image.size}")
        if image.convert("RGBA").getchannel("A").getextrema()[0] != 255:
            parser.error("原图需完全不透明")
        crop = image.convert("RGB").crop((0, top, size[0], top + height))
        dest.parent.mkdir(parents=True, exist_ok=True)
        crop.resize(target, Image.Resampling.LANCZOS).save(dest)
    print(dest, target)


if __name__ == "__main__":
    main()
