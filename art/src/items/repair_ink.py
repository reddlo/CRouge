"""只修交叠误挖的轮廓，保留现有源图、真孔、专用图层与编号。"""

import argparse
import re
from functools import lru_cache
from itertools import combinations

from parts import HERE
from PIL import ImageChops
import build
import pack
import press
import proofs
import sheets
import verify

# 只处理旧母版无标记的实件。承重壁、纸腔、刀痕、手工声明的非零路径不动。
PLAIN = re.compile(r'<path fill="(#[0-9a-fA-F]+)" fill-rule="evenodd" d="([^"]+)" />')


def regression():
    horizontal = "M10 40L90 40L90 60L10 60Z"
    vertical = "M40 10L60 10L60 90L40 90Z"
    reverse = "M40 90L60 90L60 10L40 10Z"
    ring = "M10 10L90 10L90 90L10 90ZM40 40L60 40L60 60L40 60Z"
    cases = ((horizontal + vertical, None, 255), (horizontal + reverse, None, 255),
             (horizontal + vertical, "evenodd", 0), (horizontal + reverse, "nonzero", 0),
             (ring, None, 0), (ring, "nonzero", 255), (ring + horizontal, None, 255))
    for path, rule, expected in cases:
        pic = press.raster(press.make(press.p(path, rule=rule), 100, 100))
        verify.require(pic.getpixel((50, 50))[3] == expected, path, "交点颜色或开孔不符")
    shell = press.p(ring, a='data-wall="shell"')
    verify.require('fill-rule="evenodd"' in shell and shell.count("<path") == 1, "墨壁", "承重壁拆散")
    print("同向、反向、嵌套、交叉穿孔、显式偶奇及壳壁回归通过")


@lru_cache(4096)
def needs_ink(d):
    """筛选相交的两件实物和单条曲线的自交。完全包含的孔继续用奇偶填充。"""
    paths = re.findall("M[^M]+", d)
    parts = [press.poly(part) for part in paths]
    if any(a.overlaps(b) or a.equals(b) for a, b in combinations(parts, 2)):
        return True
    for path in paths:
        pen = press.RecordingPen()
        press.parse_path(path, pen)
        pts = [row[-1] for _, row in pen.value if row]
        if not ("Q" in path or "C" in path) and press.Polygon(pts).is_valid:
            continue
        a = press.raster(press.make(press.p(path, rule="evenodd")), width=384)
        b = press.raster(press.make(press.p(path, rule="nonzero")), width=384)
        if ImageChops.difference(a.getchannel("A"), b.getchannel("A")).getextrema()[1] > 16:
            return True
    return False


def resurface(src):
    def fix(match):
        color, d = match.groups()
        return press.p(d, color).rstrip() if needs_ink(d) else match[0]
    return PLAIN.sub(fix, src)


def candidates():
    for file in sorted(HERE.glob("*-0.svg")):
        source = file.read_text("utf8")
        if resurface(source) != source:
            yield file.stem[:-2]


def repair(key):
    for tier in range(4):
        file = HERE / f"{key}-{tier}.svg"
        before = file.read_text("utf8")
        after = resurface(before)
        if before == after:
            raise ValueError(f"{key} 四档处理不同步")
        file.write_text(after, encoding="utf8", newline="\n")
        press.raster(after).save(file.with_suffix(".png"))
    pack.pack(key)
    verify.verify_key(key)


def groups():
    import build_b
    import build_c
    import huang_extra
    import importlib
    original = [obj.key for obj in build.ART]
    for i in range(0, len(original), 12):
        yield f"{i // 12 + 1:02}", original[i:i+12]
    for n in range(1, 8):
        name = f"a-{n:02}"
        yield name, [i.key for i in importlib.import_module(f"a{n:02}").ART]
    keys = [o.key for module in build_b.FAMILIES.values() for o in module.ART]
    batches = [keys[i:min(i + 12, 92)] for i in range(0, 92, 12)]
    batches.extend(keys[i:i+12] for i in range(92, len(keys), 12))
    for n, batch in enumerate(batches, 1):
        yield f"b-{n:02}", batch
    yield "a-extra", [obj.key for obj in huang_extra.ART]
    ids = [obj.key for obj in build_c.ART]
    for i in range(0, len(ids), 12):
        yield f"c-{i // 12 + 1:02}", ids[i:i+12]


def illustrations(keys):
    """按原登记顺序更新涉及的总览，缺少的本地校样从源图补齐。"""
    for name, batch in groups():
        if set(keys).intersection(batch):
            stems = [HERE / f"{k}-{n}" for k in batch for n in range(4)]
            build.parallel(proofs.preview, stems)
            sheets.write(batch, name)
    first = [obj.key for obj in build.ART]
    if set(first).intersection(keys):
        build.parallel(proofs.preview, [HERE / f"{key}-0" for key in first])
        sheets.blind(first).save(HERE / "sheets/silhouettes.png")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repair", action="store_true")
    args = parser.parse_args()
    regression()
    keys = list(candidates())
    print(len(keys), "件旧版实件待修", *keys)
    if args.repair and keys:
        build.parallel(repair, keys)
        illustrations(keys)
        print("已更新四档和成品", len(keys))


if __name__ == "__main__":
    main()
