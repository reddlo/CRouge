"""按美术规范 4.4 裁切场景和头像。依赖 Pillow >= 9.1。

python tools/art/crop.py scene_campfire raw.png
python tools/art/crop.py portrait_vani raw.png --top 0
"""

import argparse
import re
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[2] / "visual/assets/art"
# 原图尺寸、默认上裁像素、保留高度、成品尺寸
PRESETS = {
    "scene": ((1536, 1024), 80, 864, (1920, 1080)),
    "portrait": ((1024, 1536), 64, 1280, (768, 960)),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("asset_id")
    parser.add_argument("source", type=Path)
    parser.add_argument("--top", type=int, help="覆盖默认上裁像素数")
    args = parser.parse_args()
    if not re.fullmatch(r"(scene|portrait)_[a-z0-9_]+", args.asset_id):
        parser.error("请使用 scene_ 或 portrait_ 开头的素材 id")
    kind = args.asset_id.split("_", 1)[0]
    size, default_top, height, target = PRESETS[kind]
    top = default_top if args.top is None else args.top
    if not 0 <= top <= size[1] - height:
        parser.error("裁切区域超出原图")
    dest = ROOT / (kind + "s") / (args.asset_id + ".png")
    if args.source.resolve() == dest.resolve():
        parser.error("原图与成品不能同路径")
    with Image.open(args.source) as image:
        if image.size != size:
            parser.error(f"需要原图尺寸 {size}，实际为 {image.size}")
        if image.convert("RGBA").getchannel("A").getextrema()[0] != 255:
            parser.error("场景和头像需完全不透明")
        crop = image.convert("RGB").crop((0, top, size[0], top + height))
        dest.parent.mkdir(parents=True, exist_ok=True)
        crop.resize(target, Image.Resampling.LANCZOS).save(dest)
    print(dest, target)


if __name__ == "__main__":
    main()
