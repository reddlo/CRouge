"""粗刻版公共笔刀、导出、排字与几何工具。"""

import itertools
import math
import os
import re
from functools import lru_cache
from html import escape
from io import BytesIO
from pathlib import Path

import resvg_py
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont
from PIL import Image
from shapely.geometry import Polygon

ROOT = Path(__file__).resolve().parent
K, P, B, R, U, V = "#181926", "#FFFCF3", "#60D6E6", "#FF722E", "#594469", "#748249"
PALETTE = (K, P, B, R, U, V)
WALL = (42, 68, 94, 120)
LAYERS = ("pad", "water", "ink", "cuts", "patch", "dent")


def n(v):
    return f"{v:.1f}".removesuffix(".0")


def xy(pt):
    return " ".join(map(n, pt))


def points(pts):
    return "M" + "L".join(map(xy, pts)) + "Z"


@lru_cache(None)
def poly(d):
    """单轮廓母形转平面。曲边按约 18 像素一段收刀。"""
    pen = RecordingPen()
    parse_path(d, pen)
    pts = []
    for op, v in pen.value:
        if op in ("moveTo", "lineTo"):
            pts.append(v[-1])
        elif op in ("curveTo", "qCurveTo"):
            c = (pts[-1],) + v
            steps = max(
                3, round(sum(math.dist(a, b) for a, b in itertools.pairwise(c)) / 18)
            )
            for i in range(1, steps + 1):
                u = i / steps
                row = c
                while len(row) > 1:
                    row = [
                        (x[0] * (1 - u) + y[0] * u, x[1] * (1 - u) + y[1] * u)
                        for x, y in itertools.pairwise(row)
                    ]
                pts.append(row[0])
    return Polygon(pts).buffer(0)


def outline(shape):
    if shape.is_empty:
        return ""
    if hasattr(shape, "geoms"):
        return "".join(outline(part) for part in shape.geoms)
    return points(shape.exterior.coords[:-1]) + "".join(
        points(h.coords[:-1]) for h in shape.interiors
    )


@lru_cache(4096)
def _ink_groups(d):
    """同一刀里的独立实件各印一次，套在实件里的轮廓才是孔。"""
    if d.count("M") < 2:
        return ((d, "nonzero"),)
    paths = re.findall(r"M[^M]+", d)
    surfaces = [poly(path) for path in paths]
    # 只拿近似多边形判定包容关系。输出仍用原始曲线，反向画的两根横木也能搭接。
    order = sorted(range(len(paths)), key=lambda i: -surfaces[i].area)
    groups = {}
    for i in order:
        owner = next((j for j in groups if surfaces[j].covers(surfaces[i])), i)
        if owner == i:
            groups[i] = [paths[i]]
        elif not surfaces[owner].equals(surfaces[i]):
            groups[owner].append(paths[i])
    return tuple(
        ("".join(groups[i]), "evenodd" if len(groups[i]) > 1 else "nonzero")
        for i in sorted(groups)
    )


def p(d, c=K, a="", *, rule=None):
    if not d:
        return ""
    # 承重壁由外壳和纸腔相减。带属性的整版保留单个标记，不能拆散或复制 id。
    if rule is None and a:
        rule = "evenodd"
    groups = ((d, rule),) if rule else _ink_groups(d)
    return "".join(f'<path fill="{c}" fill-rule="{fill}" d="{path}" {a}/>\n'
                   for path, fill in groups)


def g(body, t="", a=""):
    tr = f' transform="{t}"' if t else ""
    return f"<g{tr} {a}>\n{body}</g>\n"


def put(body, x, y, z=1, r=0):
    return g(body, f"translate({x:g} {y:g}) rotate({r:g}) scale({z:g})")


def box(x, y, w, h, c=K):
    return p(f"M{x} {y}h{w}v{h}h-{w}Z", c, rule="evenodd")


def beam(x, y, X, Y, w=12, c=K):
    theta = math.degrees(math.atan2(Y - y, X - x))
    return put(box(0, -w / 2, math.dist((x, y), (X, Y)), w, c), x, y, 1, theta)


def clip(body, d, key):
    return f'<defs><clipPath id="{key}">{p(d)}</clipPath></defs>' + g(
        body, a=f'clip-path="url(#{key})"'
    )


def shade(body, strength):
    return g(body, a=f'opacity="{strength}"')


def nick(x, y, deg, l, w=16, c=P, bend=0):
    assert w in (8, 16, 32)
    # 两端都回到形体中，刀腹只在距入刀点 42% 处达到标称宽度。
    d = f"M0 0L{n(l * 0.42)} {n(bend - w / 2)}L{n(l * 0.66)} {n(bend * 0.9 - w * 0.31)}L{l} 0L{n(l * 0.42)} {n(bend + w / 2)}Z"
    return put(p(d, c, f'data-knife="{w}"'), x, y, 1, deg)


def cuts(*strokes, c=P):
    return "".join(nick(*s, c=c) for s in strokes)


def water(d, line, key, wave=None):
    plane = box(-5, line, 1040, 1100, B) if wave is None else p(wave, B)
    return clip(plane, d, key)


def puddle(d, line, key):
    return p(d, P) + water(d, line, key)


def make(body, w=1024, h=1024, attrs=""):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" {attrs}>\n{body}</svg>'


def raster(s, width=None):
    return Image.open(
        BytesIO(
            resvg_py.svg_to_bytes(svg_string=s, width=width, skip_system_fonts=True)
        )
    ).convert("RGBA")


def export(name, body, w=1024, h=1024, attrs=""):
    s = make(body, w, h, attrs)
    dst = ROOT / name
    dst.with_suffix(".svg").write_text(s, encoding="utf8")
    pic = raster(s)
    pic.save(dst.with_suffix(".png"))
    return pic


def localize(body, prefix):
    # 拼版中只保留组，不把几十个物品的 Inkscape 顶层混入一张图。
    body = re.sub(r' inkscape:(groupmode|label)="[^"]+"', "", body)

    return re.sub(
        r'(id="|url\(#)([a-zA-Z0-9_-]+)', lambda m: m[1] + prefix + "_" + m[2], body
    )


def source(name, key):
    return localize(
        (ROOT / name)
        .with_suffix(".svg")
        .read_text(encoding="utf8")
        .split(">", 1)[1]
        .rsplit("</svg>", 1)[0],
        key,
    )


def silhouette(pic, size=64):
    a = pic.getchannel("A")
    a = a.crop(a.getbbox())
    z = size / max(a.size)
    a = a.resize(tuple(round(t * z) for t in a.size), Image.Resampling.LANCZOS)
    t = Image.new("L", (size, size), 0)
    t.paste(a, ((size - a.width) // 2, (size - a.height) // 2))
    return t.point(lambda x: 255 if x >= 128 else 0)


def place(body, bbox, cx, cy, w, h):
    l, t, r, b = bbox
    scale = min(w / (r - l), h / (b - t))
    return put(body, cx - scale * (r + l) / 2, cy - scale * (t + b) / 2, scale)


@lru_cache(None)
def face(weight):
    f = TTFont(
        ROOT / "font/CRougeCut.ttf"
        if weight == "cut"
        else os.environ.get("NOTO_SC", "C:/Windows/Fonts/NotoSansSC-VF.ttf")
    )
    return (
        f.getGlyphSet(location=None if weight == "cut" else {"wght": weight}),
        f.getBestCmap(),
        f["head"].unitsPerEm,
    )


@lru_cache(None)
def glyph(ch, weight):
    gs, cmap, em = face(weight)
    gl = gs[cmap[ord(ch)]]
    pen = SVGPathPen(gs)
    gl.draw(pen)
    return pen.getCommands(), gl.width, em


def tx(s, x, y, size, c=K, weight="cut", align="left", tracking=0):
    a = ""
    pos = 0
    for ch in s:
        d, w, em = glyph(ch, weight)
        z = size / em
        if d:
            a += g(p(d, c, rule="nonzero"), f"translate({pos:g} 0)")
        pos += w + tracking / z
    x -= {"left": 0, "center": 0.5, "right": 1}[align] * (pos * z - tracking)
    return g(
        a, f"translate({x:g} {y:g}) scale({z:g} {-z:g})", f'aria-label="{escape(s)}"'
    )
