"""粗刻小图的共用形状。每个印记以 (50, 50) 为心、约一百为宽，部件取自物品形状表。"""

import sys
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = ROOT / "assets/art/marks"
ITEMS = HERE.parent / "items"
sys.path.insert(1, str(ITEMS))

import parts
from press import B, K, P, U, V, beam, box, g, make, p, put, raster


def at(body, x=50, y=50, size=100, tilt=0, flip=False):
    """缩放、旋转绕本地中心进行，翻面仍保留刀口。"""
    if flip:
        body = g(body, "translate(100 0) scale(-1 1)")
    return put(g(body, "translate(-50 -50)"), x, y, size / 100, tilt)


@lru_cache(maxsize=128)
def centered(body):
    """零件接缝作原点的版，转成按可见形状中心排布的版。"""
    x1, y1, x2, y2 = raster(make(put(body, 400, 400), 800, 800)).getbbox()
    z = 100 / max(x2 - x1, y2 - y1)
    return put(body, 50 + z * (400 - (x1+x2)/2), 50 + z * (400 - (y1+y2)/2), z)


def white(d):
    return p(d, P)


def plum(d):
    return p(d, U)


def moss(d):
    return p(d, V)


def wet(d):
    return p(d, B)


def invert(body):
    """翻成木板上的阴刻。纸白和墨互换，细小的垫色形也要挖开。"""
    for ink in (K, U, V):
        body = body.replace(ink, "@cut")
    return body.replace(P, K).replace("@cut", P)


# 保留母版的平角、环刀、拉丝、气泡。缩到不足 20 像素时只留一处主特征。
SQUARE = p("M3 7L17 2L93 3L98 12L97 84L93 97L7 98L2 91L2 70L24 65L3 62Z")
BALL = (p("M2 46L7 24Q29 -9 67 5Q101 17 97 57L89 75Q67 109 26 92Q2 80 2 46Z")
        + white("M17 47Q24 13 62 22Q84 30 78 57Q72 78 46 78L62 61Q75 36 49 35Q35 31 17 47Z"))
SOFT = (plum("M0 73L7 65L21 63Q32 62 31 39L23 35L18 51L10 53L6 44L9 28L17 19L41 16"
             "L53 24Q62 48 77 51L91 55L100 71L95 79L67 78L47 83L15 81Z")
        + white("M39 32Q52 46 46 61L29 69L37 55ZM53 50L72 66L55 67Z"))
AIR = (moss("M8 55L92 53L85 70L57 78L25 74Z")
       + p("M2 44L22 35Q44 11 81 33L98 39L96 59L83 65L71 64L62 70L27 68L12 59L3 59Z")
       + white("M13 46L26 42Q47 23 74 40L88 46L84 55L71 54L56 61L30 59L23 51L13 52Z"))
DROP = (p("M49 0L76 42Q103 91 52 99Q9 96 19 53Z")
        + wet("M49 23L66 49Q84 84 52 88Q23 87 31 56Z"))
FLOOD = (p("M0 49L23 33L34 46L46 47L64 26L83 44L100 35L96 67L63 71L12 69Z")
         + wet("M4 57L22 45L30 55L51 56L65 39L82 54L97 46L96 67L63 71L12 69Z"))
SPRAY = (p("M36 57L6 41L3 25L20 27ZM57 51L73 21L87 15L89 29ZM49 34L38 17L45 0L54 7Z")
         + at(FLOOD, 50, 74, 98))

# 动词。推用一只带腕带的斜掌，敲用偏锤，钉保留钉帽，变用折回的刨花，劈用楔尖和两瓣。
PUSH = centered(parts.PALM)
HAMMER = (p("M38 29L60 24L67 91L41 99Z") + p("M4 10L47 5L78 9L98 3L97 45L81 41L17 47L3 40Z")
          + moss("M39 7L59 6L63 43L42 44Z") + white("M9 17L35 15L16 24Z"))
NAIL = (p("M6 8L91 3L96 25L65 29L58 72L45 99L35 72L34 30L8 32Z")
        + moss("M40 41L62 36L61 49L39 54Z"))
WEDGE = (p("M21 5L79 2L52 66Z") + plum("M2 36L25 36L44 78L39 97L2 91ZM79 33L97 31L99 90L60 94L60 79Z"))
CHANGE = p("M0 73Q2 14 58 24L58 3L99 46L56 85L58 60Q22 48 0 73Z")
ARROW = p("M1 37L59 35L57 9L100 49L58 88L58 62L0 65Z")
THUD = p("M33 88L3 58L26 46L7 15L51 42L69 4L72 42L98 35L74 88Z")
RIVET = p("M21 2L81 3L99 40L82 90L30 99L1 72L3 27Z")
BELL = (p("M15 61L22 26Q37 7 41 17L45 1L60 2L62 17Q80 17 82 47L86 59L99 69L96 82L2 84L0 69Z")
        + plum("M35 79L68 75L65 92L50 100L36 93Z") + white("M32 57L36 26L46 22L43 50Z"))
DIPPER = (p("M1 8L98 4L94 88L74 98L12 95Z") + white("M14 20L85 17L85 83L24 82Z")
          + wet("M17 56L42 62L83 54L85 83L24 82Z") + p("M6 38L38 36L39 46L7 48ZM11 64L40 62L44 72L11 76Z"))
VIAL = (p("M19 1L80 2L82 26L71 29L74 42L97 62L94 88L75 98L23 97L4 87L5 61L28 38L30 27L19 24Z")
        + white("M31 12L68 12L67 18L58 20L61 49L81 67L79 82L22 82L19 66L41 45L42 17L31 17Z"))
LIP, LID, GOO, EAR, PIN, CLACK, ROLLER = map(centered, (
    parts.LIP, parts.CAP, parts.GOO, parts.EAR, parts.PIN, parts.CLACK, parts.ROLLER))
RIM, POINT, SPOUT, INLET, TENON, DOME = map(centered, (
    parts.RIM, parts.POINT, parts.SPOUT, parts.INLET, parts.TENON, parts.DOME))
BIND = centered(parts.BIND)
LOOP = centered(parts.LOOP)
