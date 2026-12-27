"""小图标拼图：按 marks.json 每枚一行（底 + 一到三个部件），拼出分层 SVG 和 192 见方 PNG。

    py -3 -B art/src/marks/v3/compose.py check            只检查
    py -3 -B art/src/marks/v3/compose.py write            检查并把分层 SVG 和 192 PNG 出到 art/src/marks/v3/out/<组>/
    py -3 -B art/src/marks/v3/compose.py write --assets   底和部件全是正式稿时才放行，写进 assets/art/marks/<组>/（文件名不变）；有占位稿就报出来、不写
    py -3 -B art/src/marks/v3/compose.py sheets           拼四张总图到 art/src/marks/v3/sheets/

部件先找正式稿 art/src/marks/v3/parts/<名字>.svg（100 见方、中心原点，只要 <svg> 里面的图形），
没有就用 shapes.py 的占位形状。底同理：art/src/marks/v3/parts/base-<名字>.svg（100 见方、左上原点）。
每个部件先画一圈纸色描边再画本体，压在底上时自动留出空隙，不会黑连黑。

检查：只用墨、纸、两种垫色和水蓝；水蓝只出现在带水的部件里；部件不超过三个；不出框（留 4 像素）；
同组两两在 48 像素下比剪影和颜色，分不开的列出来。
依赖：Pillow、resvg-py（同 art/src/items 的安装行）。
"""

import itertools
import json
import re
import sys
from io import BytesIO
from pathlib import Path

import resvg_py
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(HERE))
from shapes import BASES, INK, PAD_A, PAD_B, PAPER, PARTS, SLOTS, WATER  # noqa: E402

SIZE = 192
GAP = 7          # 纸色空隙，100 单位里的描边宽（约 192 画布 6 像素的一半两侧各算）
WATER_PARTS = {"pour", "raincup", "bucket", "tide", "gauge", "sink", "spill"}
COLORS = {INK, PAPER, PAD_A, PAD_B, WATER}
SAME_IOU, SAME_COLOR = 0.90, 0.06   # 48 像素下剪影重合超过 0.90 且颜色差小于 0.06 算分不开
GROUP_DIR = {"planks": "planks", "parts": "parts", "dents": "dents", "flaws": "flaws"}


def part_svg(name):
    f = HERE / "parts" / f"{name}.svg"
    if f.exists():
        return re.sub(r"^.*?<svg[^>]*>|</svg>\s*$", "", f.read_text("utf8"), flags=re.S)
    return PARTS[name][0]


def base_svg(name, seg):
    f = HERE / "parts" / f"base-{name}.svg"
    if f.exists():
        return re.sub(r"^.*?<svg[^>]*>|</svg>\s*$", "", f.read_text("utf8"), flags=re.S)
    return BASES[name](seg)


def halo(body, width):
    """同一组形状，全部改成纸色并加纸色描边，垫在本体下面留出空隙。"""
    body = re.sub(r'(fill|stroke)="#[0-9A-Fa-f]{6}"', lambda m: f'{m.group(1)}="{PAPER}"', body)
    return f'<g stroke="{PAPER}" stroke-width="{width:.2f}" stroke-linejoin="round" fill="{PAPER}">{body}</g>'.replace(
        'fill="none"', f'fill="{PAPER}"')


def mark_svg(row):
    slots = SLOTS[row["base"]]
    layers = [f'<g id="base">{base_svg(row["base"], row.get("seg"))}</g>']
    for i, part in enumerate(row["parts"]):
        x, y, s = slots[part["slot"]]
        k = s / 100 * part.get("scale", 1.0)
        flip = " scale(-1 1)" if part.get("flip") else ""
        tr = f'translate({x} {y}) scale({k:.4f}){flip} rotate({part.get("rot", 0)})'
        body = part_svg(part["p"])
        layers.append(f'<g id="part{i + 1}-{part["p"]}" transform="{tr}">{halo(body, GAP / k)}{body}</g>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 100 100" '
            f'data-mark="{row["id"]}">' + "".join(layers) + "</svg>")


def raster(svg, size=SIZE):
    data = resvg_py.svg_to_bytes(svg_string=svg, width=size, height=size, skip_system_fonts=True)
    return Image.open(BytesIO(bytes(data))).convert("RGBA")


def problems(row, svg, pic):
    out = []
    if not 1 <= len(row["parts"]) <= 3:
        out.append(f"部件 {len(row['parts'])} 个，要一到三个")
    for c in set(re.findall(r'#[0-9A-Fa-f]{6}', svg)):
        if c.upper() not in {x.upper() for x in COLORS}:
            out.append(f"颜色 {c} 不在四色加水蓝里")
    if WATER.upper() in svg.upper() and not any(p["p"] in WATER_PARTS for p in row["parts"]):
        out.append("水蓝出现在不带水的部件里")
    for p in row["parts"]:
        if p["p"] not in PARTS and not (HERE / "parts" / f"{p['p']}.svg").exists():
            out.append(f"没有这个部件 {p['p']}")
    box = pic.getchannel("A").getbbox()
    if box and (box[0] < 4 or box[1] < 4 or box[2] > SIZE - 4 or box[3] > SIZE - 4):
        out.append(f"出框 {box}")
    return out


def small(pic, side=48):
    return pic.resize((side, side), Image.LANCZOS)


def ink(p):
    bg = Image.new("RGBA", p.size, (255, 255, 255, 255))
    lum = Image.alpha_composite(bg, p).convert("L")
    return lum.point(lambda v: 255 if v < 140 else 0)


def similar(a, b, base=None):
    # 只比深色笔画（墨和两种垫色），这才是 48 像素下认得出的部分；
    # 同组共用一个底，底上的笔画两枚都有，算进去只会把重合度抬高，所以扣掉光板底的笔画，比的是部件层
    ma, mb = ink(a), ink(b)
    if base is not None:
        keep = ImageChops.invert(ink(base))
        ma, mb = ImageChops.darker(ma, keep), ImageChops.darker(mb, keep)
    inter = ImageChops.darker(ma, mb).histogram()[255]
    union = ImageChops.lighter(ma, mb).histogram()[255]
    iou = inter / max(1, union)
    bg = Image.new("RGBA", a.size, (233, 230, 222, 255))
    ca = Image.alpha_composite(bg, a).convert("RGB")
    cb = Image.alpha_composite(bg, b).convert("RGB")
    diff = ImageChops.difference(ca, cb).convert("L")
    color = sum(i * n for i, n in enumerate(diff.histogram())) / (255 * a.size[0] * a.size[1])
    return iou, color


def load():
    return json.loads((HERE / "marks.json").read_text("utf8"))


def build(rows):
    out, bad = {}, 0
    for row in rows:
        svg = mark_svg(row)
        pic = raster(svg)
        out[row["id"]] = (row, svg, pic)
        p = problems(row, svg, pic)
        if p:
            bad += 1
            print("退回", row["group"], row["id"], row["name"], "；".join(p))
    clashes = []
    for g in GROUP_DIR:
        ids = [k for k, (r, _, _) in out.items() if r["group"] == g]
        smalls = {k: small(out[k][2]) for k in ids}
        bare = {}
        for k in ids:
            r = out[k][0]
            key = (r["base"], json.dumps(r.get("seg")))
            if key not in bare:
                bare[key] = small(raster(mark_svg({**r, "parts": []})))
        for a, b in itertools.combinations(ids, 2):
            ra, rb = out[a][0], out[b][0]
            same_base = (ra["base"], json.dumps(ra.get("seg"))) == (rb["base"], json.dumps(rb.get("seg")))
            base = bare[(ra["base"], json.dumps(ra.get("seg")))] if same_base else None
            iou, color = similar(smalls[a], smalls[b], base)
            if iou > SAME_IOU and color < SAME_COLOR:
                clashes.append((g, a, b, iou, color))
    for g, a, b, iou, color in clashes:
        print(f"分不开 {g} {a}（{out[a][0]['name']}）和 {b}（{out[b][0]['name']}）：剪影重合 {iou:.2f}，颜色差 {color:.3f}")
    print(f"{len(rows)} 枚，{bad} 枚有问题，同组分不开 {len(clashes)} 对")
    return out, bad, clashes


def placeholders(out):
    """还没有正式稿（art/src/marks/v3/parts/ 里没有）的底和部件。"""
    need = set()
    for row, _, _ in out.values():
        need.add(f"base-{row['base']}")
        need.update(p["p"] for p in row["parts"])
    return sorted(n for n in need if not (HERE / "parts" / f"{n}.svg").exists())


def write(out, assets=False):
    """拼好的 SVG 和 PNG 出到 art/src/marks/v3/out/；正式稿齐了，加 --assets 才写进 assets/art/marks。"""
    for g in GROUP_DIR:
        d = HERE / "out" / g
        d.mkdir(parents=True, exist_ok=True)
        for k, (row, svg, pic) in out.items():
            if row["group"] == g:
                (d / f"{k}.svg").write_text(svg, "utf8")
                pic.save(d / f"{k}.png")
    print("拼图写到", HERE / "out")
    if not assets:
        return
    missing = placeholders(out)
    if missing:
        raise SystemExit(f"还有 {len(missing)} 个底或部件是占位稿，不写进 assets：{'、'.join(missing)}")
    n = 0
    for g, d in GROUP_DIR.items():
        meta = json.loads((ROOT / f"assets/art/marks/{d}/meta.json").read_text("utf8"))
        for k, item in meta["items"].items():
            if k not in out:
                print("meta 里有、数据里没有：", d, k)
                continue
            row, svg, pic = out[k]
            pic.save(ROOT / f"assets/art/marks/{d}/{item['file']}")
            n += 1
    print("写入", n, "张")


def sheets(out):
    try:
        font = ImageFont.load_default(size=13)
    except TypeError:
        font = ImageFont.load_default()
    SHEETS = HERE / "sheets"
    SHEETS.mkdir(exist_ok=True)
    paths = []
    for g in GROUP_DIR:
        items = [(k, v) for k, v in out.items() if v[0]["group"] == g]
        cols, cell = 12, 150
        rows = -(-len(items) // cols)
        canvas = Image.new("RGBA", (cols * cell, rows * cell), (233, 230, 222, 255))
        draw = ImageDraw.Draw(canvas)
        for i, (k, (row, _, pic)) in enumerate(items):
            x, y = (i % cols) * cell, (i // cols) * cell
            big = pic.resize((96, 96), Image.LANCZOS)
            canvas.alpha_composite(big, (x + 4, y + 4))
            canvas.alpha_composite(small(pic), (x + 100, y + 4))
            canvas.alpha_composite(pic.resize((24, 24), Image.LANCZOS), (x + 112, y + 60))
            draw.text((x + 4, y + 104), k, fill=(24, 25, 38, 255), font=font)
        path = SHEETS / f"{g}.png"
        canvas.convert("RGB").save(path)
        paths.append(path)
    for p in paths:
        print("总图", p)


def main():
    action = sys.argv[1] if len(sys.argv) > 1 else "check"
    out, bad, clashes = build(load())
    if action == "write":
        write(out, assets="--assets" in sys.argv)
    if action in ("write", "sheets"):
        sheets(out)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
