"""把白边外的纸和没画人物的同一帧相减。每个姿态另取一块边线，原像素放大两倍。"""
import json
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ART = HERE.parents[2] / "assets/art/characters"
META = json.loads((ART / "meta.json").read_text(encoding="utf8"))
OUT = HERE / ".visual-check"


def outline(who, pose, zoom):
    rect = META["poses"][who][pose]["bounds"]
    source = Image.open(ART / who / (pose + ".png")).convert("RGBA").getchannel("A").crop(rect)
    hangs = who == "daodao" and pose == "idle"
    k = min(791 / source.width, (561 if hangs else 517) / source.height)
    w, h = source.width * k, source.height * k
    x, y = min(715 - w * .5, 1011 - w), (557 if hangs else 613) - h
    area = (round(x * zoom), round(y * zoom), round(w * zoom), round(h * zoom))
    mask = Image.new("L", (1040 * zoom, 584 * zoom))
    mask.paste(source.resize(area[2:]).point(lambda v: 255 if v > 12 else 0), area[:2])
    inner = np.asarray(mask.filter(ImageFilter.BoxBlur(3 * zoom))) > 0
    outer = np.asarray(mask.filter(ImageFilter.BoxBlur(16 * zoom))) > 0
    return outer & ~inner


def compare(image, baseline, who, pose):
    zoom = image.width // 1920
    gap = outline(who, pose, zoom)
    view = np.asarray(image.crop((0, 0, 1040 * zoom, 584 * zoom)).convert("RGB"))
    valid = gap & (baseline == [242, 239, 231]).all(axis=-1)
    errors = valid & (baseline != view).any(axis=-1)
    ys, xs = np.nonzero(errors if errors.any() else valid)
    if not len(ys):
        raise ValueError(f"{who} {pose} 纸面没有覆盖样本")
    i = len(xs) // 4
    x, y = max(0, int(xs[i]) - 62), max(0, int(ys[i]) - 42)
    sample = image.crop((x, y, x + 124, y + 84)).resize((248, 168), Image.Resampling.NEAREST)
    return int(valid.sum()), int(errors.sum()), sample


def scan(mode):
    folder = OUT / mode
    empty = Image.open(folder / "edge-empty.png")
    zoom = empty.width // 1920
    baseline = np.asarray(empty.crop((0, 0, 1040 * zoom, 584 * zoom)).convert("RGB"))
    cases = [(who, pose) for who, rows in META["poses"].items() if who != "tishou" for pose in rows]
    panels = []
    errors = count = 0
    for i, (who, pose) in enumerate(cases):
        path = folder / f"edge-{who}-{pose}.png"
        with Image.open(path) as image:
            total, bad, tile = compare(image, baseline, who, pose)
        if bad:
            print(who, pose, bad, "处与纸色不同")
        errors += bad
        count += total
        if not i % 35:
            panels.append(Image.new("RGB", (5 * 250, 7 * 188), "#181926"))
        x, y = 250 * (i % 5), 188 * (i // 5 % 7)
        panels[-1].paste(tile, (x, y))
        ImageDraw.Draw(panels[-1]).text((x + 3, y + 168), f"{who} {pose}")
    for i, sheet in enumerate(panels):
        sheet.save(OUT / f"{mode}-proof-{i}.png")
    print(mode, len(cases), "个姿态", count, "个边缘外像素", errors, "处不同")
    return errors


if __name__ == "__main__":
    sys.exit(1 if sum(scan(m) for m in sys.argv[1:]) else 0)
