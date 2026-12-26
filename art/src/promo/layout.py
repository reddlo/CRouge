"""以支点为原点排物件。板和块一起转，吊斗保持铅直，海面和远板不跟着转。"""

from dataclasses import dataclass

from plates import (P, box, put, scaled, load, timber, empty_arch,
                    air, dipper, point, sea, fulcrum, distant, cloud, clothes, letters, wordmark)
from press import make
from racks import HEAVY, LIGHT, PADDED, HIGH, SHORT, LOW, rack


@dataclass(frozen=True)
class Layout:
    name: str
    w: int
    h: int
    pivot: tuple
    heavy: float
    light: float
    hero: float
    support: tuple
    level: int
    sunken: tuple
    distant: tuple
    left: tuple
    right: tuple
    word: tuple
    loads: tuple = (1, 1, True)
    gust: float = 0.73
    rail: float = 817
    stand: float = 0


def nameplate(plan):
    mode, *args = plan
    if mode == "beam":
        return wordmark(*args, color=P)
    if mode == "loose":
        return wordmark(*args)
    if mode == "standing":
        return letters(args)
    raise ValueError(mode)


def beam_plate(view):
    x, y, angle, z, depth = view.pivot
    cut = view.word[0] == "beam"
    b = air(depth, view.gust) + timber(depth, cut)
    b += load(*view.loads) + put(empty_arch(view.hero), view.stand, -2)
    if cut:
        b += nameplate(view.word)
    return put(b, x, y, z, angle)


def anchors(view):
    x, y, angle, z, depth = view.pivot
    line = (29 + min(68 * (depth - 1), 24)) * z
    left = point(x, y, angle, -view.rail * z, line)
    right = point(x, y, angle, view.rail * z, line)
    return left, right


def bowls_on(view):
    left, right = anchors(view)
    return dipper(False, *left, view.heavy, view.level) + dipper(True, *right, view.light, view.level)


def compose(view):
    w, h = view.w, view.h
    x, y, angle, z, depth = view.pivot
    b = box(-2, -2, w + 4, h + 4, P)
    b += cloud(*view.sunken) + distant(*view.distant)
    draw = rack if view.word[0] == "beam" else clothes
    b += draw("heavy", *view.left) + draw("light", *view.right)
    if view.word[0] != "beam":
        b += nameplate(view.word)
    sx, sy = view.support
    cx, cy = point(x, y, angle, z * view.stand, 0)
    b += fulcrum(cx, cy + z * (131 * depth), sx, sy)
    b += sea(w, h, view.level) + beam_plate(view) + bowls_on(view)
    return b


def artwork(view, width, height):
    # 除四舍五入误差外各档实际画布与交付尺寸同比。没有把横画硬拉成竖画。
    if abs(view.w * height / width - view.h) > 0.51:
        raise ValueError(f"{view.name} 画幅不对")
    body = scaled(compose(view), 0, 0, width / view.w, height / view.h)
    return make(body, width, height, f'data-kind="promo" data-layout="{view.name}"')


HANG = Layout(
    "hang", 1920, 1080, (973, 594, -12, 0.937, 1.1), 1.304, 1.07, 0.384,
    (0.9, 1.86), 906, (1605, 87, 0.73, 0.51), (1257, 827, 0.78),
    (37, 365, 664, 81, 99, 0), (1295, 117, 590, 93, 118, 1),
    ("loose", 555, 171, 245, -4), (0.657, 0.89, True), stand=71)
STAMP = Layout(
    "stamp", 1920, 1080, (972, 451, -13, 0.939, 2.38), 1.62, 1.093, 0.456,
    (0.87, 1.32), 865, (884, 122, 0.406, 0.891), (1286, 805, 0.699),
    (31, 45, 791, HEAVY), (1204, 41, 680, LIGHT),
    ("beam", -4, 149, 241, 0), (0.986, 0.73, True, -498, 527), 0.68, 801, 114)
TOWER = Layout(
    "tower", 1920, 1080, (1001, 554, -14, 0.919, 1.13), 1.35, 1.02, 0.413,
    (1.05, 1.88), 905, (1334, 59, 1.1, 0.56), (1212, 820, 0.805),
    (671, 57, 584, 126, 124, 1), (1340, 40, 534, 91, 108, 2),
    ("standing", (171, 177, 317, -4), (445, 158, 213, 7),
     (162, 462, 289, -6), (416, 395, 244, -3)), (0.54, 0.83, True), stand=43)


POSTER = Layout(
    "poster", 1200, 1800, (615, 1142, -28, 0.61, 2.82), 1.29, 0.84, 0.752,
    (0.66, 1.66), 1542, (168, 346, 0.826, 1.52), (817, 1495, 0.445),
    (45, 413, 1089, HEAVY), (519, 71, 634, LIGHT),
    ("beam", 22, 176, 262, 0), (1.62, 0.698, False, -459, 557), 0.81, 801, 51)

HEADER = Layout(
    "header", 1920, 897, (972, 380, -10.6, 0.943, 2.21), 1.389, 0.984, 0.389,
    (0.91, 1.1), 751, (815, 97, 0.55, 0.63), (1303, 696, 0.699),
    (30, 39, 700, PADDED), (1241, 31, 633, HIGH),
    ("beam", -28, 139, 212, 0), (0.881, 0.63, True), 0.582, 810, 110)

MAIN = Layout(
    "main", 1920, 1100, (962, 460, -15, 0.952, 2.48), 1.617, 1.124, 0.48,
    (0.948, 1.32), 900, (835, 155, 0.486, 0.88), (1290, 827, 0.728),
    (40, 52, 737, HEAVY), (1222, 37, 664, LIGHT),
    ("beam", -3, 156, 247, 0), (1.03, 0.67, True, -498, 536), 0.724, 787, 106)

LIBRARY = Layout(
    "library", 1200, 1800, (622, 1160, -24, 0.608, 2.808), 1.287, 0.804, 0.783,
    (0.723, 1.75), 1554, (1028, 260, 0.91, 1.13, True), (861, 1495, 0.391),
    (44, 400, 962, PADDED), (46, 64, 632, HIGH),
    ("beam", 34, 176, 250, 0), (1.599, 0.62, False, -468, 567), 0.84, 777, 76)

HERO = Layout(
    "hero", 1920, 1082, (972, 473, -11.75, 0.944, 2.39), 1.666, 1.141, 0.458,
    (0.81, 1.39), 888, (883, 108, 0.528, 0.89), (1264, 813, 0.764),
    (34, 49, 781, HEAVY), (1191, 41, 691, LIGHT),
    ("beam", 0, 151, 241, 0), (0.936, 0.685, True, -498, 527), 0.66, 787, 97)

SMALL = Layout(
    "small", 1920, 723, (960, 307, -8, 0.946, 1.79), 1.112, 0.901, 0.327,
    (0.68, 0.91), 624, (789, 86, 0.51, 0.552), (1248, 566, 0.722),
    (41, 30, 615, SHORT), (1234, 26, 635, LOW),
    ("beam", -71, 112, 190, 0), (0.645, 0.57, True), 0.475, 832, 135)

PRINTS = (
    (STAMP, 3840, 2160), (POSTER, 1200, 1800), (HEADER, 920, 430),
    (MAIN, 1232, 706), (LIBRARY, 600, 900), (HERO, 1438, 810), (SMALL, 462, 174),
)
