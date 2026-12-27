"""从六层 SVG 烘出底版、刀版、肚子遮罩。默认只生成母版预览包。

py -3 -B src/view/common/pack_items.py
py -3 -B src/view/common/pack_items.py art/src/items --out assets/art/items

依赖与 art/style/check.py 一致。所有坐标均为成品像素，含透明边。
"""
import argparse
import json
import re
import sys
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[3]
STYLE = ROOT / "art/style"
sys.path.insert(0, str(STYLE))
from press import LAYERS, make, raster  # noqa: E402

PILOTS = {
    "egg": "gundan", "bench": "lengbandeng", "boat": "shuizhangchuan",
    "stone": "luojingshi", "chest": "yaxiangdi", "bottle": "tuoyouping",
    "persimmon": "ruanshizi", "grass": "qiangtoucao", "bucket": "bantongshui",
    "rooster": "tiegongji", "doorstop": "mendang", "ladle": "loushao",
    "tap": "guanbuyandelongtou", "stall": "lantanzi", "jar": "dadugang",
}
ET.register_namespace("", "http://www.w3.org/2000/svg")


def read_svg(file, pilot):
    svg = ET.parse(file).getroot()
    groups = {group.get("id"): group for group in svg if group.tag.endswith("}g")}
    if list(groups) != list(LAYERS):
        raise ValueError(f"{file}: 六层顺序应为 {LAYERS}")
    if pilot:
        key, tier = PILOTS[svg.get("data-object")], int(svg.get("data-tier"))
    else:
        match = re.fullmatch(r"([a-z0-9_]+)-([0-3])", file.stem)
        if not match or "data-open" not in svg.attrib:
            raise ValueError(f"{file}: 应为 <id>-<档>.svg，须带 data-open")
        key, tier = match[1], int(match[2])
    cells = int(svg.get("data-cells") or svg.get("data-slots") or 0)
    if cells not in (1, 2, 3):
        raise ValueError(f"{file}: 缺格数 data-cells 或 data-slots")
    view = [float(n) for n in svg.attrib["viewBox"].split()]
    if view[0:2] != [0, 0]:
        raise ValueError(f"{file}: viewBox 原点应为 0 0")
    return key, tier, cells, svg, groups, view[2:]


def planes(groups, view, file):
    def layer(*names):
        xml = "".join(ET.tostring(groups[k], encoding="unicode") for k in names)
        return raster(make(xml, *view))

    base = layer("pad", "ink", "patch")
    cuts = layer("cuts")
    cavity = groups["pad"].find(".//*[@data-cavity]")
    if cavity is None:
        cavity = groups["water"].find(".//{*}clipPath")
    if cavity is None:
        raise ValueError(f"{file}: pad 没有 data-cavity，water 也没有 clipPath")
    paths = list(cavity) if cavity.tag.endswith("clipPath") else [cavity]
    xml = "".join(ET.tostring(p, encoding="unicode") for p in paths)
    mask = raster(make(xml, *view)).getchannel("A")
    mask = ImageChops.subtract(mask, layer("ink", "patch").getchannel("A"))
    if not mask.getbbox() or not base.getbbox():
        raise ValueError(f"{file}: 肚子或底版为空")
    white = Image.new("RGBA", base.size, "white")
    white.putalpha(mask)
    return {"": base, "-cuts": cuts, "-belly": white}


def pack_one(file, pilot, output, catalog):
    key, tier, cells, svg, groups, view = read_svg(file, pilot)
    images = planes(groups, view, file)
    x0, y0, x1, y1 = images[""].getbbox()
    w = cells * 240 - 26
    center = view[0] / 2
    half = max(center - x0, x1 - center)
    scale = min((w - 4) / (2 * half), 432 / (y1 - y0))
    h = min(436, round((y1 - y0) * scale) + 4)
    offset = (w / 2 - center * scale, 2 - y0 * scale)
    path = output / key
    path.mkdir(exist_ok=True, parents=True)
    data = catalog.setdefault(key, {"cells": cells, "size": [w, h], "belly": {}})
    if data["size"] != [w, h] or str(tier) in data["belly"]:
        raise ValueError(f"{file}: 重复档位或外轮廓尺寸与其余档不一致")
    for name in ("hook", "mouth", "open"):
        values = svg.get("data-" + name, f"{center} {y1}")
        pos = list(map(float, values.replace(",", " ").split()))
        coord = [round(v * scale + d, 2) for v, d in zip(pos, offset, strict=True)]
        if data.setdefault(name, coord) != coord:
            raise ValueError(f"{file}: {name} 与其余档不一致")
    for suffix, src in images.items():
        resized = src.resize(tuple(round(v * scale) for v in src.size), Image.Resampling.LANCZOS)
        image = Image.new("RGBA", (w, h))
        image.alpha_composite(resized, tuple(round(v) for v in offset))
        if suffix == "-belly":
            box = image.getchannel("A").point(lambda a: 255 if a > 127 else 0).getbbox()
            data["belly"][str(tier)] = [box[1], box[3]]
            data.setdefault("center", {})[str(tier)] = [(box[0] + box[2]) / 2, (box[1] + box[3]) / 2]
        image.save(path / f"{tier}{suffix}.png")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, nargs="?", default=STYLE / "items")
    parser.add_argument("--out", type=Path, default=ROOT / ".scratch/pilot")   # 旧样张目录 assets/art/fx/pilot 12-27 删了
    args = parser.parse_args()
    files = sorted(args.source.glob("*.svg"))
    if not files:
        parser.error(f"{args.source}: 没有物品 SVG")
    catalog = {}
    for file in files:
        try:
            pack_one(file, args.source.resolve() == STYLE / "items", args.out, catalog)
        except Exception as exc:
            raise ValueError(f"{file}: {exc}") from exc
    for key, data in catalog.items():
        (args.out / key / "meta.json").write_text(
            json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf8", newline="\n")
    print(f"{len(catalog)} 件，{len(files)} 档，{len(files) * 3} 张图，输出至 {args.out}")


if __name__ == "__main__":
    main()
