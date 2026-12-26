"""按类生成小图和总览。默认走数据、母版、48 像素去色与 Godot 无界面导入检查。"""

import argparse
import importlib
import itertools
import json
import math
import random
import shutil
from html import escape
from pathlib import Path
from tempfile import TemporaryDirectory

from pressmarks import HERE, ROOT, OUT, ITEMS
from press import P, box, localize, make, put, raster
from PIL import Image, ImageChops
import check
import engine


TYPES = ("families", "states", "dents", "flaws", "parts", "planks")
FAMILIES = ("gun", "luo", "zhan", "ding", "yi", "bie", "tao", "shao", "zan", "huang", "lao")
STATES = {"goo": "糊住", "lid": "盖住", "open": "敞开"}
COLS = {"families": 6, "states": 3, "dents": 6, "flaws": 7, "parts": 11, "planks": 12}
TMP = HERE / ".scratch"


def rows(group):
    if group == "states":
        return [{"id": k, "name": v} for k, v in STATES.items()]
    if group == "families":
        data = []
        for key in FAMILIES:
            path = ROOT / f"data/items/{key}.json"
            names = {i["fam"] for i in json.loads(path.read_text("utf-8-sig"))}
            if len(names) != 1:
                raise ValueError(f"{path} 族名不唯一 {names}")
            data.append({"id": key, "name": names.pop()})
        return data
    path = ROOT / f"data/systems/{group}.json"
    data = json.loads(path.read_text("utf-8-sig"))
    if group == "flaws":
        return [{**i, "id": str(i["n"])} for i in data]
    return data


def catalog(group):
    table = rows(group)
    keys = [row["id"] for row in table]
    if len(set(keys)) != len(table) or not all(k.isascii() and k.isalnum() for k in keys):
        raise ValueError(f"{group} 编号有误或重复")
    # 文件名避开 items/parts.py 等母版模块。
    art = importlib.import_module("mark_" + group).ART
    if set(keys) != set(art):
        raise ValueError(f"{group} 缺图 {set(keys) - set(art)}，退表 {set(art) - set(keys)}")
    for row in table:
        label, body = art[row["id"]]
        if label != row["name"] or not body:
            raise ValueError(f"{group} {row['id']} 画稿名 {label} / 数据名 {row['name']}")
    return table, art


def stamp(group, key, label, body):
    # 由矢量边界定心，一次落版。四周至少 8 像素留白，不把 48 像素小稿放大。
    bounds = raster(make(put(body, 192, 192, 4), 784, 784)).getbbox()
    if bounds is None or min(bounds) <= 0 or max(bounds) >= 784:
        raise ValueError(f"{group}/{key} 原稿为空或越出排版区")
    x, y, r, b = bounds
    z = 174 / max(r - x, b - y)
    placed = put(body, 96 + z * (192 - (x+r)/2), 96 + z * (192 - (y+b)/2), 4*z)
    attrs = f'data-kind="mark" data-group="{group}" data-object="{key}" data-name="{escape(label)}"'
    return make(placed, 192, 192, attrs)


def sheet(group, plates):
    cols = COLS[group]
    w, h = cols * 132, math.ceil(len(plates) / cols) * 132
    body = box(0, 0, w, h, P)
    for i, svg in enumerate(plates.values()):
        x, y = i % cols * 132 + 10, i // cols * 132 + 10
        drawing = localize(svg.split(">", 1)[1].split("</svg>")[0], "m"+str(i))
        body += put(drawing.replace("\n", ""), x, y, 112 / 192)
    return make(body, w, h)


def gray(image):
    bg = Image.new("RGBA", image.size, P)
    bg.alpha_composite(image)
    return bg.convert("L").resize((48, 48), Image.Resampling.LANCZOS)


def compose(group, pics, order):
    cols = COLS[group]
    review = Image.new("L", (cols * 72, math.ceil(len(pics)/cols) * 72), 252)
    for i, key in enumerate(order):
        review.paste(pics[key], (i % cols * 72 + 12, i // cols * 72 + 12))
    return review


def review_art(group, pics, target, update, preview):
    small = {k: gray(pic) for k, pic in pics.items()}
    shuffled = list(small)
    random.Random("刀版/" + group).shuffle(shuffled)
    compose(group, small, shuffled).save(TMP / f"{group}.png")
    print(group, "盲认顺序", *shuffled)
    target.parent.mkdir(exist_ok=True, parents=True)
    compare_or_save(target, compose(group, small, small), update)
    compare_ink(group, small, preview)
    if group == "planks":
        # 连主图也单独比较，防止同一图只换了木纹、切角或动作就过关。
        from mark_planks import ENGRAVINGS
        bare = {key: gray(raster(stamp(group, key, name, symbol)))
                for key, (name, symbol, _) in ENGRAVINGS.items()}
        compare_ink("去掉木底和动作的主刻口", bare, preview)


def compare_ink(group, small, preview):
    dark = {k: pic.point(lambda n: 255 if n < 157 else 0) for k, pic in small.items()}
    pairs = [(check.iou(dark[a], dark[b]), a, b) for a, b in itertools.combinations(dark, 2)]
    for ratio, a, b in sorted(pairs, reverse=True)[:4]:
        print(f"{group} 48 px 墨形交并比 {ratio:.3f} {a}/{b}")
    for key, pic in dark.items():
        if check.area(pic) < 132:
            raise ValueError(f"{group}/{key} 在灰度下太薄")
    if max(pairs)[0] > .85 and not preview:
        raise ValueError(f"{group} 同类图标过似 {max(pairs)}")


def compare_or_save(path, content, update):
    if isinstance(content, str):
        if update:
            path.write_text(content, encoding="utf8", newline="\n")
        elif path.read_text("utf8") != content:
            raise ValueError(f"{path} 未同步")
    elif update:
        content.save(path)
    else:
        with Image.open(path) as disk:
            if disk.size != content.size or disk.mode != content.mode or ImageChops.difference(
                    disk, content).getbbox(alpha_only=False):
                raise ValueError(f"{path} 未同步")


def publish(group, plates, target, update):
    source, folder = HERE / group, OUT / group
    for dest in (source, folder, target):
        dest.mkdir(parents=True, exist_ok=True)
    images = {}
    for key, svg in plates.items():
        pic = raster(svg)
        x, y, r, b = pic.getbbox()
        if pic.size != (192, 192) or min(x, y, 192-r, 192-b) < 7:
            raise ValueError(f"{group}/{key} 透明边不够")
        compare_or_save(source / f"{key}.svg", svg, update)
        compare_or_save(folder / f"{key}.png", pic, update)
        images[key] = pic
    for dest, ext in ((source, ".svg"), (folder, ".png")):
        if {f.stem for f in dest.glob("*"+ext)} != set(plates):
            raise ValueError(f"{dest} 内存在退表或遗漏文件")
    svg = sheet(group, plates)
    compare_or_save(target / "sheet.svg", svg, update)
    compare_or_save(target / "sheet.png", raster(svg), update)
    return images


def metadata(group, table, update):
    data = {"size": [192, 192], "order": [r["id"] for r in table],
            "names": {r["name"]: r["id"] for r in table}, "items": {}}
    for row in table:
        entry = {k: row[k] for k in ("name", "slot", "home", "n", "clause") if k in row}
        entry["file"] = row["id"] + ".png"
        data["items"][row["id"]] = entry
    if group == "states":
        data["names"].update({name[0]: key for key, name in STATES.items()})
    path = OUT / group / "meta.json"
    compare_or_save(path, json.dumps(data, ensure_ascii=False, indent=2) + "\n", update)
    index = {"size": [192, 192], "small": 48, "groups": {}}
    for g in TYPES:
        file = OUT / g / "meta.json"
        if file.exists():
            row = json.loads(file.read_text("utf8"))
            index["groups"][g] = {"meta": g+"/meta.json", "count": len(row["order"])}
    compare_or_save(OUT / "meta.json", json.dumps(index, ensure_ascii=False, indent=2) + "\n", update)


def inspect(group, target):
    with TemporaryDirectory(dir=TMP) as tmp:
        stage = Path(tmp)
        for src in (HERE / group).glob("*.svg"):
            shutil.copyfile(src, stage / src.name)
            shutil.copyfile(OUT / group / (src.stem+".png"), stage / (src.stem+".png"))
        for ext in ("svg", "png"):
            shutil.copyfile(target / ("sheet."+ext), stage / ("sheet."+ext))
        if check.check(stage):
            raise ValueError("母版检查失败")


def import_icons(group, keys, update):
    """物品线的同一套引擎 UID 和 mipmap 读回。独立临时工程，不碰主工程缓存。"""
    with TemporaryDirectory(dir=TMP) as tmp:
        stage = Path(tmp)
        (stage / "project.godot").write_text("config_version=5\n", encoding="utf8")
        shutil.copyfile(ITEMS / "textures.gd", stage / "textures.gd")
        files = []
        for key in keys:
            png = OUT / group / (key + ".png")
            relative = png.relative_to(ROOT)
            dest = stage / relative
            dest.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(png, dest)
            ref = "res://" + relative.as_posix()
            local, staged = png.with_suffix(".png.import"), dest.with_suffix(".png.import")
            staged.write_text(engine.seed(ref) if update else local.read_text("utf8"), encoding="utf8", newline="\n")
            files.append((ref, local, staged))
        (stage / "paths.txt").write_text("\n".join(t[0] for t in files), encoding="utf8", newline="\n")
        engine.run(stage, ["--import"])
        log = engine.run(stage, ["--script", "res://textures.gd"])
        if f"MIP_OK={len(files)}" not in log.splitlines():
            raise ValueError(log)
        for ref, local, staged in files:
            content = staged.read_text("utf8")
            if ref not in content or "mipmaps/generate=true" not in content:
                raise ValueError(f"{ref} 路径或多级贴图有误")
            compare_or_save(local, content, update)
        print("Godot 4.8 读回及多级贴图通过", len(files))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("group", nargs="+", choices=TYPES)
    flags = parser.add_mutually_exclusive_group()
    flags.add_argument("--preview", action="store_true", help="出图并检查母版，暂不进引擎")
    flags.add_argument("--verify", action="store_true", help="核查已出图的类别和引擎导入配置")
    args = parser.parse_args()
    TMP.mkdir(exist_ok=True)
    for group in args.group:
        table, art = catalog(group)
        target = HERE / "sheets" / group
        plates = {r["id"]: stamp(group, r["id"], *art[r["id"]]) for r in table}
        pics = publish(group, plates, target, not args.verify)
        review_art(group, pics, target / "silhouettes.png", not args.verify, args.preview)
        metadata(group, table, not args.verify)
        inspect(group, target)
        if not args.preview:
            import_icons(group, plates, not args.verify)


if __name__ == "__main__":
    main()
