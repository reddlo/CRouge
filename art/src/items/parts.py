"""可随承力结构摆放的刀版局部。坐标零点是构件接缝。"""

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
STYLE = ROOT / "art/style"
# 本目录和母版都含 build.py，本线脚本始终先于母版解析。
sys.path.insert(1, str(STYLE))

from press import P, U, V, box, g, make, p, put, raster

# 上口宽约 200。下口以开口正中为原点。部件按物件尺寸放大或嵌进本体。
LIP = p("M-107 12L-99 -31L-57 -37L-42 -9L36 -13L60 -41L109 -38L99 16L16 26Z", U)
LIP += p("M-54 -21L-7 -18L49 -24L29 3L-32 8Z", P)
LATCH = p("M-15 -53L25 -50L35 30L-10 34Z", V)
EAR = p("M14 -34L-62 -49L-93 -83L-132 -74L-128 59L-96 73L-69 38L16 29Z")
EAR += p("M-125 -40L-93 -27L-84 21L-119 32Z", U)
PIN = p("M-42 8L8 -61L-13 -80L17 -112L92 -56L61 -19L41 -27L4 25Z")
PIN += p("M-18 -38L50 3L31 31L-37 -7Z", V)
ROLLER = p("M-111 13L-112 -47L-68 -39L-44 -6L51 -9L85 -54L119 -51L99 25Z", U)
ROLLER += p("M-63 -64L-50 -101Q-19 -133 26 -119L56 -90L53 -48Q37 -14 -13 -16L-49 -29Z")
CLACK = p("M-36 -71L31 -73L16 -59L21 -8L43 15L29 42L-34 39L-41 19L-13 -17L-15 -58Z")
CLACK += p("M-48 -78L35 -82L45 -59L-43 -49Z", V)
BALL = p("M-68 -18L-61 -56L-28 -76L13 -79Q78 -66 70 8L46 49L1 65L-41 53L-63 26Z")
TENON = p("M-91 -28L92 -26L77 42L-68 44L-86 26Z")
GOO = p("M-110 -26L88 -30L62 1Q35 8 45 83L22 108L-6 97L-18 25L-56 11L-62 49L-86 60L-101 45Z", U)
DOME = p("M-121 9Q-104 -90 -6 -88Q103 -96 125 13L84 58L51 33L69 10Q60 -40 -3 -43Q-72 -40 -82 20Z", V)
SPOUT = p("M-33 -56L63 -62L129 -112L185 -93L217 -39L144 -29L73 21L-17 50Z")
SPOUT += p("M98 -79L148 -113L176 -100L191 -77L147 -82L127 -54Z", V)
SPOUT += p("M152 -68L203 -62L213 -42L183 -41Z", P)
PALM = p("M-112 -61L7 -62L57 14L123 39L110 76L-49 50Z")
PALM += p("M-85 -40L-60 -49L-6 47L-39 41Z", V)
RIM = p("M-19 -24L29 -55L51 -131L99 -123L106 -28L70 29L-32 27Z")
POINT = p("M-48 -45L45 -39L27 6L2 120L-33 20Z")
CAP = p("M-167 13L-155 -44L-72 -53L113 -58L168 -38L172 14L133 21L114 -9L-110 -7L-133 26Z")
CAP += p("M-121 -27L119 -37L130 -17L-109 -11Z", U)
INLET = p("M-23 -86L-105 -129L-143 -116L-116 -42L-92 10L4 23L28 -31L-77 -39L-93 -71Z")
INLET += p("M-135 -106L-115 -56L-67 -43L-82 -76Z", V)
LOOP = p("M-84 27L-86 -68L-55 -105L2 -126L70 -102L91 -53L79 28ZM-40 -26L-33 -65L5 -77L42 -55L41 -19L10 -7L-23 -9Z")
BIND = p("M-114 -58L120 -33L105 11L-124 -13Z", U) + p("M-108 17L115 -18L126 4L-107 48Z", V)


def plate():
    rail = p("M-162 -2L-82 0L3 -8L161 -4L157 48L-157 53Z")
    foot = p("M-153 -58L152 -53L145 -5L-151 4Z")
    flank = p("M-15 -84L98 -97L104 72L-22 86Z")
    rows = (
        (rail + LIP, rail + LIP + LATCH, flank + EAR, rail + PIN, rail + ROLLER,
         rail + put(CLACK, -53, -52) + put(CLACK, 57, -57)),
        (foot + BALL, foot + TENON, foot + GOO, put(foot, 0, 60) + DOME,
         put(flank, -129, 0) + put(SPOUT, -36, 19), foot + PALM),
        (foot + put(RIM, 77, -14) + put(g(RIM, "scale(-1 1)"), -83, -19, 0.85), foot + POINT,
         put(rail, 0, 31) + CAP, flank + INLET, rail + LOOP, flank + BIND),
    )
    body = box(0, 0, 1380, 564, P)
    for y, row in enumerate(rows):
        for x, part in enumerate(row):
            body += put(part, 115 + 230 * x, (113, 271, 476)[y], 0.49)
    return make(body, 1380, 564)


def save_plate():
    base = HERE / "sheets/parts"
    base.parent.mkdir(exist_ok=True)
    svg = plate()
    base.with_suffix(".svg").write_text(svg, encoding="utf8", newline="\n")
    raster(svg).save(base.with_suffix(".png"))


if __name__ == "__main__":
    save_plate()
