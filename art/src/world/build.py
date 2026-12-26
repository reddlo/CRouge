"""在仓库根目录运行 python -B art/src/world/build.py all 或 check。"""

import argparse
from itertools import combinations
import json
import re
from xml.etree import ElementTree as ET

from portraits import (CAST, MOODS, OUT, POSES, SHEET, SIZE, STYLE, design, entries,
                       manifest, overview, placement, proofs, save_pair)
import check
from PIL import Image, ImageChops
from press import raster, silhouette
import textures


def draw():
    for role, mood, _, src, _ in entries():
        svg = design(role, mood)
        if src.parent == POSES:
            save_pair(src, svg)
        elif src.read_text("utf8") != svg:
            raise ValueError(f"母版源图待核实 {src}")


def sheets():
    save_pair(SHEET, overview())
    proofs().save(SHEET.parent / "silhouettes.png")


def products(update):
    info = manifest()
    files = []
    for role, mood, i, source, dst in entries():
        pic = raster(source.read_text("utf8"), width=SIZE)
        check.expect(pic.size == (SIZE, SIZE), f"{source} 成品尺寸错误")
        info["poses"][role.key][mood] = placement(role, i, pic)
        if update:
            dst.parent.mkdir(parents=True, exist_ok=True)
            pic.save(dst)
        else:
            with Image.open(dst) as disk:
                check.expect(disk.mode == "RGBA" and disk.size == pic.size and
                             disk.tobytes() == pic.tobytes(), f"{dst} 与源图不一致")
        files.append(dst)
    meta = OUT / "meta.json"
    if update:
        meta.write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n",
                        encoding="utf8", newline="\n")
    else:
        check.expect(json.loads(meta.read_text("utf8")) == info, f"{meta} 与图不一致")
    return files


def compare(label, masks):
    for scale in (0, 1):
        value, first, second = max((check.iou(a[scale], b[scale]), i, j)
                                     for (i, a), (j, b) in combinations(masks.items(), 2))
        print(f"{label} {('原画布', '64px')[scale]} 最高 {value:.2%}  {first} / {second}")
        check.expect(value <= 0.8, f"{label} 黑影重合超过八成")


def check_knives(doc, source):
    marks = [n.get("data-knife") for n in doc.iter() if n.get("data-knife")]
    check.expect(len(marks) <= 3 and set(marks) <= {"8", "16", "32"}, f"{source} 刀痕错误")
    if not marks:
        return
    svg = source.read_text("utf8")
    cuts = re.sub("<path (?![^>]*data-knife)[^>]*>", "", svg)
    ink = re.sub("<path [^>]*data-knife[^>]*>", "", svg)
    over = ImageChops.subtract(check.mask(raster(cuts)), check.mask(raster(ink)))
    check.expect(not over.getbbox(), f"{source} 刀口越出轮廓")


def characters():
    roles, idles = {}, {}
    samples = {r.master: {} for r in CAST}
    for role, mood, _, source, _ in entries():
        doc = ET.parse(source).getroot()
        check.expect(doc.get("data-object") == role.master, f"{source} 人物不符")
        if mood in role.new:
            check.expect(doc.get("data-state") == mood, f"{source} 状态不符")
        with Image.open(source.with_suffix(".png")) as img:
            check.check_resident(doc, img, roles)
            alpha = roles[role.master][doc.get("data-state")]
            samples[role.master][mood] = (alpha, silhouette(img))
            if mood == "idle":
                idles[role.key] = samples[role.master][mood]
        check_knives(doc, source)
    for role in CAST:
        shots = roles[role.master]
        check.expect(set(shots) == check.POSES[role.master], f"{role.key} 未交齐姿态")
        compare(role.name, samples[role.master])
    compare("平常态混排", idles)


def structure():
    # 原脚本只有定型的两态。为新增状态登记名字，不改任何判据，也不改下次检查的母版。
    original = check.POSES
    extra = {r.master: original[r.master].union(r.new) for r in CAST}
    try:
        check.POSES = original | extra
        characters()
    finally:
        check.POSES = original


def validate():
    for folder in (STYLE / "characters", POSES, SHEET.parent):
        check.expect(check.check(folder) == 0, f"母版检查未通过 {folder}")
    check.expect(SHEET.with_suffix(".svg").read_text("utf8") == overview(), "总览已过期")
    with Image.open(SHEET.parent / "silhouettes.png") as sheet:
        check.expect(sheet.tobytes() == proofs().tobytes(), "黑影总览已过期")
    check.expect(len(CAST) == 5 and len(MOODS) == 5, "本批应为五位五态")
    expected = {src for _, _, _, src, _ in entries() if src.parent == POSES}
    check.expect(set(POSES.glob("*.svg")) == expected, "源图有遗漏或未登记的姿态")
    structure()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("all", "draw", "pack", "check"))
    parser.add_argument("--skip-engine", action="store_true", help="仅复核图片")
    args = parser.parse_args()
    if args.action in ("draw", "all"):
        draw()
    if args.action != "check":
        sheets()
    if args.action == "draw":
        return
    validate()
    update = args.action != "check"
    files = products(update)
    if not args.skip_engine:
        textures.verify(files, update)
    print(f"{len(files)} 张居民成品，{SIZE} × {SIZE}，朝向和支点已核对")


if __name__ == "__main__":
    main()
