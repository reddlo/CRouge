"""总览左起薄厚实沉。盲认用另图，只给打乱后的 64 像素黑影。"""

import hashlib
import math

from parts import HERE, plate
from PIL import Image
from press import P, box, localize, make, place, raster, shade, silhouette


def sheet(keys):
    width, height = 1650, math.ceil(len(keys) / 2) * 247 + 36
    body = box(0, 0, width, height, P) + shade(box(0, 0, width, height), 0.065)
    for j, key in enumerate(keys):
        cx, cy = 32 + j % 2 * 817, 142 + j // 2 * 247
        for tier in range(4):
            stem = HERE / f"{key}-{tier}"
            svg = stem.with_suffix(".svg").read_text("utf8")
            part = localize(svg.split(">", 1)[1].rsplit("</svg>", 1)[0], f"i{j}t{tier}")
            with Image.open(stem.with_suffix(".png")) as pic:
                bb = pic.getbbox()
            body += place(part.replace("\n", ""), bb, cx + 99 + tier * 196, cy, 174, 213)
    return make(body, width, height)


def shuffled(keys):
    return sorted(keys, key=lambda k: hashlib.sha256(("雨|" + k).encode()).digest())


def blind(keys):
    cols = 4 if len(keys) <= 12 else 6
    out = Image.new("RGB", (cols * 112, math.ceil(len(keys) / cols) * 106), P)
    for j, key in enumerate(shuffled(keys)):
        x, y = j % cols * 112 + 24, j // cols * 106 + 21
        with Image.open(HERE / f"{key}-0.png") as pic:
            out.paste("#000000", (x, y, x + 64, y + 64), silhouette(pic))
    return out


def write(keys, num):
    folder = HERE / "sheets" / num
    folder.mkdir(exist_ok=True, parents=True)
    svg = sheet(keys)
    (folder / "sheet.svg").write_text(svg, encoding="utf8", newline="\n")
    raster(svg).save(folder / "sheet.png")
    blind(keys).save(folder / "silhouettes.png")
    print(num, "盲认顺序", *shuffled(keys))


def batches(keys):
    for i in range(0, len(keys), 12):
        write(keys[i:i+12], f"{i // 12 + 1:02}")
    blind(keys).save(HERE / "sheets/silhouettes.png")


def verify_blind(folder, keys):
    path = folder / "silhouettes.png"
    expected = blind(keys)
    with Image.open(path) as img:
        if img.mode != expected.mode or img.size != expected.size or img.tobytes() != expected.tobytes():
            raise ValueError(f"{path} 剪影与原件不符")


def verify(keys):
    base = HERE / "sheets"
    if (base / "parts.svg").read_text("utf8") != plate():
        raise ValueError("零件形状表已过期")
    for i in range(0, len(keys), 12):
        batch = keys[i:i+12]
        folder = base / f"{i // 12 + 1:02}"
        if (folder / "sheet.svg").read_text("utf8") != sheet(batch):
            raise ValueError(f"{folder} 总览与原件不符")
        verify_blind(folder, batch)
    verify_blind(base, keys)
    print("零件表、各批总览与全卷剪影通过")
