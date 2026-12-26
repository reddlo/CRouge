"""本线的终检。借用版规检查，在本次检查期间只登记各幅左斗第三格的位置。"""

from math import ceil, floor
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
from xml.etree import ElementTree as ET

from PIL import Image, ImageChops, ImageColor, ImageFilter

from layout import PRINTS, anchors
from racks import inventory
from plates import B, HERE, K, OUT, P, R, TITLE, outlines, point, press, xml
from shelf import WIDTH, artwork_name
import check
from check import expect

SRC = HERE / "svg"
REQUIRED = ("sky", "fixed-plank", "rack-heavy", "rack-light", "pivot", "water", "air",
            "board", "weight", "soft", "empty-arch", "title", "scooping", "third", "intake", "empty")


def pair(name, svg, png_dir=OUT):
    raw = "\n".join(s.rstrip() for s in svg.splitlines() if s.strip()) + "\n"
    expect(raw.count("\n") <= 800, f"{name} 源文件过长")
    SRC.mkdir(parents=True, exist_ok=True)
    png_dir.mkdir(parents=True, exist_ok=True)
    (SRC / (name + ".svg")).write_text(raw, "utf8", newline="\n")
    press.raster(raw).save(png_dir / (name + ".png"))


def cue(view, w, h):
    (x, y), _ = anchors(view)
    z = view.heavy
    return (floor((x - 38 * z) * w / view.w) - 1, floor((y + 16 * z) * h / view.h) - 1,
            ceil((x + 139 * z) * w / view.w) + 1, ceil((y + 70 * z) * h / view.h) + 1)


def master(names, windows, sidecars=None):
    # 共享脚本要求 SVG 与 PNG 同目录。只拷贝现有文件，不二次构建。
    expect((OUT / ".gdignore").is_file(), "宣传画未从游戏包隔离")
    scratch = HERE / ".scratch"
    scratch.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=scratch) as tmp:
        for name in names:
            shutil.copyfile(SRC / (name + ".svg"), Path(tmp) / (name + ".svg"))
            png_dir = (sidecars or {}).get(name, OUT)
            shutil.copyfile(png_dir / (name + ".png"), Path(tmp) / (name + ".png"))
        original = check.ALLOWED_CUES
        try:
            check.ALLOWED_CUES = {**original, **windows}
            expect(not check.check(Path(tmp)), "版规检查未通过")
        finally:
            check.ALLOWED_CUES = original


def isolated(raw, parts):
    tree = ET.fromstring(raw)

    def retain(element):
        if element.get("data-part") in parts or element.get("data-goods") in parts:
            return True
        for child in list(element):
            if not retain(child):
                element.remove(child)
        return len(element) > 0

    expect(retain(tree), f"空版 {parts}")
    data = xml(tree).replace("ns0:", "").replace("xmlns:ns0", "xmlns")
    return press.raster(data, WIDTH)


def rack_test(svg, view):
    # 吊绳本来就接在物品上。只检测物品剪影之间和物品与主动作之间的留白。
    doc = ET.fromstring(svg)
    occupied = check.mask(isolated(svg, {"weight", "soft", "empty-arch", "board", "scooping", "empty", "intake"}))
    expected = {"header": 5, "library": 5, "small": 4}.get(view.name, 7)
    seen = set()
    for role, plan in (("heavy", view.left[-1]), ("light", view.right[-1])):
        bar = doc.find(f".//*[@data-part='rack-{role}']")
        keys = [node.get("data-goods") for node in bar.iter() if node.get("data-goods")]
        expect(len(keys) == expected and keys == [row[0] for row in plan], f"{role} 架上件数或图序错误")
        for key in keys:
            expect(key in inventory() and key not in seen, f"{key} 重样、未入库或待重画")
            seen.add(key)
            shape = check.mask(isolated(svg, {key}))
            expect(shape.getbbox() and check.area(shape) >= 50, f"{key} 在缩图中不可见")
            halo = shape.filter(ImageFilter.MaxFilter(5))
            expect(not ImageChops.darker(occupied, halo).getbbox(), f"{key} 与别件或前景过近")
            occupied = ImageChops.lighter(occupied, shape)
    return len(seen)


def fitted_type(svg):
    doc = ET.fromstring(svg)
    parts = [e.get("data-part") for e in doc.iter() if e.get("data-part")]
    expect(parts == list(REQUIRED), "图层次序或数量有误")
    expect([e.get("aria-label") for e in doc.iter() if e.get("aria-label")] == [TITLE], "图上多字或少字")
    title = doc.find(".//*[@data-part='title']")
    expect([(e.get("d"), e.get("fill")) for e in title.iter() if e.get("d")] ==
           [(d, P) for d, _, _ in outlines()], "反白字曲线和正式字库不符")
    expect([e.get("data-notch") for e in doc.iter() if e.get("data-notch")] == ["1", "2", "3"] * 2,
           "斗壁缺少刻度")
    orange = [e for e in doc.iter() if e.get("fill") == R]
    third = doc.find(".//*[@data-part='scooping']//*[@data-notch='3']//*[@data-part='third']")
    expect(len(orange) == 1 and third is not None and orange[0] in third.iter(), "响橙没有独占左斗第三格")
    far = doc.find(".//*[@data-part='fixed-plank']")
    expect("rotate(0)" in far[0].get("transform", "") and "M1038 606H1840V635H1038Z" in xml(far),
           "远板未取水平母版")
    mask = check.mask(isolated(svg, {"title"}))
    board = isolated(svg, {"board"})
    dark = board.getchannel("R").point(lambda x: 255 if x == ImageColor.getrgb(K)[0] else 0)
    over = check.mask(isolated(svg, {"scooping", "intake", "empty"}))
    expect(check.area(mask) > 0 and not ImageChops.subtract(mask, dark).getbbox(), "字移出黑板")
    expect(not ImageChops.darker(mask, over).getbbox(), "斗或水舌挡字")
    return mask.getbbox()


def color_samples(img, v):
    def sample(x, y, color):
        pos = int(x * img.width / v.w), int(y * img.height / v.h)
        expect(img.getpixel(pos) == ImageColor.getrgb(color) + (255,), f"{v.name} 取样 {pos} 应为 {color}")

    (x, y), (a, b) = anchors(v)
    for height in (52, 104, 163):
        sample(x, y + height * v.heavy, B)
        sample(a, b + height * v.light, P)
    sample(x + 76 * v.heavy, y + 45 * v.heavy, R)
    sx, sy, tilt, z, _ = v.pivot
    sample(*point(sx, sy, tilt, z * v.stand, -250 * v.hero * z), P)
    u, t, k = v.distant
    sample(u + 29 * k, t + 11 * k, K)
    expect(y + 215 * v.heavy > v.level > b + 215 * v.light, "两头没有一沉一抬")
    expect(img.getchannel("A").getextrema() == (255, 255), "画面边缘漏底")


def verify_prints():
    windows = {artwork_name(v, w, h): cue(v, w, h) for v, w, h in PRINTS}
    master(windows.keys(), windows)
    for view, w, h in PRINTS:
        name = artwork_name(view, w, h)
        svg = (SRC / (name + ".svg")).read_text("utf8")
        l, t, r, b = fitted_type(svg)
        count = rack_test(svg, view)
        with Image.open(OUT / (name + ".png")) as im:
            expect(im.size == (w, h), f"{name} 画幅不符")
            color_samples(im, view)
        print(f"{name}  {count} 件不重样  462 宽时题字 {r-l}×{b-t}  两斗水位、第三格、空拱、远板通过")
