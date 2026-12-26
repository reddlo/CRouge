"""只重刻给定物件，按三个来源原有的次序放置示范凹口。"""

import argparse
import importlib
import json
import math

from parts import HERE, ROOT
from PIL import Image
from press import P, make, raster, silhouette
import build
import build_b
import build_c
import carve
import engine
import huang_extra
import line_a
import pack
import proofs
import repair_ink
import sheets
import verify


def families():
    a = tuple(obj for i in range(1, 8) for obj in importlib.import_module(f"a{i:02}").ART)
    b = tuple(obj for module in build_b.FAMILIES.values() for obj in module.ART)
    return ((build.ART + a, build.ART + a), (b, build.ART + b), (build_c.ART, build_c.ART),
            (huang_extra.ART, build.ART + a + huang_extra.ART))


def draw(keys, rough=False):
    catalog = {r["id"]: r for f in (ROOT / "data/items").glob("*.json")
               for r in json.loads(f.read_text("utf-8-sig"))}
    done = set()
    for objects, order in families():
        selected = [i for i in objects if i.key in keys]
        for obj in selected:
            row = catalog[obj.key]
            verify.require((row["name"], row["cells"]) == (obj.label, obj.slots), obj.key, "登记不合")
            done.add(obj.key)
        proofs.order(order)
        build.parallel(rough_draw if rough else carve.draw, selected)
    if done != set(keys):
        raise ValueError(f"未登记 {set(keys) - done}")


def rough_draw(obj):
    from press import p
    data = obj.under + obj.solid + p(obj.shell) + obj.patch
    out = HERE / ".scratch" / f"{obj.key}.png"
    raster(make(data)).save(out)


def gallery(keys, target, rough=False):
    cols = min(4, len(keys))
    cell = 94 if rough else 235
    image = Image.new("RGB", (cell * cols, math.ceil(len(keys) / cols) * cell), P)
    for j, key in enumerate(keys):
        src = HERE / ".scratch" / f"{key}.png" if rough else HERE / f"{key}-0.png"
        with Image.open(src) as icon:
            cx, cy = j % cols * cell + cell // 2, j // cols * cell + cell // 2
            if rough:
                image.paste("#000000", (cx - 32, cy - 32, cx + 32, cy + 32), silhouette(icon))
            else:
                pic = icon.crop(icon.getbbox())
                pic.thumbnail((207, 207), Image.Resampling.LANCZOS)
                image.paste(pic, (cx - pic.width // 2, cy - pic.height // 2), pic)
    target.parent.mkdir(exist_ok=True, parents=True)
    image.save(target)


def validate(keys):
    proofs.inspect(keys)
    for key in keys:
        verify.fixed_layers(key)
    line_a.compare(keys, keys, False)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("task", choices=("rough", "draw", "check", "publish", "gallery", "blind"))
    cli.add_argument("name")
    cli.add_argument("keys", nargs="+")
    args = cli.parse_args()
    keys = args.keys
    if len(set(keys)) != len(keys):
        cli.error("物件编号重复")
    if args.task == "rough":
        draw(keys, True)
        gallery(keys, HERE / ".scratch" / (args.name + "-rough.png"), True)
        return
    if args.task in ("draw", "publish"):
        draw(keys)
    if args.task == "blind":
        keys = sheets.shuffled(keys)
        target = HERE / "sheets" / "second-a" / (args.name + ".png")
        print(args.name, *keys)
    else:
        target = HERE / ".scratch" / (args.name + ".png")
    build.parallel(proofs.preview, [HERE / f"{key}-0" for key in keys])
    gallery(keys, target)
    if args.task in ("draw", "gallery", "blind"):
        return
    validate(keys)
    if args.task == "publish":
        build.parallel(pack.pack, keys)
        repair_ink.illustrations(keys)
    engine.verify(keys)
    build.parallel(verify.verify_key, keys)
    line_a.compare(keys, keys, True)
    print("四档导出、遮罩、母版、导入通过", len(keys))


if __name__ == "__main__":
    main()
