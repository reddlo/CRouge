"""板面朝外，右边留一截断茬。阴刻主图和作用同在一面，不另贴角标或字。"""

from functools import lru_cache

from pressmarks import (AIR, BALL, CHANGE, DROP, HAMMER, LID, NAIL, POINT, PUSH, SOFT, SQUARE,
                        WEDGE, at, invert, make, moss, p, plum, put, raster, white)

# 沿木纹断，断头处留叉。根、身、梢的径向差异只影响板边，主刻口不能变形。
STOCK = (
    ("M0 11L48 7L95 9L101 18L96 44L83 48L98 50L100 85L66 90L5 93L1 76L9 68L1 69Z",
     "M3 75L33 84L99 81L98 89L12 95L3 88Z", "M6 12L27 12L9 16ZM33 87L90 84L77 88Z"),
    ("M3 7L64 8L98 5L97 41L88 39L99 47L96 87L67 93L1 87L3 45L13 42L1 39Z",
     "M3 77L95 80L91 91L53 95L1 89Z", "M9 82L39 85L23 88ZM56 85L86 83L79 88Z"),
    ("M0 15L13 9L99 6L103 29L94 43L100 46L99 81L86 89L21 92L2 87L7 63L2 51Z",
     "M1 86L92 80L99 87L78 94L14 96Z", "M12 88L58 86L21 92ZM6 31L9 16L11 24Z"),
    ("M3 9L78 5L98 16L95 42L83 44L97 51L101 87L66 93L4 91L-1 76L9 75L1 67Z",
     "M2 79L55 81L99 80L96 91L45 96L8 93Z", "M8 86L52 88L29 91ZM63 87L91 83L76 89Z"),
    ("M7 7L91 12L101 29L96 46L100 61L95 91L23 92L0 89L4 51L13 46L3 45Z",
     "M2 82L80 84L97 80L95 91L28 96L0 89Z", "M11 87L78 88L29 91ZM77 17L92 18L94 27Z"),
    ("M1 10L98 8L101 31L92 44L98 46L95 92L9 94L4 72L0 57L8 41L1 40Z",
     "M7 79L54 84L97 80L94 92L36 97L9 94Z", "M18 85L49 89L26 90ZM85 13L95 18L92 34Z"),
    ("M0 23L7 8L97 7L98 25L84 30L95 35L99 79L86 93L7 85L9 60L1 56Z",
     "M1 80L92 84L96 91L21 97L2 91Z", "M14 85L76 87L54 92ZM70 13L90 10L87 18Z"),
    ("M9 7L94 11L100 28L96 50L101 66L98 88L42 93L7 85L2 40L19 35L0 32Z",
     "M6 86L16 79L71 82L99 76L94 93L29 96Z", "M34 85L79 84L88 81L78 89ZM6 28L10 14L15 24Z"),
    ("M-1 13L17 10L25 5L97 8L94 37L86 42L100 46L97 80L87 89L8 94L2 80L6 69Z",
     "M6 79L45 85L94 77L97 86L42 97L9 93Z", "M8 18L25 13L17 18ZM16 84L41 90L33 93Z"),
    ("M4 8L92 9L102 15L92 34L98 41L96 88L28 94L0 82L6 55L16 51L3 49Z",
     "M5 78L65 83L97 80L98 95L45 91L25 97Z", "M38 85L84 86L51 89ZM22 14L40 11L25 16Z"),
    ("M1 7L102 12L99 32L86 36L96 37L102 75L91 92L18 85L0 73L7 45Z",
     "M2 85L23 79L98 85L96 94L8 97Z", "M28 84L81 88L63 91ZM8 37L5 13L14 14Z"),
    ("M5 14L41 6L97 10L101 25L93 33L97 54L99 94L12 91L0 78L11 73L1 72Z",
     "M4 83L58 80L100 86L89 95L14 96Z", "M8 87L53 83L42 89ZM67 90L81 86L89 90Z"),
)
# 一端是木纹，一端是动作。四种形按块本身刻，敲用锤，变用折回来的刨花，劈开用两侧裂开的楔。
VERBS = {
    "推": PUSH, "敲": HAMMER, "钉": NAIL, "变": CHANGE, "劈": WEDGE, "气": AIR,
    "圆": BALL, "方": SQUARE, "软": SOFT, "水": DROP, "尖": POINT, "盖": LID,
}


@lru_cache(maxsize=160)
def fit(body, cx, cy, width, height):
    bounds = raster(make(put(body, 100, 100, 2), 400, 400)).getbbox()
    if not bounds or min(bounds) <= 0 or max(bounds) >= 400:
        raise ValueError("板面刻口越出预排区")
    x, y, r, b = bounds
    z = min(width / (r-x), height / (b-y))
    return put(body, cx + z * (100 - (x+r)/2), cy + z * (100 - (y+b)/2), 2*z)


def carve(symbol, edge, grain):
    # 两面自然反切，纹路随木料走，图不镜像。长板容纳平展的器物，厚板留给立着的器物。
    plank, base, nick = STOCK[(grain + grain//12 * 5) % len(STOCK)]
    lower = (plum if grain % 5 else moss)(base)
    wood = p(plank) + lower + white(nick)
    if edge:
        main = fit(invert(symbol), 41, 46, 61, 64)
        action = fit(invert(VERBS[edge]), 84, 64, 21, 23)
    else:
        main = fit(invert(symbol), 50, 46, 76, 65)
        action = ""
    tilt = (0, -3, 2, 4, -1, -2, 3)[(grain + grain//12 * 3) % 7]
    return at(wood + main + action, tilt=tilt)


def plate(entries):
    return {key: (name, carve(figure, edge, i)) for i, (key, (name, figure, edge)) in enumerate(entries.items())}
