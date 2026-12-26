"""python -B art/src/world/scenes.py market proof | publish | check。"""

import argparse
from importlib import import_module
import json
from math import ceil

from portraits import HERE, ROOT, save_pair
from PIL import Image
import check
from press import box, clip, localize, make, put, raster
from stage import CAPTIONS, NEAR, PAPER_HEX, SKY, info, layers, page
import textures

OUT = ROOT / "assets/art/scenes"
META = OUT / "meta.json"
VIEW = HERE / "views"
MODULES = {"market": "market_days", "banks": "banks", "finale": "finale"}


def sheet(group, scenes):
    # 左列天鼓着，右列天坠着。保留整张边界，避免裁出画面的母版路径串到邻格。
    shots = sorted(scenes, key=lambda s: (s.name, s.late)) if group != "finale" else scenes
    tile = 704 if group != "finale" else 608
    rows = ceil(len(shots) / 2)
    h = tile * 9 // 16
    cover = group == "finale"
    width, height = tile * 2 + 36, (h + 12) * rows + 12 + (h if cover else 0)
    parts = [box(0, 0, width, height)]
    for i, scene in enumerate(shots):
        svg = (VIEW / group / f"{scene.key}.svg").read_text("utf8")
        body = svg.split(">", 1)[1].rsplit("</svg>", 1)[0]
        body = localize(body, f"s{i}").replace("\n", "")
        cut = clip(body, "M0 0H1920V1080H0Z", f"sheet{i}")
        if cover and i == 0:
            parts.append(put(cut, 18, 12, tile * 2 / 1920))
        else:
            j = i + int(cover)
            parts.append(put(cut, 12 + j % 2 * (tile + 12),
                             12 + j // 2 * (h + 12) + (h if cover else 0), tile / 1920))
    return make("".join(parts), width, height)


def validate_view(group, scenes):
    folder = VIEW / group
    check.expect(check.check(folder) == 0, f"{folder} 母版检查失败")
    check.expect({p.stem for p in folder.glob("*.svg")} == {s.key for s in scenes},
                 f"{folder} 图与登记不符")
    for scene in scenes:
        src = folder / f"{scene.key}.png"
        x, y, w, h = scene.quiet
        with Image.open(src) as pic:
            check.expect(pic.size == (1920, 1080), f"{src} 预览尺寸错误")
            check.expect(x >= 0 and y >= 0 and x + w <= 1920 and y + h <= 1080,
                         f"{src} 对白区越界")
            quiet = pic.crop((x, y, x + w, y + h))
            check.expect(all(a == b for a, b in quiet.getextrema()), f"{src} 对白区有杂物")


def render(scene, src, update):
    files = []
    for key, svg in layers(src):
        suffix = "" if key == NEAR else "-" + key
        dst = OUT / (scene.key + suffix + ".png")
        if update:
            image = raster(svg, width=3840)
            image.save(dst)
        else:
            image = Image.open(dst)
        with image as pic:
            check.expect(pic.mode == "RGBA" and pic.size == (3840, 2160), f"{dst} 尺寸有误")
            box = pic.getbbox()
            check.expect(box and pic.getchannel("A").getextrema() == (0, 255), f"{dst} 透明层有误")
            if key == SKY:
                check.expect(box[1] == 0, f"{dst} 天必须接上沿")
            if key == NEAR:
                check.expect(all(pic.getpixel((x * 2, 1216))[3] == 255 for x in (1290, 1470, 1800)),
                             f"{dst} 平板缺失")
            x, y, w, h = [v * 2 for v in scene.quiet]
            check.expect(not pic.crop((x, y, x + w, y + h)).getbbox(), f"{dst} 挡住对白")
        files.append(dst)
    return files


def publish(group, scenes, update, skip_engine):
    OUT.mkdir(parents=True, exist_ok=True)
    meta = json.loads(META.read_text("utf8")) if META.exists() else {}
    header = dict(size=[3840, 2160], paper=PAPER_HEX, layer_order=["-sky", "-water", ""],
                  fixed_plank=[2076, 1212, 3680, 1212], captions=CAPTIONS)
    if update:
        meta.update(header)
    check.expect(all(meta[k] == v for k, v in header.items()), f"{META} 画布不匹配")
    table = meta.setdefault("scenes", {})
    files = []
    for scene in scenes:
        path = VIEW / group / (scene.key + ".svg")
        files += render(scene, path, update)
        if update:
            table[scene.key] = info(scene)
        check.expect(table[scene.key] == info(scene), f"{META} {scene.key} 标记错位")
    if not skip_engine:
        for i in range(0, len(files), 6):
            textures.verify(files[i:i + 6], update)
    if update:
        META.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n",
                        encoding="utf8", newline="\n")
    print(f"{group} 共 {len(scenes)} 幅，{len(files)} 张 4K，远板、分层、留白通过")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("group", choices=MODULES)
    parser.add_argument("action", choices=["proof", "publish", "check"])
    parser.add_argument("--skip-engine", action="store_true")
    args = parser.parse_args()
    group = args.group
    scenes = list(import_module(MODULES[group]).scenes())
    if len({s.key for s in scenes}) != len(scenes):
        raise ValueError("场景编号重复")
    if args.action == "proof":
        for scene in scenes:
            save_pair(VIEW / group / scene.key, page(scene))
        save_pair(HERE / f"sheets/{group}", sheet(group, scenes))
    validate_view(group, scenes)
    if args.action != "proof":
        publish(group, scenes, args.action == "publish", args.skip_engine)


if __name__ == "__main__":
    main()
