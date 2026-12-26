"""街坊的印版、盲看总览和黑影复核。python -B art/src/world/neighbors.py idle proof"""

import argparse
from xml.etree import ElementTree as ET

from portraits import (CAST, HERE, MOODS, OUT, SIZE, path_for, save_pair)
from cutout import entry, check_knives, compare
from PIL import Image
from press import K, P, box, localize, make, put, raster, shade, silhouette
import check
import dryers as dry
import riverside as bank
import traders as trade
import textures

PEOPLE = (
    ("晒两天", "shailiangtian", dry.laundry),
    ("一肚子", "yiduzi", dry.inflated),
    ("响得很", "xiangdehen", dry.resound),
    ("隔代", "gedai", dry.nested),
    ("撑着", "chengzhe", bank.hoarder),
    ("拿着呢", "nazhene", bank.bear),
    ("沾光", "zhanguang", bank.sticky),
    ("漏网", "louwang", bank.hammock),
    ("别晃", "biehuang", bank.settle),
    ("两片", "liangpian", bank.twins),
    ("挨个儿", "aigeer", trade.ledger),
    ("先押着", "xianyazhe", trade.pledged),
    ("过堂", "guotang", trade.conduit),
    ("没拆", "meichai", trade.parcelled),
    ("掂掂", "diandian", trade.weigh),
)
FOLDER = HERE / "villagers"
STILLS = {key: FOLDER / f"idle/{key}-idle.svg" for _, key, _ in PEOPLE}
MIX = [17, 4, 5, 11, 15, 13, 16, 1, 9, 14, 6, 8, 19, 3, 10, 12, 2, 0, 7, 18]


def plans(batch):
    if batch == "action":
        from gestures import MOVES
        check.expect(set(MOVES) == set(STILLS), "街坊名单对不上")
    for name, key, fn in PEOPLE:
        states = {"idle": fn} if batch == "idle" else MOVES[key]
        for mood, draw in states.items():
            src = FOLDER / batch / f"{key}-{mood}.svg"
            yield name, key, mood, draw(), src, OUT / key / (mood + ".png")


def all_idle():
    return STILLS | {r.key: path_for(r, "idle") for r in CAST}


def tile(paths, columns, side):
    rows = (len(paths) + columns - 1) // columns
    w, h = columns * side, rows * side
    plates = [box(0, 0, w, h, P), shade(box(0, 0, w, h, K), 0.058)]
    for i, src in enumerate(paths):
        body = src.read_text("utf8").split(">", 1)[1].rsplit("</svg>", 1)[0]
        body = localize(body, f"n{i}").replace("\n", "")
        plates.append(put(body, (i % columns + 0.04) * side, (i // columns + 0.04) * side,
                          side * 0.92 / 1024))
    return make("".join(plates), w, h)


def sheet(batch):
    if batch == "idle":
        src = list(all_idle().values())
        return tile([src[i] for i in MIX], 5, 316)
    panels = []
    for key in STILLS:
        panels.append(STILLS[key])
        for mood in ("eager", "upset"):
            panels.append(FOLDER / batch / f"{key}-{mood}.svg")
    return tile(panels, 9, 206)


def sample(src):
    with Image.open(src.with_suffix(".png")) as pic:
        return check.mask(pic), silhouette(pic)


def silhouette_sheet(images, columns):
    w, h = 176 * columns, 106 * ((len(images) + columns - 1) // columns)
    page = Image.new("RGB", (w, h), P)
    for i, src in enumerate(images):
        x, y = 176 * (i % columns), 106 * (i // columns)
        with Image.open(src.with_suffix(".png")) as pic:
            small = pic.resize((96, 96), Image.Resampling.LANCZOS)
            page.paste(small.convert("L"), (x + 4, y + 5), small.getchannel("A"))
            page.paste("#000000", (x + 107, y + 21, x + 171, y + 85), silhouette(pic))
    return page


def draw(batch, jobs):
    for _, key, mood, pose, src, _ in jobs:
        save_pair(src.with_suffix(""), pose.svg(key, mood))
    save_pair(HERE / ("sheets/neighbors" if batch == "idle" else "sheets/gestures"), sheet(batch))
    paths = ([list(all_idle().values())[i] for i in MIX] if batch == "idle"
             else [s for _, _, _, _, s, _ in jobs])
    silhouette_sheet(paths, 5 if batch == "idle" else 6).save(FOLDER / batch / "silhouettes.png")


def validate(batch, jobs):
    folder = FOLDER / batch
    check.expect(check.check(folder) == 0, f"{batch} 母版未过")
    check.expect(set(folder.glob("*.svg")) == {e[4] for e in jobs}, "街坊源图不齐")
    masks = {key: {"idle": sample(src)} for key, src in all_idle().items()}
    if batch == "idle":
        compare("二十位混排", {key: table["idle"] for key, table in masks.items()})
    for name, key, mood, pose, src, _ in jobs:
        doc = ET.parse(src).getroot()
        check.expect(doc.get("data-object") == key and doc.get("data-state") == mood,
                     f"{src} 对不上人或动作")
        check_knives(doc, src)
        if key in ("aigeer", "gedai"):
            attr, count = ("data-bill", 20) if key == "aigeer" else ("data-break", 3)
            check.expect([n.get(attr) for n in doc.iter() if n.get(attr)] ==
                         list(map(str, range(1, count + 1))), f"{src} 破绽计错")
        with Image.open(src.with_suffix(".png")) as pic:
            check.expect(pic.getpixel(tuple(round(k) for k in pose.pivot))[3] >= 128,
                         f"{name} {mood} 支点悬空 {pose.pivot}")
        if batch == "action":
            masks[key][mood] = sample(src)
    if batch == "action":
        for name, key, fn in PEOPLE:
            check.expect(set(masks[key]) == {"idle", "eager", "upset"}, f"{key} 三态未齐")
            compare(name, masks[key])


def export(jobs, update, skip_engine, states=MOODS):
    info = dict(size=[SIZE, SIZE], names={}, states=states, poses={})
    files = []
    for name, key, mood, pose, src, dst in jobs:
        img = raster(src.read_text("utf8"), width=SIZE) if update else Image.open(dst)
        with img as pic:
            check.expect(pic.size == (SIZE, SIZE) and pic.mode == "RGBA", f"{src} 尺寸或通道错误")
            info["names"][name] = key
            info["poses"].setdefault(key, {})[mood] = pose.data(pic, str(dst))
            if update:
                dst.parent.mkdir(parents=True, exist_ok=True)
                pic.save(dst)
        files.append(dst)
    if not skip_engine:
        for i in range(0, len(files), 15):
            textures.verify(files[i:i + 15], update)
    entry(info, update)
    print(f"{len(files)} 幅成品，{SIZE} 方，支点和朝向已核对")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("batch", choices=("idle", "action"))
    parser.add_argument("action", choices=("proof", "publish", "check"))
    parser.add_argument("--skip-engine", action="store_true")
    args = parser.parse_args()
    jobs = list(plans(args.batch))
    if args.action == "proof":
        draw(args.batch, jobs)
    validate(args.batch, jobs)
    if args.action != "proof":
        export(jobs, args.action == "publish", args.skip_engine)


if __name__ == "__main__":
    main()
