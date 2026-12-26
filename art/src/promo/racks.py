"""从正式物品图取吊点、外壳和纸腔。图上每只物件只有一份，横竖画面分别排吊绳。"""

from functools import lru_cache
import json
from xml.etree import ElementTree as ET

from plates import ROOT, U, V, g, items, label, localize, press, put, tableau, xml

INVENTORY = ROOT / "art/src/items"
BLIND = ROOT / "docs/reports/2026-12-26-item-art-blind.json"


@lru_cache(None)
def inventory():
    records = json.loads(BLIND.read_text("utf-8-sig"))["judged"]
    omit = {item["id"] for group in records for item in group["redo"]}
    all_items = {}
    for source in sorted((ROOT / "data/items").glob("*.json")):
        for item in json.loads(source.read_text("utf-8-sig")):
            if item["id"] not in omit:
                all_items[item["id"]] = item
    return all_items


def flatten(layers):
    # 表面刀痕在小尺寸关掉。保留不同的内腔、补件、色带和缺口。
    for layer in layers:
        for node in layer.iter():
            node.tag = node.tag.split("}")[-1]
            for attr in list(node.attrib):
                if attr.startswith("{") or attr == "data-intact":
                    del node.attrib[attr]
    return "\n".join("".join(xml(layer).splitlines()) for layer in layers)


@lru_cache(None)
def hardware(color):
    # 沿用战斗架头和铰钉。各物件重新排过间距，铰钉挪到各自吊孔正上方。
    dummy = ((items.jar, 400), (items.boat, 500), (items.bucket, 600))
    raw, _ = tableau.rack(dummy, "support", 0, 0, 120, 100, 125, color, wet=False)
    root = ET.fromstring("<g>" + raw + "</g>")
    return xml(root[0]), put(xml(root[1], root[2]), -60, 0)


@lru_cache(None)
def object_plate(key, percent):
    if key not in inventory():
        raise ValueError(f"{key} 不在现役名单或在重画名单中")
    doc = ET.parse(INVENTORY / f"{key}-0.svg").getroot()
    if doc.get("data-object") != key or [e.get("id") for e in doc] != list(press.LAYERS):
        raise ValueError(f"{key} 不是正式六层图")
    pad, water, ink, _, patch, dent = doc
    if inventory()[key].get("rain") == "none":
        water.clear()
    else:
        belly = pad.find(".//*[@data-cavity='paper']").get("d")
        _, t, _, b = press.poly(belly).bounds
        height = round(b - (b - t) * percent / 100)
        water[1][0].set("d", f"M-5 {height}h1040v1100h-1040Z")
    shape = localize(flatten([pad, water, ink, patch, dent]), key)
    body = press.raster(press.make(shape), 512)
    bounds = [v * 2 for v in body.getbbox()]
    return shape, bounds, tuple(map(int, doc.get("data-hook").split()))


def hanging(entry, pin):
    key, cx, top, width, percent = entry
    shape, (l, t, r, _), (hx, hy) = object_plate(key, percent)
    scale = width / (r - l)
    x = cx - (l + r) / 2 * scale
    y = top - t * scale
    hook = x + hx * scale
    rope = tableau.rope(hook, 5, y + hy * scale + 3)
    goods = put(shape, x, y, scale)
    return put(pin, hook, 0) + rope + g(goods, a=f'data-goods="{key}"')


def rack(which, x, y, width, plan):
    beam, pin = hardware(U if which == "heavy" else V)
    body = beam + "".join(hanging(entry, pin) for entry in plan)
    return label(put(body, x, y, width / 840), "rack-" + which)


# 每项依次为物品编号、可见中心横坐标、顶部距架高度、可见宽度、腔内水深百分比。
HEAVY = (
    ("penhu", 92, 164, 173, 80), ("gupai", 179, 42, 103, 57),
    ("jiushengquan", 268, 151, 147, 65), ("nidexie", 399, 53, 132, 0),
    ("pichaifu", 542, 97, 116, 61), ("doujia", 666, 52, 117, 78),
    ("cunqianguan", 776, 167, 112, 83),
)
LIGHT = (
    ("tiegongji", 91, 151, 161, 39), ("yaoyi", 155, 39, 108, 32),
    ("shouyaobeng", 291, 58, 128, 44), ("saozhou", 409, 75, 84, 14),
    ("dulunche", 525, 40, 116, 21), ("dajiuhulu", 641, 79, 91, 32),
    ("ganchen", 768, 46, 136, 34),
)
PADDED = (
    ("penhu", 102, 97, 188, 82), ("jiushengquan", 259, 53, 115, 56),
    ("nidexie", 397, 78, 135, 0), ("pichaifu", 555, 47, 128, 64),
    ("doujia", 714, 84, 165, 75),
)
HIGH = (
    ("tiegongji", 86, 75, 169, 37), ("yaoyi", 240, 43, 116, 30),
    ("shouyaobeng", 384, 55, 147, 37), ("dulunche", 563, 43, 138, 22),
    ("dajiuhulu", 751, 42, 125, 32),
)
SHORT = (
    ("penhu", 105, 117, 192, 80), ("jiushengquan", 314, 61, 155, 70),
    ("nidexie", 505, 40, 164, 0), ("pichaifu", 719, 67, 150, 68),
)
LOW = (
    ("tiegongji", 96, 45, 146, 37), ("yaoyi", 347, 32, 110, 41),
    ("shouyaobeng", 528, 43, 137, 28), ("dulunche", 744, 35, 130, 24),
)
