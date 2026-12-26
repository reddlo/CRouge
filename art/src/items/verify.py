"""母版全检之后，再比对游戏实际使用的三张版与槽位。"""

import itertools
import json
from xml.etree import ElementTree as ET

from parts import HERE
from PIL import Image, ImageChops
from press import P, silhouette
import check
from pack import OUT, images


def require(value, where, reason):
    if not value:
        raise ValueError(f"{where} {reason}")


def fixed_layers(key):
    fixed = []
    for i in range(4):
        doc = ET.parse(HERE / f"{key}-{i}.svg").getroot()
        pad, wet, ink, marks, patch, dent = doc
        shell = ink.find(".//*[@data-wall='shell']")
        shell.set("d", shell.get("d").split("Z", 1)[0])
        pad.find(".//*[@data-cavity='paper']").set("d", "")
        wet.find(".//*[@id='level']")[0].set("d", "")
        doc.set("data-tier", "")
        doc.set("data-width", "")
        fixed.append(ET.tostring(doc))
    require(len(set(fixed)) == 1, key, "除壁和内腔外，四档还有其他变化")


def verify_key(key):
    folder = OUT / key
    require(len(list(folder.glob("*.png"))) == 12, key, "贴图数量错误")
    fixed_layers(key)
    for name, image in images(key):
        path = folder / name
        if name == "meta.json":
            require(json.loads(path.read_text("utf8")) == image, path, "成品坐标有变")
            continue
        with Image.open(path) as disk:
            require(disk.size == image.size and image.tobytes() == disk.tobytes(), path, "贴图已过期")
        sidecar = path.with_suffix(".png.import").read_text("utf8")
        require("mipmaps/generate=true" in sidecar, path, "没有多级贴图")
    stats = json.loads((folder / "meta.json").read_text("utf8"))
    w, h = stats["size"]
    require(w == stats["cells"] * 240 - 26 and h <= 436, key, "画布不合规")
    require(stats["open"][0] * 2 == w, key, "开口没对正中线")
    for anchor in ("hook", "mouth", "open"):
        x, y = stats[anchor]
        require(0 <= x <= w and 0 <= y <= h, key, f"{anchor} 出界")
    for tier in range(4):
        check_mask(folder, stats, tier)


def check_mask(folder, stats, tier):
    with Image.open(folder / f"{tier}.png") as dry, Image.open(folder / f"{tier}-belly.png") as mask:
        hook = tuple(stats["hook"])
        require(dry.getpixel(hook)[3] > 180, folder, "成品吊点悬空")
        a = mask.getchannel("A")
        top, bottom = stats["belly"][tier]
        require([top, bottom] == list(a.getbbox()[1::2]), folder, "肚子上下沿错误")
        # 本线回归下限，按 720p 至少留八行给水位。实心像素另算，防止只剩窄缝。
        require(bottom - top >= 24, folder, f"{tier} 档缩小后看不见水位")
        solid = a.point(lambda x: 255 if x == 255 else 0)
        require(check.area(solid) >= 432, folder, f"{tier} 档水腔太小")
        base = Image.new("RGBA", mask.size, P)
        diff = ImageChops.difference(dry, base)
        for band in diff.split():
            require(ImageChops.darker(solid, band).getextrema()[1] <= 2, folder, "水腔侵入实体")
        alpha = dry.getchannel("A")
        require(not ImageChops.subtract(a, alpha).getbbox(), folder, "水腔超出底图")
        if tier == 0:
            return
        with Image.open(folder / f"{tier - 1}-belly.png") as prev:
            require(not ImageChops.subtract(solid, check.mask(prev)).getbbox(), folder, "升档后腔外扩")
        with Image.open(folder / "0.png") as thin:
            require(check.iou(check.mask(dry), check.mask(thin)) >= 0.999, folder, "成品外形不一致")


def collisions(keys):
    masks = {}
    for key in keys:
        with Image.open(OUT / key / "0.png") as pic:
            masks[key] = silhouette(pic)
    worst = max((check.iou(masks[i], masks[j]), i, j)
                for i, j in itertools.combinations(keys, 2))
    print("成品最高 64px IoU {:.3f} · {} / {}".format(*worst))
    require(worst[0] <= 0.85, worst[1:], "成品黑影过似")
