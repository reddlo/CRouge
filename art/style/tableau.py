"""架子始终水平，所有承重物随板转。战斗和商店共用吊点。"""

from functools import lru_cache

from blocks import air, ball, square, square_stack, sticky
from items import bench, boat, bucket, egg, fruit, icon, jar, stone, tap
from press import (
    B,
    K,
    P,
    R,
    U,
    V,
    beam,
    box,
    cuts,
    export,
    make,
    p,
    put,
    raster,
    shade,
    tx,
)


@lru_cache(None)
def fit(a):
    return raster(make(icon(a, "fit", small=True)), 512).getbbox()


def mount(a, step, cy, cx, maxh):
    l, t, r, b = [x * 2 for x in fit(a)]
    z = min((step * a.slots - 13) / (r - l), maxh / (b - t))
    return cx - 512 * z, cy - (b + t) * z / 2, z


def rope(x, y, bottom):
    return beam(x, y, x, bottom, 7) + p(f"M{x - 10} {bottom - 17}h21v19h-21Z")


def rain(x, y, length, count=3):
    a = ""
    for j, (dx, L, wait) in enumerate([(-17, 0.54, 4), (0, 0.79, 0), (16, 0.42, 11)]):
        if j >= count:
            break
        h = max(19, L * length)
        a += put(p(f"M-2 {-h}L2 {-h - 6}L6 -8L4 1L-3 3L-5 -3Z", B), x + dx, y - wait)
    return a


def rack(items, key, x, y, step, cy, maxh, team, active=None, wet=True):
    b = p(f"M{x - 9} {y - 12}l{step * 7 + 16} -3l-4 30l{-step * 7 - 4} 1Z")
    for i in range(7):
        m = x + (i + 0.5) * step
        b += p(f"M{m - 15} {y - 13}h30l-2 17h-26Z", team) + box(m - 4, y - 13, 8, 12, P)
    running = 0
    event = ""
    for i, (a, level) in enumerate(items):
        cx = x + (running + a.slots / 2) * step
        running += a.slots
        X, Y, z = mount(a, step, cy, cx, maxh)
        hx, hy = X + a.hook[0] * z, Y + a.hook[1] * z
        mx, my = X + a.mouth[0] * z, Y + a.mouth[1] * z
        b += rope(hx, y + 7, hy + 6)
        art = put(
            icon(a, key + str(i), small=True, level=level, empty=a == active), X, Y, z
        )
        if a == active:
            event = (
                put(
                    p(
                        "M-126 -67L-83 -86L109 -79L135 -40L108 34L117 76L46 77L40 59L-47 52L-68 82L-112 83L-94 18L-124 3Z",
                        R,
                    )
                    + p(
                        "M-75 -103L-116 -135L-96 -146ZM64 -94L85 -147L105 -125ZM124 -74L157 -112L156 -88Z",
                        R,
                    ),
                    cx,
                    cy,
                )
                + rope(hx, y + 7, hy + 6)
                + art
            )
        else:
            b += art
        if wet:
            rx = mx + (a.rain_offset or (22 if abs(hx - mx) < 25 else 0))
            d = rain(
                rx, my - 5, min(72, max(16, my - y - 40)), 2 if a.slots == 1 else 3
            )
            if a == active:
                event += d
            else:
                b += d
    assert running == 7
    return b, event


def support():
    return (
        p(
            "M650 961L776 880L897 781L953 826L1023 797L1078 851L1185 899L1291 959L1051 958L1036 948L998 959Z"
        )
        + p("M817 917L903 849L981 867L1017 848L1102 914Z", P)
        + p("M873 900L1079 900L1102 914L817 917Z", B)
        + cuts((714, 944, -27, 85, 8), (1112, 903, 23, 96, 8))
    )


def battle(second=False):
    b = box(0, 0, 1920, 1080, P) + shade(box(0, 0, 1920, 1080), 0.107)
    b += p("M0 0H339L293 24L302 50L222 103L0 113Z", U) + p(
        "M1631 0H1920V106L1742 101L1675 64Z", V
    )
    b += tx("对面", 81, 80, 63, P) + tx("我", 1779, 80, 63, P)
    b += tx("第三晚", 692, 81, 48, K, align="center") + tx(
        "接满就落块　谁先沉满三声谁赢", 818, 78, 34, K, 750
    )
    b += cuts((521, 59, -2, 68, 8), (1342, 55, 3, 73, 8), c=K)
    left, focus = rack(
        [(boat, 679), (egg, 510), (fruit, 577), (bench, 392)],
        "opp",
        78,
        141,
        120,
        303,
        218,
        U,
        None if second else bench,
    )
    right, _ = rack(
        [(bucket, 584), (stone, 617), (tap, 475), (jar, 523)],
        "own",
        1002,
        141,
        120,
        303,
        218,
        V,
    )
    b += left + right + support()
    deck = p(
        "M-887 -4L-700 1L-644 -3L-454 0L-130 -1L47 -2L539 2L897 -1L886 33L899 75L853 84L890 99L879 132L622 137L589 129L250 138L118 132L-37 137L-192 129L-215 136L-756 139L-820 150L-896 133L-889 81L-901 63L-883 53Z"
    )
    deck += p(
        "M-512 104L-381 98L-420 108L-358 113L-494 114ZM148 56L431 44L393 54L489 58L365 68ZM589 99L819 86L686 112L714 103Z",
        U,
    )
    deck += cuts(
        (-575, 50, 0, 221, 16),
        (-518, 68, -2, 140, 8),
        (53, 96, 2, 204, 8),
        (633, 32, 0, 145, 8),
        (618, 46, 2, 66, 8),
    )
    # 熔接处让出承重缝，气顶在真正的下沿。
    deck += put(square_stack(), -575, -12, 0.44, -1) + put(square(2), -428, -12, 0.49)
    deck += put(ball(), -280, -11, 0.43)
    if not second:
        deck += p(
            "M-230 -116L-185 -89L-215 -96ZM-209 -78L-141 -65L-187 -61ZM-214 -49L-159 -35L-194 -34Z"
        )
    deck += put(sticky(), 566, -12, 0.61)
    deck += put(air(), 622, 125, 0.64)
    if second:
        deck += put(square(), -146, -10, 0.46)
    # 第一刀随板，第二刀单独在末尾落版。
    deck += p("M-840 4L-787 1L-817 56L-813 64L-865 115L-849 64L-858 54Z", P)
    b += put(deck, 960, 704, 1, -7)
    b += p(
        "M0 929L78 920L139 927L172 924L536 927L692 925L724 930L890 924L1300 928L1542 924L1773 929L1920 924V1080H0Z",
        B,
    )
    b += p(
        "M8 939L156 933L280 943L115 945ZM143 983L359 965L317 977ZM496 949L651 946L628 955ZM1176 947L1359 943L1291 956ZM1501 982L1742 959L1673 973Z",
        P,
    )
    b += p(
        "M0 910L9 863L38 887L50 851L86 918L126 922L183 893L177 910L278 898L238 919L118 940L0 933Z",
        B,
    )
    b += shade(box(0, 0, 1920, 1080), 0.08)
    if not second:
        b += (
            focus
            + put(square(0, True), 798, 561, 0.51)
            + p(
                "M752 389L771 416L772 392ZM797 389L804 417L817 388ZM851 393L832 418L860 399Z",
                R,
            )
        )
    else:
        b += put(
            p("M-761 4L-708 2L-735 50L-729 55L-790 110L-769 69L-781 61Z", R)
            + p(
                "M-779 -8L-811 -92L-779 -86L-762 -21ZM-735 -19L-730 -127L-701 -107L-720 -30ZM-695 -39L-667 -91L-657 -81L-682 -26ZM-787 39L-826 14L-784 13Z",
                R,
            )
            + p("M-746 -48L-775 -153L-738 -168L-713 -132Z", K),
            960,
            704,
            1,
            -7,
        )
    return b


if __name__ == "__main__":
    export("ui/battle", battle(), 1920, 1080)
    export("ui/battle-count", battle(True), 1920, 1080)
