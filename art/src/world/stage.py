"""场景公共版。先印纸，再印兜雨的天、板下的水，最后印静景。"""

from dataclasses import dataclass, field
from xml.etree import ElementTree as ET

from press import B, K, P, box, g, make, p, put, raster, shade
import places


@dataclass
class Stage:
    key: str
    name: str
    near: str
    quiet: tuple
    late: bool = False
    water: str = ""
    sky_pos: tuple = (0, 1)
    markers: dict = field(default_factory=dict)
    sky_depth: float = 1


SIZE = (1920, 1080)
CAPTIONS = [2660, 1488, 1096, 616]
PAPER = box(0, 0, *SIZE, P) + shade(box(0, 0, *SIZE, K), 0.058)
# 从印版取纸底色，避免画面另猜一个相近的灰白。
PAPER_HEX = "#" + bytes(raster(make(PAPER, 2, 2)).getpixel((0, 0))[:3]).hex().upper()
HORIZON = "M1038 606H1840V635H1038Z"
WATER = "water"
SKY = "sky"
NEAR = "foreground"
LAYERS = (SKY, WATER, NEAR)


def far_parts():
    # 远板和板下的水在定型样张里是一组。只分出水，绝不把板放进近景变换。
    plank = ET.fromstring(places.far())
    water = ""
    for node in list(plank):
        if node.get("fill") == B:
            water += ET.tostring(node, encoding="unicode")
            plank.remove(node)
    fixed = ET.tostring(plank, encoding="unicode")
    if HORIZON not in fixed or not water:
        raise ValueError("远板或倒影母版有变")
    return fixed, water


def page(scene):
    fixed, reflection = far_parts()
    # 从上沿坠下来，早晚两个端点共用一副缝线，沿 y 轴插值可连续过渡。
    x, width = scene.sky_pos
    height = (1 if scene.late else 0.53) * scene.sky_depth
    sky = g(places.sky(True), f"translate({x} 0) scale({width} {height})")
    level = -5 if scene.late else 3
    water = put(reflection, 0, level) + scene.water
    front = fixed + g(scene.near, a='id="near"')
    body = g(PAPER, a='id="paper"')
    for key, plate in zip(LAYERS, (sky, water, front), strict=True):
        body += g(plate, a=f'data-layer="{key}"')
    return make(body, *SIZE, attrs=f'data-kind="scene" data-place="{scene.key}"')


def layers(path):
    ns = "http://www.w3.org/2000/svg"
    ET.register_namespace("", ns)
    doc = ET.parse(path).getroot()
    if doc.get("data-place") != path.stem or doc[0].get("id") != "paper":
        raise ValueError(f"{path} 场景编号或纸版有误")
    if [node.get("data-layer") for node in doc[1:]] != list(LAYERS):
        raise ValueError(f"{path} 缺一版或叠放顺序有误")
    fixed = doc[-1][0]
    if (fixed.get("id") != "fixed-plank" or fixed.get("transform") or
            not fixed[0].get("d").startswith(HORIZON) or doc[-1].get("transform")):
        raise ValueError(f"{path} 远板必须在原位，角度为零")
    for child in doc[1:]:
        copy = ET.Element(doc.tag, doc.attrib)
        copy.append(child)
        yield child.get("data-layer"), ET.tostring(copy, encoding="unicode")


def info(scene):
    return dict(name=scene.name, late=scene.late,
                quiet=[2 * n for n in scene.quiet],
                markers={key: [2 * n for n in point] for key, point in scene.markers.items()},
                sky_scale_y=[0.53, 1] if scene.late else [1, round(1 / 0.53, 5)],
                water_dy=[16, 0] if scene.late else [0, -16])
