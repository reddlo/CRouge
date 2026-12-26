"""从平常态提手抽出墨版。小号仅重排原扣耳，左扣闭合、右扣开口。"""

from functools import lru_cache
from random import Random
from xml.etree import ElementTree as ET

from PIL import Image, ImageDraw

from plates import K, OUT, P, STYLE, arch, box, press, scaled, xml
from audit import SRC, expect, master, pair
from shelf import PROOF, WIDTH, display

SIZES = (1024, 512, 256, 128, 64, 32, 16)
# 拱宽占比、拱心纵坐标、闭扣倍率和横移、开扣倍率与横纵移。位置是母版 1024 坐标。
OPTICS = {
    64: (0.858, 460, 1.035, 0, 1.054, -3, 5),
    32: (0.868, 462, 1.116, 6, 1.15, -8, 12),
    16: (0.857, 467, 1.35, 10, 1.34, -13, 32),
}
OTHERS = ("items/bench-thick", "items/boat-thin", "items/ladle-thin", "items/bucket-heavy",
          "items/tap-thin", "items/rooster-thick", "items/jar-heavy", "items/chest-thick",
          "characters/shallow-idle", "characters/wedge-idle", "characters/sealed-idle",
          "characters/heap-idle", "items/grass-thin", "items/bottle-thin")


def name(n):
    return f"handle-{n}"


def mark(n):
    root = ET.fromstring("<g>" + arch() + "</g>")
    span, cy, closed, lx, opened, rx, ry = OPTICS.get(n, (0.855, 458.5, 1, 0, 1, 0, 0))
    for part in root.iter():
        for child in list(part):
            if child.get("data-knife"):
                part.remove(child)
        if part.get("fill"):
            part.set("fill", K)
        lug = part.get("data-lug")
        if lug:
            ear = part[0]
            if lug == "open":
                ear.set("transform", f"translate({rx} {ry}) {ear.get('transform')} scale({opened})")
            else:
                ear.set("transform", f"translate({lx} 0) {ear.get('transform')} scale({closed})")
    paper = box(-1, -1, n + 2, n + 2, P)
    body = scaled(xml(root), n / 2, n / 2, n * span / 882, ax=484, ay=cy)
    return press.make(paper + body, n, n, 'data-kind="promo-icon"')


def profile(im):
    # 以纸墨之间的中间值二分。左下方有唯一一只封闭的孔，右扣的缺口和拱腹同外界相通。
    n = im.width
    ink = im.getchannel("R").point(lambda red: 255 if red < 140 else 0)
    left, top, right, bottom = ink.getbbox()
    expect(min(left, top, n - right, n - bottom) >= 1, "图标贴边")
    expect(0.81 * n <= right - left <= 0.93 * n, "提手占比错误")
    solid = ink.copy()
    start = next(row for row in range(top, bottom) if solid.getpixel((left, row)))
    ImageDraw.floodfill(solid, (left, start), 0)
    expect(solid.getbbox() is None, "墨版断开，提手或扣耳脱落")
    ImageDraw.floodfill(ink, (0, 0), 127)
    expect(ink.getpixel((n // 2, n // 2)) == 127, "拱腹堵住了")
    eye = ink.point(lambda p: 255 if p == 0 else 0)
    holes = eye.getbbox()
    expect(holes and holes[2] < n * 0.36 and holes[1] > n * 0.66, "左扣眼消失或右扣闭合")
    x, y, _, _ = holes
    ImageDraw.floodfill(eye, (x, next(j for j in range(y, n) if eye.getpixel((x, j)))), 0)
    expect(eye.getbbox() is None, "闭孔不止一个")
    for col in range(int(n * 0.73), int(n * 0.93)):
        rows = [j for j in range(int(n * 0.6), n) if ink.getpixel((col, j)) == 255]
        if any(b - a > 1 for a, b in zip(rows, rows[1:])):
            return right - left, bottom - top
    raise ValueError(f"{n} 的右钩不再回折")


def verify_icons():
    master([name(n) for n in SIZES], {})
    for n in SIZES:
        doc = ET.parse(SRC / (name(n) + ".svg")).getroot()
        expect({e.get("fill") for e in doc.iter() if e.get("fill")} == {K, P}, "图标只用纸墨")
        expect(not any(e.get("aria-label") or e.get("data-knife") for e in doc.iter()), "图标混入文字或刻痕")
        expect([e.get("data-lug") for e in doc.iter() if e.get("data-lug")] == ["closed", "open"], "扣耳不全")
        with Image.open(OUT / (name(n) + ".png")) as png:
            expect(png.size == (n, n) and png.getextrema()[3] == (255, 255), "图标尺寸或纸底不符")
            w, h = profile(png)
        print(f"{name(n)}  墨版 {w}×{h}  左孔闭、右钩开、拱腹通")


@lru_cache(None)
def other(key):
    with Image.open(STYLE / (key + ".png")) as png:
        alpha = png.convert("RGBA").getchannel("A")
    return alpha.crop(alpha.getbbox())


def tile(key, n):
    if key is None:
        with Image.open(OUT / (name(n) + ".png")) as png:
            return png.convert("RGB")
    alpha = other(key).copy()
    scale = round(n * 0.85)
    alpha.thumbnail((scale, scale), Image.Resampling.LANCZOS)
    paper = Image.new("RGB", (n, n), P)
    paper.paste(Image.new("RGB", alpha.size, K), ((n-alpha.width)//2, (n-alpha.height)//2), alpha)
    return paper


def compare_marks():
    # 每个规格独立与五个游戏内墨影混排。小于 462 的档位保留原格子，另附 1:1 横排。
    paper = Image.new("RGB", (942, 467), P)
    small = tile(None, 16)
    paper.paste(small.resize((384, 384), Image.Resampling.NEAREST), (0, 23))
    for n in SIZES:
        rng = Random(name(n))
        keys = rng.sample(OTHERS, 5)
        keys.insert(rng.randrange(6), None)
        controls = [tile(k, n) for k in keys]
        resample = Image.Resampling.NEAREST if n < WIDTH else Image.Resampling.LANCZOS
        display([im.resize((WIDTH, WIDTH), resample) for im in controls], name(n))
        if n <= 64:
            y = {64: 244, 32: 341, 16: 405}[n]
            for i, im in enumerate(controls):
                paper.paste(im, (430 + 85 * i - n // 2, y - n // 2))
    paper.paste(tile(None, 128), (582, 35))
    paper.paste(tile(None, 64), (748, 67))
    paper.paste(tile(None, 32), (844, 83))
    paper.paste(small, (908, 91))
    paper.save(PROOF / "native.png")


def icons():
    for n in SIZES:
        pair(name(n), mark(n))
    verify_icons()
    compare_marks()
