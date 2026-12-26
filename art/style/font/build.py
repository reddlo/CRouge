"""从 Noto Sans SC 900 创建改名的静态标题子集。外轮廓斩角，长笔画侧面开口。"""

import itertools
import math
import os
import sys
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.basePen import BasePen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from shapely.geometry import LineString, Polygon
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
CHARS = """舀今归提手捎东西高一晚最后洒这两还差对方先就谁赢沉的那头滚蛋冷板凳一二三四五六七八九十〇零0123456789
压箱底落井石拖油瓶软柿子墙草半桶水铁公鸡门挡漏勺关不严龙烂摊大肚缸涨船
浅浅受挫平常倒垫堆封口歇停挂起飞塌散开售货我的架对面第天晚晒场当中
买下再看眼走了块声薄厚实方圆气形粘顶叠掉挤压入裂合接满正下己高着时每秒
下一肚里空越没人理有话说响沾雨钱剩格当前余加减刀痕小尺寸无关比较有与
日上架件图注原印带补位零件处其它底座重静绳换档色战斗数未售出主角常规
 +·：。，、→×%!?（）/-　""".replace("\n", "")


class Flat(BasePen):
    def __init__(self, gs):
        super().__init__(gs)
        self.loops = []

    def _moveTo(self, pt):
        self.pts = [pt]

    def _lineTo(self, pt):
        self.pts.append(pt)

    def _qCurveToOne(self, b, c):
        a = self.pts[-1]
        for j in range(1, 7):
            t = j / 6
            self.pts.append(
                tuple(
                    (1 - t) ** 2 * x + 2 * t * (1 - t) * y + t * t * z
                    for x, y, z in zip(a, b, c)
                )
            )

    def _closePath(self):
        if len(self.pts) > 2:
            self.loops.append(self.pts)


def bevel(loop):
    out = []
    for j, pt in enumerate(loop):
        a, b = loop[j - 1], loop[(j + 1) % len(loop)]
        l1, l2 = math.dist(pt, a), math.dist(pt, b)
        if (
            min(l1, l2) > 30
            and math.dist(a, b) ** 2 < l1 * l1 + l2 * l2 + 1.25 * l1 * l2
        ):
            for v, l, t in [(a, l1, 28), (b, l2, 17)]:
                u = min(t / l, 0.3)
                out.append(tuple(p * (1 - u) + q * u for p, q in zip(pt, v)))
        else:
            out.append(pt)
    return out


def carve(glyph, gs, seed):
    pen = Flat(gs)
    glyph.draw(pen)
    shapes = []
    holes = []
    for loop in pen.loops:
        if loop[0] == loop[-1]:
            loop.pop()
        if len(loop) < 3:
            continue
        shape = Polygon(bevel(loop))
        (holes if shape.exterior.is_ccw else shapes).append(shape.buffer(0))
    if not shapes and holes:
        shapes, holes = holes, []
    # 可变字体的笔画互相重叠：洞只属于包住它的最小那一笔，不能从别的笔画里减。
    own = [[] for _ in shapes]
    for hole in holes:
        around = [k for k, s in enumerate(shapes) if s.buffer(2).contains(hole)]
        if around:
            own[min(around, key=lambda k: shapes[k].area)].append(hole)
    shape = unary_union(
        [s.difference(unary_union(h)) if h else s for s, h in zip(shapes, own)]
    )

    def faces(s):
        if s.is_empty:
            return []
        return list(s.geoms) if hasattr(s, "geoms") else [s]

    opts = []
    for island in faces(shape):
        line = list(orient(island, sign=-1).exterior.coords)
        for a, b in itertools.pairwise(line):
            l = math.dist(a, b)
            if l < (14 if 48 <= seed <= 57 else 145):
                continue
            f = 0.25 + 0.19 * ((seed + len(opts)) % 3)
            x, y = (a[i] * (1 - f) + b[i] * f for i in (0, 1))
            ux, uy = (b[0] - a[0]) / l, (b[1] - a[1]) / l

            def local(h, k, x=x, y=y, ux=ux, uy=uy):
                return (x + ux * h + uy * k, y + uy * h - ux * k)

            if not shape.contains(LineString([local(0, 7), local(9, 78)])):
                continue
            # 够厚的笔画才刻深口；一般笔画只留浅口，小字号下才不会把一笔刻断。
            deep = shape.contains(LineString([local(0, 7), local(9, 128)]))
            q = 1.0 if deep else 0.52
            notch = Polygon(
                [
                    local(-42 * q, -8),
                    local(37 * q, -8),
                    local(15 * q, 26 * q),
                    local(31 * q, 59 * q),
                    local(-20 * q, 34 * q),
                ]
            )
            opts.append((l, x, y, notch))
    scored = sorted(opts, key=lambda o: -o[0])
    if scored:
        chosen = scored[seed % min(3, len(scored))]
        shape = shape.difference(chosen[-1])
        for alt in scored:
            if math.dist(chosen[1:3], alt[1:3]) > 408 and alt[0] > 210:
                shape = shape.difference(alt[-1])
                break
    writer = TTGlyphPen(None)
    for piece in faces(shape):
        if piece.area < 6:
            continue
        piece = orient(piece, sign=-1)
        for line in [piece.exterior, *piece.interiors]:
            coords = list(line.coords)
            writer.moveTo(coords[0])
            for pt in coords[1:-1]:
                writer.lineTo(pt)
            writer.closePath()
    return writer.glyph()


def generate():
    f = TTFont(os.environ.get("NOTO_SC", "C:/Windows/Fonts/NotoSansSC-VF.ttf"))
    gs = f.getGlyphSet(location={"wght": 900})
    cm = f.getBestCmap()
    cmap = {o: f"uni{o:04X}" for o in sorted(set(map(ord, CHARS)))}
    fb = FontBuilder(f["head"].unitsPerEm, isTTF=True)
    fb.setupGlyphOrder([".notdef"] + list(cmap.values()))
    fb.setupCharacterMap(cmap)
    glyphs = {}
    metrics = {}
    for cp, gn in [(0, ".notdef"), *cmap.items()]:
        gl = gs[cm[cp] if cp else ".notdef"]
        result = carve(gl, gs, cp)
        glyphs[gn] = result
        metrics[gn] = (
            round(gl.width),
            min((x for x, y in getattr(result, "coordinates", [])), default=0),
        )
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=1000, descent=-200)
    fb.setupNameTable(
        {
            "familyName": "CRougeCut",
            "styleName": "Black",
            "fullName": "CRougeCut Black",
            "uniqueFontIdentifier": "CRougeCut Black 1.0",
            "psName": "CRougeCut-Black",
            "version": "Version 1.000",
            "copyright": f["name"].getDebugName(0),
            "licenseDescription": f["name"].getDebugName(13),
            "licenseInfoURL": "https://openfontlicense.org/",
        }
    )
    fb.setupOS2(
        sTypoAscender=880,
        sTypoDescender=-120,
        usWinAscent=1000,
        usWinDescent=200,
        usWeightClass=900,
    )
    fb.setupPost()
    fb.font["head"].created = fb.font["head"].modified = 3881088000
    fb.font.recalcTimestamp = False
    fb.save(HERE / "CRougeCut.ttf")


def specimen():
    from press import K, P, V, box, export, p, tx

    b = box(0, 0, 1920, 1080, P)
    b += tx("沉的那头", 77, 331, 295, K, tracking=-16)
    b += p("M73 416L1848 394L1818 418L732 427L702 423L92 438Z", V)
    b += (
        tx("滚蛋", 86, 661, 186)
        + tx("冷板凳", 615, 661, 186)
        + tx("一二三", 1282, 661, 174)
    )
    b += box(0, 746, 1920, 334, K) + tx("0123456789", 94, 1001, 263, P, tracking=17)
    export("font/specimen", b, 1920, 1080)


if __name__ == "__main__":
    generate()
    specimen()
