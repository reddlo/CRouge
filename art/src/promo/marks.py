"""提手八档成图、混排和任务栏明暗两底的原大检查。"""

from functools import lru_cache
from io import BytesIO
from random import Random
from xml.etree import ElementTree as ET

from PIL import Image, ImageColor, ImageDraw

from plates import B, K, OUT, P, STYLE, U, V
from audit import SRC, expect, master, pair
from shelf import PROOF, WIDTH, display
from badge import mark
from windows_ico import assemble, frames

SIZES = (1024, 512, 256, 128, 64, 48, 32, 16)
OTHERS = ("items/bench-thick", "items/boat-thin", "items/ladle-thin", "items/bucket-heavy",
          "items/tap-thin", "items/rooster-thick", "items/jar-heavy", "items/chest-thick",
          "characters/shallow-idle", "characters/wedge-idle", "characters/sealed-idle",
          "characters/heap-idle", "items/grass-thin", "items/bottle-thin")


def name(n):
    return f"handle-{n}"


def profile(im):
    # 绿通道可以分开缠布与水。左下方有唯一一只封闭的孔，右扣的缺口和拱腹同外界相通。
    n = im.width
    ink = im.getchannel("G").point(lambda green: 255 if green < 140 else 0)
    left, top, right, bottom = ink.getbbox()
    expect(min(left, top, n - right, n - bottom) >= 1, "图标贴边")
    expect(0.87 * n <= right - left <= 0.93 * n, "提手占比错误")
    if n < 64:
        weight = sum(255 - im.getpixel((x, n // 2))[0] for x in range(n)) / 231
        expect(0.87 * n <= bottom - top <= 0.93 * n, "小号过矮或过高")
        expect(0.31 <= weight / n <= 0.35, "小号拱带中段太细或太粗")
    else:
        grip = im.crop((0, 0, n, n // 2))
        colors = {c[:3] for _, c in grip.getcolors(n * n)}
        expect({ImageColor.getrgb(U), ImageColor.getrgb(V)} <= colors, "握片少了一圈缠布")
        expect(im.getpixel((n // 2, n - 2))[:3] == ImageColor.getrgb(B), "图标底部缺水")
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
        palette = {K, P} if n < 64 else {K, P, U, V, B}
        expect({e.get("fill") for e in doc.iter() if e.get("fill")} == palette, f"{n} 图标用色不符")
        expect(not any(e.get("aria-label") or e.get("data-knife") for e in doc.iter()), "图标混入文字或刻痕")
        expect([e.get("data-lug") for e in doc.iter() if e.get("data-lug")] == ["closed", "open"], "扣耳不全")
        with Image.open(OUT / (name(n) + ".png")) as png:
            expect(png.size == (n, n) and png.getextrema()[3] == (255, 255), "图标尺寸或纸底不符")
            w, h = profile(png)
        print(f"{name(n)}  提手 {w}×{h}  左孔闭、右钩开、拱腹通")
    pack = frames()
    with Image.open(BytesIO(pack[24])) as small:
        profile(small)
    print("ICO 目录与实图一致", *pack)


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
    paper = Image.new("RGB", (942, 501), P)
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
            y = {64: 227, 48: 315, 32: 387, 16: 450}[n]
            for i, im in enumerate(controls):
                paper.paste(im, (430 + 85 * i - n // 2, y - n // 2))
    for n, x in ((128, 464), (64, 642), (48, 747), (32, 833), (16, 905)):
        paper.paste(tile(None, n), (x, 96 - n // 2))
    paper.save(PROOF / "native.png")
    taskbars()


def taskbars():
    sheet = Image.new("RGB", (822, 368), K)
    sheet.paste(P, (0, 184, 822, 368))
    with Image.open(BytesIO(frames()[24])) as small:
        for y in (92, 276):
            for n, x in ((128, 115), (64, 298), (48, 436), (32, 560), (24, 668), (16, 766)):
                im = small if n == 24 else tile(None, n)
                sheet.paste(im, (x - n // 2, y - n // 2))
    sheet.save(PROOF / "taskbars.png")


def icons():
    for n in SIZES:
        pair(name(n), mark(n))
    assemble()
    verify_icons()
    compare_marks()
