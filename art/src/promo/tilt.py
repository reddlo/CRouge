"""斜板入水图标。用 32 像素坐标定低端吊点，两种物件均从战斗母版取印。"""

from dataclasses import dataclass
from functools import lru_cache
from math import atan2, degrees, dist, radians, tan
from xml.etree import ElementTree as ET

from plates import B, K, P, arch, board_parts, box, clip, g, label, p, press, scaled, tableau, xml


@dataclass(frozen=True)
class Draft:
    low: tuple
    high: tuple
    thick: float
    bucket: tuple
    roof: bool
    lean: float = 0
    level: float = 63


DRAFTS = (
    Draft((11.75, 14.7), (28.6, 3.95), 7.88, (8.33, 15.75, 14.82, 12.31), True),
    Draft((7.8, 24.26), (28.36, 3.8), 7.86, (8.8, 14.86, 15.2, 13.21), False),
    Draft((11.8, 16.63), (28.36, 4.33), 8.48, (9.82, 13.53, 17.55, 14.44), False, -13.5, 68),
)


# 三份轮换顺序的匿名选票中，斜斗为两张首选。32 像素成图与第三张草案相同。
WINNER = DRAFTS[2]


def corners():
    # 取 cut_theme.gd 的 slab 普通键左上刀、第三式的右上刀与左下刀。
    # 切口大小适应方形图标，保留一个长坡和三个不同方向的短坡。
    k = 2.1
    return press.points([(0, k), (2*k, 0), (32-k, 0), (32, 1.7*k), (32, 32-k),
                         (32-1.4*k, 32), (k, 32), (0, 32-k)])


def plank(n):
    parts, cuts, _ = board_parts()
    if n <= 32:
        return xml(parts[0])
    # 横向压短板身时，边缘的缺口也按相近的倍率压浅，保留板头直切的读法。
    edge = press.poly(parts[0].get("d")).exterior.coords
    face = []
    for x, y in edge:
        if y < 5:
            y *= .28
        elif y > 106:
            y = 135 + (y - 135) * .28
        face.append((x, y))
    board = p(press.points(face))
    if n >= 128:
        board += scaled(xml(cuts[0][0]), 54, 36, 2.27, .42)
        board += scaled(xml(cuts[1][0]), 199, 47, 1.6, .51)
    return board


def slant(plan, n):
    body = plank(n)
    x, y = plan.low
    angle = degrees(atan2(plan.high[1] - y, plan.high[0] - x))
    length = dist(plan.low, plan.high)
    return label(scaled(body, x, y, length / 1490, plan.thick / 135, angle, -745, 66), "slant")


@lru_cache(None)
def vessel():
    head, _, body = ET.fromstring(tableau.dipper(False, "count"))[0]
    for node in head.iter():
        if node.get("fill"):
            node.set("fill", K)
    return xml(head), body[0].get("d"), body[1].get("d"), body[-3:]


def gauge(n):
    # 从战斗母版的最下格取刻度刀，放宽到小号也能辨认。响橙只点在新水线上。
    marks = vessel()[-1]
    out = ""
    for i, y in enumerate((161, 116, 71), 1):
        if i == 3 and n >= 256:
            paint = label(scaled(xml(marks[1][1]), 30, y, 0.46, 0.39, ax=-38, ay=74), "strike")
        else:
            paint = scaled(xml(marks[0][1]), 62, y, 0.80, 2.25, ax=54, ay=134)
        out += g(paint, a=f'data-notch="{i}"')
    return out


def bucket(plan, n):
    cx, y, w, h = plan.bucket
    loop, shell, cavity, _ = vessel()
    sx, sy = w / 280, h / 215
    handle = scaled(loop, cx, y, sx, sy * 1.18) if plan.roof else ""
    if n >= 128:
        handle = label(scaled(arch(), cx, y, 0.0152, 0.0127, plan.lean - 5, 524, 912), "handle")
    # 收紧内腔，缩到 16 后留下可见的黑壁。斗翻动时内水仍是水平的。
    cavity = cavity.replace("-102 16H54", "-91 24H66").replace("L45 190L-56 191L-77 177L-91 118",
                                                               "L55 182L-54 181L-67 169L-82 118")
    delta = 140 * tan(radians(plan.lean)) * sx / sy
    line = plan.level
    wet = press.points([(-140, line + delta), (140, line - delta), (140, 210), (-140, 210)])
    rim = p("M-143 -10L-91 -13L133 -12L149 -4L144 25L119 28H-148Z")
    bowl = p(shell) + rim + p(cavity, P) + clip(p(wet, B), cavity, "scoop")
    if n >= 48:
        bowl += gauge(n)
    return label(handle + scaled(bowl, cx, y, sx, sy, plan.lean), "bucket")


def water(n):
    # 海面小号落整像素。大号取母版露在斗外的水纹，撤去正好顶着斗底的两刀。
    if n < 256:
        return label(box(-1, round(n * 21 / 32) * 32 / n, 34, 13, B), "water")
    waves = ET.fromstring(g(tableau.sea()))
    ocean = xml(waves[0], waves[1], *waves[4:])
    return label(scaled(ocean, 0, 21, 32/1920, 11.3/153, ay=927), "water")


def picture(plan, n=32):
    body = box(-1, -1, 34, 34, P) + water(n) + slant(plan, n) + bucket(plan, n)
    if n >= 256:
        body += label(scaled(tableau.intake(True), 0.44, 18.97, 0.038, 0.033, ay=862), "splash")
    return press.make(scaled(clip(body, corners(), "corners"), 0, 0, n/32), n, n, 'data-kind="promo-icon"')


def mark(n):
    return picture(WINNER, n)
