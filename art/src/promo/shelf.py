"""将成品 PNG 放进同项目的其他构图里。缩到 462 宽，成品不裁、不盖测试字样。"""

from random import Random
from functools import lru_cache

from PIL import Image, ImageOps

from layout import HANG, STAMP, TOWER, artwork
from plates import HERE, K, OUT, press

PROOF = HERE / "proof"
SCENES = HERE.parent / "world/views"
WIDTH = 462
SCENERY = (
    ("banks/banfeng-late", 0.34), ("banks/fengkoujia", 0.32),
    ("banks/shuikou-late", 0.30), ("market/shaichang", 0.27),
    ("market/dangzhong-late", 0.37), ("finale/title", 0.43),
    ("finale/ending_flat", 0.29), ("finale/ending_tonight", 0.365),
    ("finale/ending_moved", 0.29), ("finale/ending_household", 0.30),
    ("finale/night8_eve", 0.2),
)


def artwork_name(view, w, h):
    return f"{view.name}-{w}x{h}"


@lru_cache(None)
def scene(name):
    svg = (SCENES / (name + ".svg")).read_text("utf8")
    if "aria-label" in svg:
        raise ValueError(name + " 含有文字，不用它做缩略图参照")
    return press.raster(svg, 1280).convert("RGB")


def references(seed, size, count=5):
    rng = Random(seed)
    tiles = rng.sample(SCENERY, count)
    return [ImageOps.fit(scene(n), size, Image.Resampling.LANCZOS, centering=(x, 0.49)) for n, x in tiles]


def display(tiles, where):
    w, h = tiles[0].size
    gutter = 10
    if w != WIDTH or any(pic.size != (w, h) for pic in tiles):
        raise ValueError(f"{where} 的缩略图大小不一")
    sheet = Image.new("RGB", ((w + gutter) * 3 + gutter, (h + gutter) * (len(tiles) // 3) + gutter), K)
    for i, im in enumerate(tiles):
        sheet.paste(im, (gutter + i % 3 * (w + gutter), gutter + i // 3 * (h + gutter)))
    PROOF.mkdir(parents=True, exist_ok=True)
    sheet.save(PROOF / (where + ".png"))


def compare():
    size = WIDTH, 260
    all_tiles = references("wood", size, 6)
    for slot, plan in ((1, HANG), (3, STAMP), (8, TOWER)):
        im = press.raster(artwork(plan, plan.w, plan.h), WIDTH).convert("RGB")
        all_tiles.insert(slot, im.resize(size, Image.Resampling.LANCZOS))
    display(all_tiles, "selection")


def mix(view, w, h):
    name = artwork_name(view, w, h)
    size = WIDTH, round(WIDTH * h / w)
    with Image.open(OUT / (name + ".png")) as png:
        thumb = png.convert("RGB").resize(size, Image.Resampling.LANCZOS)
    others = references(name, size)
    others.insert(Random(view.name).randrange(6), thumb)
    display(others, view.name)
