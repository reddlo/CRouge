"""斜板入水。八档独立 PNG 及 ICO 专用的 24 像素档，逐档检查成图与深浅底校样。"""

from functools import lru_cache
from io import BytesIO
from random import Random
from xml.etree import ElementTree as ET

from PIL import Image, ImageColor

from plates import B, K, OUT, P, R, STYLE, U, V
from audit import SRC, expect, master, pair
from shelf import PROOF, WIDTH, display
from polls import sample
from tilt import mark
from windows_ico import assemble, frames

SIZES = (1024, 512, 256, 128, 64, 48, 32, 16)
OTHERS = ("items/bench-thick", "items/boat-thin", "items/ladle-thin", "items/bucket-heavy",
          "items/tap-thin", "items/rooster-thick", "items/jar-heavy", "items/chest-thick",
          "characters/shallow-idle", "characters/wedge-idle", "characters/sealed-idle",
          "characters/heap-idle", "items/grass-thin", "items/bottle-thin")


def name(n):
    return f"handle-{n}"


def thickness(im):
    # 在板的一段实心处沿法线走六遍。用纸和墨的绿通道折算抗锯齿边缘的覆盖率。
    n, steps = im.width, 64
    light, dark = (ImageColor.getrgb(c)[1] for c in (P, K))
    spans = []
    for along in (.38, .46, .52, .56, .62, .68):
        x, y = 11.8 + 16.56 * along, 16.63 - 12.3 * along
        ink = 0
        for step in range(-6 * steps, 6 * steps):
            a, b = x + .596 * step / steps, y + .803 * step / steps
            channel = im.getpixel((int(a * n/32), int(b * n/32)))[1]
            ink += (light - channel) / (light - dark)
        spans.append(ink / steps / 32)
    return min(spans)


def profile(im):
    n = im.width
    expect(im.size == (n, n) and im.mode == "RGBA", "尺寸或通道错误")
    edge = (0, n - 1)
    expect(all(im.getpixel((x, y))[3] < 128 for x in edge for y in edge), f"{n} 未切角")
    expect(all(im.getpixel(xy)[3] == 255 for i in edge for xy in ((n//2, i), (i, n//2))), "边缘漏底")
    frequency = {col[:3]: count for count, col in im.getcolors(n*n) if col[3] == 255}
    expected = [(24, 8, K), (16.2, 19, K), (10, 19.5, B), (28, 28, B), (3, 4, P)]
    for x, y, color in expected:
        pos = int(x * n / 32), int(y * n / 32)
        expect(im.getpixel(pos) == ImageColor.getrgb(color) + (255,), f"{n} 取色异常 {pos}")
    blue = frequency.get(ImageColor.getrgb(B), 0) / n**2
    expect(blue >= .25, f"{n} 纯蓝只占 {blue:.1%}")
    for color, threshold in ((U, 128), (V, 128), (R, 256)):
        expect((ImageColor.getrgb(color) in frequency) == (n >= threshold), f"{n} 显色错误 {color}")
    if n <= 32:
        span = thickness(im)
        expect(span >= .2, f"{n} 板厚不足画宽两成")
        return f"纯水蓝 {blue:.1%}  板身六处最小厚度 {span:.1%}"
    return f"纯水蓝 {blue:.1%}"


def layer_test(n):
    root = ET.parse(SRC / (name(n) + ".svg")).getroot()

    def values(key):
        return [e.get(key) for e in root.iter() if e.get(key)]

    palette = {K, P, B}
    if n >= 128:
        palette.update((U, V))
    if n >= 256:
        palette.add(R)
    expect(set(values("fill")) == palette, f"{n} 用色不符")
    expect(not values("aria-label") and not any(e.tag.endswith("}text") for e in root.iter()), "图标混入文字")
    expect(values("data-notch") == (["1", "2", "3"] if n >= 48 else []), f"{n} 刻度不符")
    expect(values("data-grip") == (["worn"] if n >= 128 else []), f"{n} 握片不符")
    expect(values("data-lug") == (["closed", "open"] if n >= 128 else []), f"{n} 扣耳不符")
    for part, threshold in (("water", 16), ("slant", 16), ("bucket", 16), ("handle", 128),
                            ("strike", 256), ("splash", 256)):
        expect(values("data-part").count(part) == int(n >= threshold), f"{n} 缺少或多出 {part}")
    expect(values("fill").count(R) == int(n >= 256), "响橙只能点在一格上")


def verify_icons():
    sizes = (*SIZES, 24)
    cues = {name(n): (n*39//100, n//2, n*56//100, n*59//100) for n in sizes if n >= 256}
    master([name(n) for n in sizes], cues, {name(24): PROOF})
    pack = frames()
    for n in sorted(sizes):
        layer_test(n)
        with Image.open(BytesIO(pack[n]) if n in pack else OUT / (name(n) + ".png")) as png:
            expect(png.size == (n, n), f"{n} 图标尺寸不符")
            print(name(n), profile(png))
            if n == 32:
                with Image.open(PROOF / "draft-3.png") as voted:
                    expect(png.tobytes() == voted.tobytes(), "32 像素与投票选定的第三款不同")
    print("ICO 目录与各档原图一致", *pack)


@lru_cache(None)
def other(key):
    with Image.open(STYLE / (key + ".png")) as png:
        alpha = png.convert("RGBA").getchannel("A")
    return alpha.crop(alpha.getbbox())


def tile(key, n):
    if key is None:
        with Image.open(OUT / (name(n) + ".png")) as png:
            tile_image = Image.new("RGBA", png.size, P)
            tile_image.alpha_composite(png)
            return tile_image.convert("RGB")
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
    icons = {}
    for n, blob in frames().items():
        with Image.open(BytesIO(blob)) as png:
            icons[n] = png.copy()
    sample([icons[n] for n in (128, 64, 48, 32, 24, 16)], 44).save(PROOF / "taskbars.png")
    sample([icons[n] for n in (16, 24, 32, 48)]).save(PROOF / "finished-small.png")
    sample([icons[n] for n in (64, 128, 256)]).save(PROOF / "finished-large.png")


def icons():
    for n in SIZES:
        pair(name(n), mark(n))
    pair(name(24), mark(24), PROOF)
    assemble()
    verify_icons()
    compare_marks()
