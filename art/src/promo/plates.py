"""宣传画的活动版。直接从粗刻版的原件取出板、斗、舀水、垫子和提手。"""

from functools import lru_cache
from math import cos, radians, sin
from pathlib import Path
import sys
from xml.etree import ElementTree as ET

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
STYLE = ROOT / "art/style"
OUT = ROOT / "assets/promo"
FONT = ROOT / "assets/font/CRougeCut.ttf"
TITLE = "沉的那头"
sys.path.insert(0, str(STYLE))

import blocks
import items
import places
import press
import residents
import tableau
from press import B, K, P, R, U, V, box, clip, g, localize, p, put


def xml(*parts):
    return "".join(ET.tostring(part, encoding="unicode") for part in parts)


def label(ink, name):
    return g(ink, a=f'data-part="{name}"')


def scaled(ink, x, y, sx, sy=None, tilt=0, ax=0, ay=0):
    sy = sx if sy is None else sy
    return g(ink, f"translate({x:g} {y:g}) rotate({tilt:g}) scale({sx:g} {sy:g}) translate({-ax:g} {-ay:g})")


@lru_cache(None)
def outlines():
    # press 的默认路径指向样张字库。只在取字时将其切到实际随游戏交付的字库。
    root = press.ROOT
    press.face.cache_clear()
    press.glyph.cache_clear()
    try:
        press.ROOT = FONT.parents[1]
        if press.ROOT / "font/CRougeCut.ttf" != FONT or not FONT.is_file():
            raise ValueError("缺少正式标题字体")
        result = [press.glyph(char, "cut") for char in TITLE]
    finally:
        press.ROOT = root
        press.glyph.cache_clear()
        press.face.cache_clear()
    return result


def letters(plan, color=K):
    # 逐字光学字距。弯、缺角和刀口取自同一字体，成图只留曲线。
    ink = ""
    for (path, width, em), (x, y, size, tilt) in zip(outlines(), plan, strict=True):
        shape = p(path, color, rule="nonzero")
        z = size / em
        ink += scaled(shape, x, y, z, -z, tilt, width / 2, em * 0.38)
    return g(ink, a=f'aria-label="{TITLE}" data-part="title"')


def wordmark(x, y, size, angle, color=K, cut=0):
    # 两头稍重，中间留出“的”字的呼吸。斜版的字口和木纹同向。
    settings = ((-1.49, -0.02, 1.08, -2), (-0.47, 0.049, 0.88, 3),
                (0.46, 0.025, 0.98, -1), (1.5, -0.01, 1.07, 1))
    plan = [(dx * size, dy * size, n * size, a + cut) for dx, dy, n, a in settings]
    return put(letters(plan, color), x, y, 1, angle)


@lru_cache(None)
def arch():
    return residents.handle("idle")


def empty_arch(z):
    return label(put(arch(), -503 * z, -819 * z, z), "empty-arch")


@lru_cache(None)
def board_parts():
    parts = ET.fromstring(tableau.carrying_board("count"))
    # 母版会把同色且相离的木纹拆开，依靠刀型和销轴的朝向取层。
    marks = [el for el in parts if el.find("./*[@data-knife]") is not None]
    plates = [el for el in parts if el.get("transform") in ("scale(-1 1)", "scale(1 1)")]
    if (len(marks) != 5 or len(plates) != 2 or not parts[0].get("d", "").startswith("M-745 -4")):
        raise ValueError("战斗母版的板头结构变动")
    return [el for el in parts if el.tag == "path"], marks, plates


def timber(depth, incised=False):
    parts, marks, plates = board_parts()
    face = xml(parts[0]) if incised else xml(*parts, *marks)
    if incised:
        # 题字在板腹，刀尖只留在两头，避免把字的笔画延长。
        if depth < 2.6:
            face += put(xml(marks[1]), -282, 14, 0.59) + put(xml(marks[4]), 206, 31, 0.61)
    # 斗的铰耳不拉长。板厚变化时两片垫色随销落在木头中段。
    wood = scaled(face, 0, 0, 1, depth)
    wood += put(xml(*plates), 0, min(68 * (depth - 1), 24))
    return label(wood, "board")


def load(heft=1, breeze=1, rolls=True, solid=-498, soft=495):
    heavy = put(blocks.square_stack(), solid, -13, 0.439 * heft, -1)
    if rolls:
        heavy += put(blocks.ball(0), -303, -12, 0.493 * heft, -3)
    light = put(blocks.sticky(), soft, -24, 0.58 * breeze)
    return label(heavy, "weight") + label(light, "soft")


def fulcrum(x, y, sx, sy):
    return label(scaled(tableau.support(), x, y, sx, sy, ax=960, ay=823), "pivot")


def air(depth, z):
    return label(put(blocks.air(1), 392, 124 * depth, z), "air")


@lru_cache(None)
def bowls():
    pair = []
    for own in (False, True):
        raw = ET.fromstring(tableau.dipper(own, "count"))[0]
        bail, text, body = raw
        if text.get("aria-label") not in ("我", "对面"):
            raise ValueError("水斗的归属牌改动")
        well = body[1].get("d")
        parts = xml(body[0], body[1])
        if not own:
            # 第三格即将舀满。内壁顶在 16，第一、二格水线在 132 和 74。
            parts += clip(box(-118, 26, 191, 176, B), well, "thirdFill")
            parts += clip(put(xml(*body[5], *body[7]), 0, -48), well, "thirdSkim")
        parts += xml(body[-4])
        marks = body[-3:]
        for i, mark in enumerate(marks):
            if mark.get("data-notch") != str(i + 1):
                raise ValueError("水斗格子结构变动")
            active = i == 2 and not own
            paint = xml(mark[0])
            if active:
                paint += label(put(xml(marks[1][1]), 0, -58), "third")
            else:
                paint += put(xml(marks[0][1]), 0, -58 * i)
            parts += g(paint, a=f'data-notch="{i + 1}"')
        side = body.get("transform")
        vessel = xml(bail) + g(parts, side)
        pair.append(label(vessel, "empty" if own else "scooping"))
    return pair


def dipper(own, x, y, z, level):
    b = bowls()[int(own)]
    if not own:
        # 水舌下端必须碰到海面，上端的口子仍搭在斗壁上。
        reach = max(1, (level + 16 - y) / (109 * z))
        b += label(scaled(tableau.intake(True), -174, 0, 1, reach, ay=862), "intake")
    return put(b, x, y, z)


def point(x, y, degrees, along, below):
    c, s = cos(radians(degrees)), sin(radians(degrees))
    return x + along * c - below * s, y + along * s + below * c


def sea(width, height, y):
    return label(scaled(tableau.sea(), 0, y, width / 1920, (height + 6 - y) / 153, ay=927), "water")


def distant(x, y, size):
    return label(scaled(places.far(), x, y, size, ax=1038, ay=606), "fixed-plank")


def cloud(x, y, sx, sy, reverse=False):
    # 锚在漏雨的接缝上。内侧只在画面之外结束。
    return label(scaled(places.sky(True), x, y, -sx if reverse else sx, sy, ax=1555, ay=383), "sky")


def clothes(which, x, y, width, drop, height, selector=0):
    left = (((items.boat, 621), (items.egg, 421), (items.jar, 343), (items.bottle, 536)),
            ((items.jar, 310), (items.boat, 573), (items.bucket, 411)),
            ((items.bucket, 349), (items.egg, 450), (items.bench, 318), (items.jar, 443)))
    right = (((items.bucket, 782), (items.stone, 720), (items.tap, 643), (items.bench, 430)),
             ((items.bench, 439), (items.boat, 805), (items.jar, 773)),
             ((items.bottle, 671), (items.tap, 589), (items.chest, 693), (items.bucket, 702)))
    goods = (left if which == "heavy" else right)[selector]
    z = width / 840
    rail, _ = tableau.rack(goods, which, 0, 0, 120, drop / z, height / z, U if which == "heavy" else V)
    return label(put(rail, x, y, z), "rack-" + which)
