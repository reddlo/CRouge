"""按批次出滚摞粘晃及桥件。例：py -3 -B art/src/items/line_a.py check a-01"""

import argparse
import importlib
import json
import re
from xml.etree import ElementTree as ET

from parts import HERE
from PIL import Image
from press import silhouette
from build import ART as FIRST, parallel
from carve import draw
from pack import OUT, pack
import check
import engine
import proofs
import sheets
import verify

FAMILIES = ("gun", "luo", "zhan", "huang", "bridge-items1")


def select_batch(name):
    if not re.fullmatch("a-[0-9]{2}", name) or name == "a-00":
        raise ValueError(f"批号错误 {name}")
    previous = list(FIRST)
    for n in range(1, int(name[2:]) + 1):
        batch = importlib.import_module(f"a{n:02}").ART
        previous.extend(batch)
    if not 1 <= len(batch) <= 12:
        raise ValueError(f"{name} 须为 1 到 12 件")
    if len({i.key for i in previous}) != len(previous):
        raise ValueError(f"{name} 存在与旧批重号的画稿")
    proofs.validate(batch, FAMILIES)
    proofs.order(previous)
    return batch, [i.key for i in previous]


def compare(keys, required, published):
    masks = {}
    for path in OUT.glob("*/0.png"):
        if not published and path.parent.name in keys:
            continue
        with Image.open(path) as im:
            masks[path.parent.name] = silhouette(im)
    if not published:
        for key in keys:
            with Image.open(HERE / f"{key}-0.png") as im:
                masks[key] = silhouette(im)
    missing = set(required) - masks.keys()
    if missing:
        raise ValueError(f"缺少旧批成品 {sorted(missing)}")
    pairs = [(check.iou(masks[a], masks[b]), a, b)
             for a in keys for b in masks if b not in keys or a < b]
    ratio, left, right = max(pairs)
    print("成品" if published else "校样", len(masks), "件，本批参与", len(pairs),
          f"对，64px 最高 IoU {ratio:.4f} {left} / {right}")
    for value, a, b in pairs:
        verify.require(value <= 0.85, f"{a} / {b}", f"剪影过似 {value:.4f}")


def review(keys, name):
    base = HERE / "sheets" / name
    proofs.inspect(keys, [base / "sheet"])
    if (base / "sheet.svg").read_text("utf8") != sheets.sheet(keys):
        raise ValueError(f"{name} 总览已过期")
    sheets.verify_blind(base, keys)


def audit(name, required):
    """只读核对本线清单、导入配置和跨线成品剪影，不重刻或重新导入。"""
    keys = required[len(FIRST):]
    for n in range(1, int(name[2:]) + 1):
        group = importlib.import_module(f"a{n:02}").ART
        proofs.validate(group, FAMILIES)
        base = HERE / "sheets" / f"a-{n:02}"
        for file in ("sheet.svg", "sheet.png", "silhouettes.png"):
            verify.require((base / file).is_file(), base, f"缺少 {file}")
        for obj in group:
            folder = OUT / obj.key
            meta = json.loads((folder / "meta.json").read_text("utf8"))
            verify.require(meta["cells"] == obj.slots and len(meta["belly"]) == 4,
                           obj.key, "成品格数或档数与登记不符")
            for tier in range(4):
                src = HERE / f"{obj.key}-{tier}.svg"
                attrs = ET.parse(src).getroot().attrib
                actual = tuple(attrs["data-" + k] for k in ("object", "name", "slots", "tier"))
                expected = (obj.key, obj.label, str(obj.slots), str(tier))
                verify.require(actual == expected, src, f"源图登记不符 {actual} / {expected}")
                for suffix in ("", "-belly", "-cuts"):
                    png = folder / f"{tier}{suffix}.png"
                    verify.require(png.is_file(), png, "贴图缺失")
                    config = png.with_suffix(".png.import").read_text("utf8")
                    path = f"res://assets/art/items/{obj.key}/{png.name}"
                    verify.require(path in config and "mipmaps/generate=true" in config,
                                   png, "贴图路径或多级贴图配置错误")
    compare(keys, required, True)
    print(len(keys), "件，", len(keys) * 4, "份源图，", len(keys) * 12, "对贴图与导入配置")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("task", choices=["draw", "proof", "pack", "check", "publish", "audit"])
    parser.add_argument("batch")
    parser.add_argument("ids", nargs="*", help="可选，仅重刻本批指定物品")
    args = parser.parse_args()
    batch, required = select_batch(args.batch)
    keys = [obj.key for obj in batch]
    if set(args.ids) - set(keys) or len(set(args.ids)) != len(args.ids):
        parser.error(f"本批没有指定物品或指定重复 {args.ids}")
    if args.ids and args.task not in ("draw", "publish", "proof"):
        parser.error("按编号重刻只用于 draw / proof / publish")
    if args.task == "audit":
        audit(args.batch, required)
        return
    if args.task in ("draw", "proof", "publish"):
        parallel(draw, [obj for obj in batch if not args.ids or obj.key in args.ids])
    if args.task != "pack":
        parallel(proofs.preview, [HERE / f"{key}-{i}" for key in keys for i in range(4)])
        if args.task != "check":
            sheets.write(keys, args.batch)
        if args.task == "draw":
            return
        review(keys, args.batch)
        compare(keys, required, False)
        if args.task == "proof":
            return
    if args.task in ("pack", "publish"):
        parallel(pack, keys)
    engine.verify(keys, args.task != "check")
    parallel(verify.verify_key, keys)
    compare(keys, required, True)
    print(args.batch, len(keys), "件四档，干底、刀痕、水腔、挂接点和导入均通过")


if __name__ == "__main__":
    main()
