"""运行 python check.py [文件夹]。只读检查，任一错误返回 1。"""

import argparse
import itertools
import re
import statistics
import sys
from pathlib import Path
from xml.etree import ElementTree as ET

from fontTools.ttLib import TTFont
from PIL import Image, ImageChops
from press import (
    LAYERS,
    PALETTE,
    ROOT,
    WALL,
    B,
    K,
    P,
    R,
    make,
    poly,
    raster,
    silhouette,
)

FULL = ("egg", "bucket", "jar")
NAMES = ("thin", "thick", "solid", "heavy")
CARDS = (
    "冷板凳",
    "2 格 · 方 · 8 秒 · 厚",
    "接满：落方 82 → 正下方",
    "己方高着时，每秒：下一块 +13",
    "肚里：空着",
    "越没人理，越有话说。",
    "买下 6 块",
    "再看一眼 1 块",
    "走了",
)
ALLOWED_CUES = {
    "battle": (615, 140, 964, 575),
    "battle-count": (60, 607, 390, 930),
    "shop": (1490, 298, 1855, 462),
}


def expect(test, msg):
    if not test:
        raise ValueError(msg)


def mask(im):
    return im.getchannel("A").point(lambda x: 255 if x >= 128 else 0)


def area(im):
    return im.histogram()[255]


def iou(a, b):
    return area(ImageChops.darker(a, b)) / max(1, area(ImageChops.lighter(a, b)))


def layer_image(element):
    return raster(
        make(
            ET.tostring(element, encoding="unicode")
            .replace("ns0:", "")
            .replace("xmlns:ns0", "xmlns")
        )
    )


def metric(ink, inner):
    """每隔 1/128 个内腔周长采样，算到外壁的欧氏距离。凹痕等局部结构不作定级依据。"""
    path = ink.get("d")
    expect(
        path.endswith(inner)
        and ink.get("fill-rule") == "evenodd"
        and ink.get("fill") == K,
        "墨壁没有真实镂出纸腔",
    )
    outside = poly(path.split("Z", 1)[0] + "Z")
    cavity = poly(inner)
    expect(outside.buffer(0.2).contains(cavity), "内腔穿出壁外")
    data = [
        outside.boundary.distance(cavity.exterior.interpolate(j / 128, normalized=True))
        for j in range(128)
    ]
    return statistics.median(data), data


def validate_item(doc, img):
    expect(
        [n.get("id") for n in doc] == list(LAYERS), "层名、次序应为 " + ",".join(LAYERS)
    )
    expect(all(n.tag.endswith("}g") and len(n) > 0 for n in doc), "六层必须为非空 g")
    ns = "{http://www.inkscape.org/namespaces/inkscape}"
    expect(
        all(
            row.get(ns + "label") == row.get("id")
            and row.get(ns + "groupmode") == "layer"
            for row in doc
        ),
        "Inkscape 层名不对应",
    )
    pad, wet, ink, cuts, patch, dent = doc
    kind = doc.attrib["data-object"]
    grade = int(doc.attrib["data-tier"])
    expect(
        grade in range(4) and int(doc.get("data-width")) == WALL[grade],
        "档号或标称壁厚错误",
    )
    expect(int(doc.get("data-slots")) in (1, 2, 3), "占格无效")
    hx, hy = map(int, doc.get("data-hook").split())
    expect(
        0 < hx < 1024 and 0 < hy < 1024 and img.getpixel((hx, hy))[3] > 245,
        "吊点须压在实体上",
    )
    mx, my = map(int, doc.get("data-mouth").split())
    expect(0 < mx < 1024 and 0 < my < 1024, "接雨口坐标错误")
    expect(
        all(
            node.get("fill") != B
            for layer in (pad, ink, cuts, patch, dent)
            for node in layer.iter()
        ),
        "水蓝必须归 water 层",
    )
    white = pad.find(".//*[@data-cavity='paper']")
    expect(white is not None and white.get("fill") == P, "空腔没有固定纸白")
    cavity = white.get("d")
    expect(any(n.get("d") == cavity for n in wet.iter()), "水位没有匹配内腔裁切")
    expect(any(n.get("fill") == B for n in wet.iter()), "缺少水位")
    wall = ink.find(".//*[@data-wall='shell']")
    expect(wall is not None, "缺少可测量的承重壁")
    w, samples = metric(wall, cavity)
    expect(abs(w - WALL[grade]) < 1.1, f"壁厚中位数 {w:.2f} 与 {WALL[grade]} 不符")
    expect(sum(abs(d - w) <= 2.5 for d in samples) >= 82, "壁厚有效样点不足 82/128")
    knife = mask(layer_image(cuts))
    shell = mask(layer_image(wall))
    expect(
        area(knife) > 0 and area(ImageChops.darker(knife, shell)) == 0,
        "刀口越过承重壁或消失",
    )
    expect(1 <= len(cuts) <= 3, "同组超过三刀")
    for elem in cuts.iter():
        if elem.tag.endswith("}path"):
            expect(
                elem.get("data-knife") in ("8", "16", "32") and elem.get("fill") == P,
                "刀宽或颜色不合规",
            )
    drawing = mask(layer_image(ink))
    expect(area(ImageChops.subtract(knife, drawing)) == 0, "刀痕越出实墨面")
    return kind, grade, w


def verify(path, groups, roles, labels):
    s = path.read_text("utf8")
    root = ET.fromstring(s)
    kind = root.get("data-kind")
    single = kind in ("item", "character", "state", "block")
    key = path.stem
    expect(root.tag.endswith("}svg"), "源文件不是 SVG")
    if path.parent.name == "items" or any(n.get("id") in LAYERS for n in root):
        expect(kind == "item", "物品缺少 data-kind")
    ids = []
    for node in root.iter():
        tag = node.tag.rsplit("}", 1)[-1]
        expect(tag in ("svg", "g", "path", "defs", "clipPath"), f"不允许的图元 {tag}")
        expect(
            not any(
                v in node.attrib
                for v in ["style", "class", "filter", "stroke", "color", "href"]
            ),
            "样式或外部引用未展开",
        )
        if tag == "path" or node.get("fill"):
            expect(node.get("fill") in PALETTE, f"未知色 {node.get('fill')}")
        if node.get("fill") == R:
            expect(not single and key in (*ALLOWED_CUES, "sheet"), "常态禁用响橙")
        if node.get("aria-label"):
            labels.add(node.get("aria-label"))
        if node.get("id"):
            ids.append(node.get("id"))
        if single:
            expect("opacity" not in node.attrib, "单体禁止透明色叠印")
    expect(
        len(ids) == len(set(ids)) and set(re.findall(r"url\(#([^)]+)", s)) <= set(ids),
        "重复 ID 或悬空引用",
    )
    if key in ALLOWED_CUES:
        expect(R in s, "需要且只能有一个动作区域")
        # 用独立橙版执行像素位置检查，不允许其他区域混进橙色。
        reduced = re.sub(r'fill="(?!' + R + r'")[^"]+"', 'fill="none"', s)
        xy = raster(reduced).getbbox()
        x1, y1, x2, y2 = ALLOWED_CUES[key]
        expect(
            xy and x1 <= xy[0] and y1 <= xy[1] and x2 >= xy[2] and y2 >= xy[3],
            f"响橙越过动作范围 {xy}",
        )
    png = path.with_suffix(".png")
    expect(png.is_file(), "缺少对应 PNG")
    img = Image.open(png).convert("RGBA")
    expect(
        img.size == (int(root.get("width")), int(root.get("height"))), "画布尺寸不一致"
    )
    if single:
        expect(img.size == (1024, 1024), "单体必须是 1024 见方")
        left, top, right, bottom = img.getbbox()
        expect(
            min(left, 1024 - right, 1024 - bottom) >= 10, "左右或下边不足十像素透明边"
        )
        if root.get("data-object") == "dangling":
            expect(top == 0, "倒倒必须从画面上缘垂下")
        else:
            expect(top >= 10, "上边不足十像素透明边")
    if kind == "item":
        item, ix, measured = validate_item(root, img)
        group = groups.setdefault(item, {})
        expect(ix not in group, "同物档号重复")
        group[ix] = (measured, silhouette(img), mask(img))
        print(f"  {key:24s} {measured:6.2f} px")
    if kind == "character":
        roles.setdefault(root.get("data-object"), []).append(mask(img))
        if root.get("data-object") == "heap":
            expect(s.count("data-grain=") == 40, "一堆应有四十粒")
    if key in ("crossing", "yard", "battle", "battle-count", "shop", "specimen"):
        expect(img.size == (1920, 1080), "横图必须为 1920×1080")
    if key in ("crossing", "yard"):
        expect("M1038 606H1840V635H1038Z" in s, "封口板不在原位")
    if key == "shop":
        expect(
            set(CARDS) <= set(re.findall('aria-label="([^"]+)"', s)),
            "卡片或按钮文字缺失",
        )
    expect(img.tobytes() == raster(s).tobytes(), "PNG 与源文件重新渲染不一致")


def check(folder):
    files = sorted(folder.rglob("*.svg"))
    if not folder.is_dir() or not files:
        print("未找到 SVG 文件夹", folder)
        return 1
    errors = []
    groups = {}
    roles = {}
    labels = set()
    for path in files:
        try:
            verify(path, groups, roles, labels)
        except (
            ET.ParseError,
            OSError,
            LookupError,
            ValueError,
            TypeError,
            RuntimeError,
            AttributeError,
            OverflowError,
        ) as err:
            errors.append(f"{path.relative_to(folder)}  {err}")
    for png in folder.rglob("*.png"):
        if png.name != "silhouettes.png" and not png.with_suffix(".svg").is_file():
            errors.append(f"{png.name} 缺少 SVG")
    for name, variants in groups.items():
        ordered = sorted(variants)
        if name in FULL and ordered != [0, 1, 2, 3]:
            errors.append(f"{name} 应交齐四档")
        for i, j in itertools.pairwise(ordered):
            wa, _, ma = variants[i]
            wb, _, mb = variants[j]
            if wb - wa < 24 * (j - i) or iou(ma, mb) < 0.999:
                errors.append(f"{name} 档差或外轮廓不一致")

    def black(key):
        return next(iter(groups[key].values()))[1]

    pairs = [
        (iou(black(a), black(b)), a, b) for a, b in itertools.combinations(groups, 2)
    ]
    if pairs:
        print("异物最高 64px IoU  {:.3f}  {} / {}".format(*max(pairs)))
    for ratio, a, b in pairs:
        if ratio > 0.85:
            errors.append(f"{a} {b} 过似 {ratio:.3f}")
    for name, poses in roles.items():
        if len(poses) != 2:
            errors.append(f"{name} 应有两态")
            continue
        score = iou(*poses)
        print(f"{name:12s} 两态黑影 IoU {score:.4f}")
        if score > 0.8:
            errors.append(f"{name} 两态相似度过高")
    if (folder / "items").is_dir() and (folder / "ui").is_dir():
        for sub, n in [
            ("items", 24),
            ("blocks", 18),
            ("characters", 10),
            ("ui", 3),
            ("scenes", 2),
            ("font", 1),
        ]:
            if len(list((folder / sub).glob("*.svg"))) != n:
                errors.append(f"{sub} 应有 {n} 张源图")
        if len(groups) != 15:
            errors.append("预期有十五种物品，滚蛋两档占两个样位")
        for file in [
            "small.png",
            "sheet.png",
            "silhouettes.png",
            "font/CRougeCut.ttf",
            "font/OFL.txt",
            "font/build.py",
        ]:
            if not (folder / file).is_file():
                errors.append("缺少 " + file)
        if (folder / "font/CRougeCut.ttf").is_file():
            f = TTFont(folder / "font/CRougeCut.ttf")
            missing = set("".join(labels) + "0123456789") - set(
                map(chr, f.getBestCmap())
            )
            if missing:
                errors.append("字库缺少 " + "".join(sorted(missing)))
            if f["name"].getDebugName(1) != "CRougeCut":
                errors.append("字体没有改名")
        if (folder / "silhouettes.png").is_file():
            img = Image.open(folder / "silhouettes.png").convert("RGB")
            expected = Image.new("RGB", (480, 448), P)
            order = [
                "egg",
                "egg",
                "bench",
                "boat",
                "stone",
                "chest",
                "bottle",
                "persimmon",
                "grass",
                "bucket",
                "rooster",
                "doorstop",
                "ladle",
                "tap",
                "stall",
                "jar",
            ]
            for i, name in enumerate(order):
                if name not in groups:
                    continue
                x = 28 + 120 * (i % 4)
                y = 24 + 112 * (i // 4)
                expected.paste("#000000", (x, y, x + 64, y + 64), black(name))
            if img.size != expected.size or img.tobytes() != expected.tobytes():
                errors.append("64px 黑影与源件不一致")
    for err in errors:
        print("错误", err)
    print(f"{len(files)} 份 SVG，{len(errors)} 处问题")
    return int(bool(errors))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT)
    sys.exit(check(parser.parse_args().folder.resolve()))
