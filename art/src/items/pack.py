"""打包只读分层 SVG。手工改过源图可单独 pack，不必重跑画稿。"""

import json
import math
import re
from dataclasses import dataclass
from pathlib import Path
from xml.etree import ElementTree as ET

from parts import HERE, ROOT
from PIL import Image, ImageChops
from press import LAYERS, P, make, p, raster

OUT = ROOT / "assets/art/items"
ET.register_namespace("", "http://www.w3.org/2000/svg")
ET.register_namespace("inkscape", "http://www.inkscape.org/namespaces/inkscape")


def xml(node):
    return ET.tostring(node, encoding="unicode")


def point(doc, key):
    return tuple(map(int, doc.attrib["data-" + key].split()))


def read(key, i):
    path = HERE / f"{key}-{i}.svg"
    doc = ET.parse(path).getroot()
    if [row.get("id") for row in doc] != list(LAYERS):
        raise ValueError(f"{path} 六层或顺序错误")
    if (doc.get("data-object"), doc.get("data-tier")) != (key, str(i)):
        raise ValueError(f"{path} 编号或档位不符")
    pad, _, ink, knife, patch, _ = doc
    inside = pad.find(".//*[@data-cavity='paper']").attrib["d"]
    wall = ink.find(".//*[@data-wall='shell']")
    if not wall.get("d").endswith(inside) or point(doc, "open")[0] != 512:
        raise ValueError(f"{path} 腔与壁不合或出块不居中")
    hull = wall.attrib["data-intact"]
    wall.set("d", hull + inside)
    # 打通纸底，避免相邻抗锯齿边缘叠出半透明缝。
    pad.find(".//*[@data-cavity='paper']").set("d", hull)
    dry = xml(pad) + xml(ink) + xml(patch)
    shadow = xml(ink) + xml(patch)
    return doc, (dry, xml(knife), p(inside, P), shadow)


@dataclass(frozen=True)
class Frame:
    width: int
    height: int
    scale: float
    middle: float

    def convert(self, pt):
        return [round(self.width / 2 + (pt[0] - 512) * self.scale),
                round(self.height / 2 + (pt[1] - self.middle) * self.scale)]

    def image(self, body):
        x = self.width / 2 - 512 * self.scale
        y = self.height / 2 - self.middle * self.scale
        tr = f"translate({x:.8f} {y:.8f}) scale({self.scale:.9f})"
        return raster(make(f'<g transform="{tr}">{body}</g>', self.width, self.height))


def fit(cells, dry):
    x0, y0, x1, y1 = raster(make(dry)).getbbox()
    width = cells * 240 - 26
    scale = min((width - 2) / (2 * max(512 - x0, x1 - 512)), 434 / (y1 - y0))
    height = min(436, math.ceil((y1 - y0) * scale) + 2)
    return Frame(width, height, scale, (y0 + y1) / 2)


def render(frame, layers):
    dry, marks, cavity, cover = map(frame.image, layers)
    # 实墨部件与原有绑带挡水。仅能看见内腔的像素进入白版。
    alpha = ImageChops.subtract(cavity.getchannel("A"), cover.getchannel("A"))
    mask = Image.new("RGBA", dry.size, "white")
    mask.putalpha(alpha)
    return dry, marks, mask


def images(key):
    meta = {"belly": []}
    for i in range(4):
        doc, layers = read(key, i)
        points = {k: point(doc, k) for k in ("hook", "mouth", "open")}
        if i == 0:
            anchors = points
            cells = int(doc.attrib["data-slots"])
            frame = fit(cells, layers[0])
            meta.update(cells=cells, size=[frame.width, frame.height])
            meta.update({k: frame.convert(pt) for k, pt in points.items()})
        if points != anchors or cells != int(doc.attrib["data-slots"]):
            raise ValueError(f"{key}-{i}.svg 吊点、接雨口、开口或格数漂移")
        dry, marks, mask = render(frame, layers)
        extent = mask.getbbox()
        if not extent or not marks.getbbox():
            raise ValueError(f"{key}-{i}.svg 失去肚子或刀痕")
        meta["belly"].append([extent[1], extent[3]])
        yield f"{i}.png", dry
        yield f"{i}-cuts.png", marks
        yield f"{i}-belly.png", mask
    yield "meta.json", meta


def pack(key):
    if not re.fullmatch("[a-z]+", key):
        raise ValueError(f"物品编号错误 {key!r}")
    folder = OUT / key
    parts = list(images(key))
    folder.mkdir(exist_ok=True, parents=True)
    for name, value in parts:
        path = folder / name
        if name.endswith(".json"):
            data = json.dumps(value, ensure_ascii=False, separators=(",", ":"))
            path.write_text(data + "\n", encoding="utf8", newline="\n")
        else:
            value.save(path)
