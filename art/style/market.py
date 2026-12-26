"""摊子。标题转曲使用 CRougeCut，说明正文保留 Noto Sans SC 原字形。"""

from blocks import square
from items import bench, bottle, bucket, chest, fruit, icon, ladle, rooster, stone, tap
from press import K, P, R, U, V, box, cuts, export, p, put, shade, tx
from tableau import fit, rack


def goods(a, key, x, y, w, h):
    left, top, right, bottom = fit(a)
    z = min(w / (2 * (right - left)), h / (2 * (bottom - top)))
    return put(
        icon(a, key, small=True, empty=True),
        x - (left + right) * z,
        y - (top + bottom) * z,
        z,
    )


def shop():
    b = box(0, 0, 1920, 1080, P) + shade(box(0, 0, 1920, 1080), 0.082)
    b += tx("摊子", 73, 152, 100, tracking=-1) + tx(
        "第三天", 85, 219, 34, K, 680, tracking=5
    )
    b += p("M330 0H1920V20L1724 26L1167 19L923 30L613 19L331 29Z")
    b += cuts((437, 14, 0, 308, 8), (1302, 9, 0, 153, 8))
    b += p("M654 49L945 41L959 132L939 236L862 249L791 285L756 254L628 251Z", V)
    b += p(
        "M324 260L605 250L608 266L326 282ZM968 260L1284 255L1403 249L1514 256L1859 251L1852 274L966 278Z"
    )
    for j, (a, x, w, h) in enumerate(
        [
            (chest, 468, 216, 182),
            (bench, 793, 258, 167),
            (fruit, 1109, 227, 175),
            (tap, 1411, 252, 189),
            (ladle, 1726, 234, 182),
        ]
    ):
        b += goods(a, "top" + str(j), x, 146, w, h)
    b += p(
        "M68 327L139 302L930 308L964 302L1463 311L1461 564L1453 581L1465 607L1464 753L829 750L728 757L93 749L66 733Z"
    )
    b += p("M99 346L530 322L521 709L107 724Z", V)
    b += p("M551 326L1412 329L1443 340L1435 725L563 729L547 695L555 516L547 472Z", P)
    b += put(icon(bench, "featured", empty=True), 105, 307, 0.399)
    b += tx("冷板凳", 598, 432, 84, K, tracking=-1) + tx(
        "2 格 · 方 · 8 秒 · 厚", 1387, 418, 37, K, 740, "right"
    )
    b += p("M591 456L1381 447L1386 456L1007 460L857 457L593 464Z")
    b += tx("接满：落方 82 → 正下方", 600, 524, 39, K, 730)
    b += tx("己方高着时，每秒：下一块 +13", 600, 584, 39, K, 730)
    b += tx("肚里：空着", 600, 644, 39, K, 730)
    b += tx("越没人理，越有话说。", 600, 702, 31, K, 480)
    b += p("M1504 317L1847 305L1839 356L1848 369L1844 443L1500 451Z", R) + tx(
        "买下 6 块", 1673, 403, 55, K, align="center"
    )
    b += p("M1505 482L1843 478L1847 601L1515 609L1501 591Z") + tx(
        "再看一眼 1 块", 1674, 558, 40, P, align="center"
    )
    b += (
        p("M1511 635L1840 628L1844 751L1506 748Z")
        + p("M1522 649L1825 642L1828 735L1521 733Z", P)
        + tx("走了", 1671, 710, 52, K, align="center")
    )
    b += p("M0 796L322 790L363 785L1087 795L1296 789L1544 793L1920 780V1080H0Z", U)
    b += tx("我的架子", 75, 939, 48, P)
    b += p("M318 826L1221 815L1230 1048L1130 1044L1081 1052L315 1041Z", P)
    shelf, _ = rack(
        [(bottle, 592), (bucket, 620), (rooster, 487), (stone, 561), (stone, 676)],
        "mine",
        372,
        854,
        115,
        965,
        151,
        V,
        wet=False,
    )
    b += shelf
    b += put(square(), 1387, 979, 0.34) + put(square(1), 1392, 884, 0.219, 6)
    b += tx("14", 1472, 986, 154, P) + tx("块", 1674, 981, 61, P)
    return b


if __name__ == "__main__":
    export("ui/shop", shop(), 1920, 1080)
