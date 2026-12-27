"""盲认拼图：给一批编号，拼一张打乱顺序、只标数字的大图，答案另存，拿去给没见过的人认。

    py -3 -B art/src/items/v3/blind.py 批名 编号 [编号 ...] [--tier N] [--src 目录] [--seed N] [--black]

- 默认拼一级（--tier 0）；源图先找 <src>/<编号>-<N>.svg（默认 art/src/items/v3，SVG 草稿不用先打包），
  找不到再用 assets/art/items/<编号>/<N>.png。
- 每格一张大图（约 300 像素）加一张 64 像素的小图，格子左上角只有一个数字，没有名字、格数、类型。
- 打乱用 --seed（默认按批名算，同一批每次一样）。--black 额外出一张全涂黑的剪影版。
- 图在 art/src/items/v3/blind/<批名>/sheet.png（和 sheet-black.png），
  答案在 art/src/items/v3/blind-answers/<批名>.json（另一个目录，发图给读者时只发 blind/ 下的图）。
"""

import hashlib
import json
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(HERE))
import pack  # noqa: E402

BIG, SMALL, PAD = 300, 64, 28
BG = (233, 230, 222, 255)


def picture(key, tier, src):
    svg = src / f"{key}-{tier}.svg"
    if svg.exists():
        t = pack.Tier(svg)
        pic = t.render({"pad", "belly", "ink"})
    else:
        png = ROOT / f"assets/art/items/{key}/{tier}.png"
        if not png.exists():
            raise SystemExit(f"{key} 没有 {svg.name}，也没有打包好的 {png}")
        pic = Image.open(png).convert("RGBA")
    box = pic.getchannel("A").getbbox()
    return pic.crop(box)


def fit(pic, side):
    k = side / max(pic.size)
    return pic.resize((max(1, round(pic.width * k)), max(1, round(pic.height * k))), Image.LANCZOS)


def black(pic):
    out = Image.new("RGBA", pic.size, (24, 25, 38, 255))
    out.putalpha(pic.getchannel("A").point(lambda v: 255 if v >= 128 else 0))
    return out


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def sheet(pics, dark=False):
    cols = min(5, len(pics))
    rows = -(-len(pics) // cols)
    cell_w, cell_h = BIG + PAD * 2, BIG + SMALL + PAD * 3
    canvas = Image.new("RGBA", (cols * cell_w, rows * cell_h), BG)
    draw = ImageDraw.Draw(canvas)
    f = font(30)
    for i, pic in enumerate(pics):
        if dark:
            pic = black(pic)
        x, y = (i % cols) * cell_w, (i // cols) * cell_h
        draw.rectangle((x + 4, y + 4, x + cell_w - 4, y + cell_h - 4), outline=(24, 25, 38, 255), width=2)
        draw.text((x + 12, y + 8), str(i + 1), fill=(24, 25, 38, 255), font=f)
        big = fit(pic, BIG)
        canvas.alpha_composite(big, (x + PAD + (BIG - big.width) // 2, y + PAD + 10 + (BIG - big.height) // 2))
        small = fit(pic, SMALL)
        canvas.alpha_composite(small, (x + PAD + (BIG - small.width) // 2, y + PAD * 2 + BIG + (SMALL - small.height) // 2))
    return canvas.convert("RGB")


def main():
    args, opts, names = sys.argv[1:], {}, []
    valued = {"--tier", "--src", "--seed"}       # 这几个后面跟值，写成「--src 目录」或「--src=目录」都行
    i = 0
    while i < len(args):
        a = args[i]
        if a.startswith("--"):
            if "=" in a:
                k, v = a.split("=", 1)
            elif a in valued and i + 1 < len(args):
                k, v = a, args[i + 1]
                i += 1
            else:
                k, v = a, True
            opts[k] = v
        else:
            names.append(a)
        i += 1
    if len(names) < 2:
        raise SystemExit(__doc__)
    batch, keys = names[0], names[1:]
    tier = int(opts.get("--tier", 0))
    src = Path(opts["--src"]).resolve() if "--src" in opts else HERE
    seed = int(opts.get("--seed", int(hashlib.md5(batch.encode()).hexdigest()[:8], 16)))
    order = keys[:]
    random.Random(seed).shuffle(order)
    pics = [picture(k, tier, src) for k in order]
    out = HERE / "blind" / batch
    out.mkdir(parents=True, exist_ok=True)
    sheet(pics).save(out / "sheet.png")
    if "--black" in opts:
        sheet(pics, dark=True).save(out / "sheet-black.png")
    table = pack.cells_table()
    names_cn = {}
    for path in (ROOT / "data/items").glob("*.json"):
        for it in json.loads(path.read_text("utf8")):
            names_cn[it["id"]] = it["name"]
    answers = {str(i + 1): {"id": k, "name": names_cn.get(k, ""), "cells": table.get(k)} for i, k in enumerate(order)}
    ans = HERE / "blind-answers"
    ans.mkdir(exist_ok=True)
    (ans / f"{batch}.json").write_text(json.dumps({"tier": tier + 1, "seed": seed, "answers": answers},
                                                  ensure_ascii=False, indent=1), "utf8")
    print("图：", out / "sheet.png", "（发给读者）")
    print("答案：", ans / f"{batch}.json", "（不要发）")


if __name__ == "__main__":
    main()
