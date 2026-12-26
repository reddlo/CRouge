"""由导出件拼版。额外的 720p 样张直接使用实战占格倍率。"""

from items import FULL, PILOT, TIERS, file_stem, icon
from PIL import Image
from press import ROOT, K, P, U, box, clip, export, p, place, put, shade, source, tx
from residents import HANDLE, NAMES
from tableau import mount


def inset(name, key, x, y, w, h):
    with Image.open(ROOT / (name + ".png")) as a:
        bbox = a.getbbox()
    return place(source(name, key), bbox, x + w / 2, y + h / 2, w, h)


def minis():
    b = box(0, 0, 1360, 1648, P) + shade(box(0, 0, 1360, 1648), 0.095)
    b += tx("720", 57, 86, 67) + tx("小尺寸", 207, 82, 49)
    for x in [62, 740]:
        b += tx("有刀痕", x + 160, 170, 35, K, align="center") + tx(
            "无刀痕", x + 445, 170, 35, K, align="center"
        )
        b += box(x, 191, 547, 6)
    for j, (a, tier) in enumerate(PILOT):
        x = 56 + (j // 8) * 680
        y = 286 + (j % 8) * 178
        b += tx(str(j + 1).zfill(2), x, y + 7, 26, U)
        for k in [0, 1]:
            X, Y, z = mount(a, 120, y * 1.5, (x + 160 + 285 * k) * 1.5, 218)
            X, Y, z = X / 1.5, Y / 1.5, z / 1.5
            b += put(
                icon(a, "mini" + str(j) + "k" + str(k), i=tier, small=bool(k)), X, Y, z
            )
    export("small", b, 1360, 1648)


def sheet():
    w = 2320
    h = 6412
    b = box(0, 0, w, h, P) + shade(box(0, 0, w, h), 0.055)
    b += (
        tx("沉的那头", 70, 157, 130, tracking=-4)
        + tx("提手", 2229, 139, 77, U, align="right")
        + inset("characters/handle-idle", "sign", 1950, 74, 82, 72)
    )
    b += p("M66 199L2254 187L2231 207L84 214Z")
    for i, (pose, title) in enumerate(
        zip(HANDLE, ("平常", "捎着东西", "高了一晚", "最后"))
    ):
        x = 70 + i * 551
        b += inset(
            "characters/handle-" + pose, "player" + str(i), x + 12, 251, 484, 410
        )
        b += tx(title, x + 254, 735, 43, K, align="center")
    b += box(69, 776, 2177, 6)
    top = b
    b = ""
    chars = ["垫子", "一堆", "倒倒", "浅浅", "封口"]
    for i, (key, fn, alt) in enumerate(NAMES):
        x = 61 + 443 * i
        for row, pose in enumerate(["idle", alt]):
            b += inset(
                "characters/" + key + "-" + pose,
                "p" + str(i) + str(row),
                x + 7,
                247 + row * 328,
                385,
                297,
            )
        b += tx(chars[i], x + 194, 953, 41, K, align="center")
    b += box(69, 1000, 2177, 8)
    for i, (a, j) in enumerate(PILOT):
        x = 72 + 274 * (i % 8)
        y = 1043 + 285 * (i // 8)
        b += inset("items/" + file_stem(a, j), "item" + str(i), x + 12, y, 201, 184)
        b += tx(
            a.label + (" · 沉" if i == 1 else ""),
            x + 113,
            y + 233,
            33,
            K,
            align="center",
        )
    b += box(63, 1616, 2193, 6)
    for i, name in enumerate(FULL):
        for j, t in enumerate(TIERS):
            b += inset(
                "items/" + name + "-" + t,
                "tier" + str(i) + str(j),
                72 + 740 * i + j * 168,
                1670,
                144,
                166,
            )
            b += tx("薄厚实沉"[j], 143 + 740 * i + j * 168, 1892, 34, K, align="center")
        if i != 2:
            b += box(777 + 740 * i, 1682, 5, 180, U)
    b += box(62, 1950, 2196, 5)
    for i, n in enumerate(["square", "round", "soft", "air"]):
        for j, size in enumerate(["s", "m", "l"]):
            # 保留小中大的比例和共同基线。
            name = "blocks/" + n + "-" + size
            b += put(
                source(name, "b" + str(i) + str(j)),
                51 + 554 * i + [0, 151, 350][j] - 51,
                2010,
                0.205,
            )
    for i, k in enumerate(
        ["round-merge", "soft-round", "air-lift", "square-stack", "sinking", "split"]
    ):
        b += inset("blocks/" + k, "combo" + str(i), 103 + i * 360, 2292, 260, 210)
    b += box(62, 2550, 2196, 4)
    b += put(
        clip(source("ui/battle", "main"), "M0 0H1920V1080H0Z", "mainPane"),
        64,
        2580,
        2192 / 1920,
    )
    for j, n in enumerate(
        [
            "ui/battle-count",
            "ui/battle-spill",
            "scenes/yard",
            "scenes/crossing",
            "ui/shop",
            "font/specimen",
        ]
    ):
        x = 65 + (j % 2) * 1108
        y = 3840 + (j // 2) * 637
        b += box(x - 3, y - 3, 1086, 614, K) + put(
            clip(source(n, "panel" + str(j)), "M0 0H1920V1080H0Z", "window" + str(j)),
            x,
            y,
            1080 / 1920,
        )
    b += p("M66 5776L2254 5772L2231 5789L84 5785Z")
    export("sheet", top + put(b, 0, 565), w, h)


if __name__ == "__main__":
    minis()
    sheet()
