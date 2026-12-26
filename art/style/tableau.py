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
    clip,
    cuts,
    export,
    g,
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
    # 同一个背凹和层压截面。板底压住了凹口，水线只掩掉最下面那一层。
    a = p(
        "M606 959L759 895L854 825L916 801L939 826L987 828L1017 811L1061 819L1164 940L1137 960Z"
    )
    a += p("M782 895L843 867L1064 868L1083 899Z", U)
    a += p("M766 907L1077 904L1094 919L733 920Z", P)
    a += p("M812 882L1069 880L1075 889L801 890Z")
    for x in [894, 929, 964, 999]:
        a += p(f"M{x} 849l10 -3l9 6l-3 9h-14Z", P, 'data-bore="seat"')
    return a


def carrying_board(phase):
    # 斗用销轴悬在板头，向下那只离海面更近。软团和气团始终跟着同一段。
    angle = 7 if phase == "spill" else -7
    deck = p(
        "M-745 -4L-700 1L-644 -3L-454 0L-130 -1L47 -2L265 2L351 -12L428 -15L526 2L746 -1L737 33L749 75L729 85L747 99L735 132L622 137L589 129L545 135L415 112L360 114L253 138L118 132L-37 137L-192 129L-215 136L-638 139L-687 146L-745 131L-739 81L-751 63L-733 53Z"
    )
    deck += p(
        "M-512 104L-381 98L-420 108L-358 113L-494 114ZM148 56L431 31L393 41L489 43L365 53ZM521 99L652 87L610 104L571 101Z",
        U,
    )
    deck += cuts(
        (-575, 50, 0, 221, 16),
        (-518, 68, -2, 140, 8),
        (53, 96, 2, 204, 8),
        (467, 26, 3, 155, 8),
        (518, 42, 1, 72, 8),
    )
    for side, color in [(-1, U), (1, V)]:
        plate = p("M608 6L739 4L760 32L747 82L752 126L635 134L619 94Z", color)
        plate += p("M646 36L684 28L721 52L716 86L687 103L648 91L638 61Z")
        plate += p("M659 47L681 42L700 56L699 81L670 84L655 68Z", color)
        deck += g(plate, f"scale({side} 1)")
    if phase == "spill":
        deck += (
            put(square(), -521, -12, 0.424, -1)
            + put(square(2), -504, -149, 0.322, 8)
            + put(square(1), -406, -226, 0.233, 29)
        )
    else:
        deck += put(square_stack(), -521, -12, 0.424, -1)
    deck += put(square(2), -377, -12, 0.475)
    deck += put(ball(), -228, -11, 0.43)
    if phase == "dip":
        deck += p(
            "M-178 -116L-132 -89L-163 -96ZM-157 -78L-89 -65L-135 -61ZM-162 -49L-107 -35L-142 -34Z"
        )
    else:
        deck += put(square(), -88, -10, 0.46)
    deck += put(sticky(), 249 if phase == "spill" else 322, -23, 0.552)
    deck += put(g(air(), "scale(1 .60)") if phase == "spill" else air(), 375, 129, 0.71)
    return put(deck, 960, 704, 1, angle)


def sea():
    return p(
        "M0 929L78 920L139 927L172 924L536 927L692 925L724 930L890 924L1300 928L1542 924L1773 929L1920 924V1080H0Z",
        B,
    ) + p(
        "M4 965L138 957L105 967ZM302 1024L553 1006L427 1027ZM478 949L651 946L628 955ZM1176 947L1359 943L1291 956ZM1387 1004L1569 980L1536 992ZM1754 1046L1880 1033L1897 1043Z",
        P,
    )


def dipper(own, phase):
    """156 像素宽的剖面，三格共用同一条水线。离水时连斗壁和刻字一同绕销翻转。"""
    spilling = not own and phase == "spill"
    immersed = own == (phase == "spill")
    counted = phase == "count" and not own
    side = -1 if own else 1
    team = V if own else U
    key = "right" if own else "left"
    x = 1746 if own else 174
    y = 818 if immersed else 642
    label = "我" if own else "对面"
    # 销、吊耳、斗体三者分开。标签缝在吊耳上，翻斗时不倒转。
    support = p(
        "M-118 8L-70 -61L-13 -91L42 -84L109 -23L151 -4L169 18L145 53L118 39L84 -7L32 -58L-11 -67L-59 -38L-90 9Z"
    )
    support += p("M-78 -69L-52 -101L47 -98L72 -45L-62 -37Z", team)
    support = g(support, f"scale({side} 1)") + tx(label, 0, -54, 39, P, align="center")
    if spilling:
        support = put(support, 25, -71) + p(
            "M-70 -74L-53 -84L-13 -11L-37 33ZM115 -69L140 -67L164 19L134 11Z"
        )
    wall = "M-136 -3L-102 -12L-56 -7L123 -9L137 1L130 31L120 37L108 189L95 213L-66 215L-99 193L-111 141L-125 29L-143 25Z"
    well = "M-102 16H54L45 190L-56 191L-77 177L-91 118Z"
    body = p(wall) + p(well, P)
    level = 2 if counted else 0
    if immersed:
        top = 74 if counted else 164
        body += clip(box(-118, top, 191, 202 - top, B), well, key + "Fill")
        if counted:
            body += clip(
                p("M-114 73H63V82H-97ZM-90 94L-28 91L-50 101L-91 100Z", P),
                well,
                key + "Skim",
            )
            body += clip(p("M-96 71L53 69L56 80L-94 80Z"), well, key + "Surface")
    body += p("M-130 24L-106 20L-88 149L-97 151L-110 128Z", team)
    # 短刻度从斗壁咬进剖面。橙版只印在正在填足的这一格。
    for i in (1, 2, 3):
        y0 = 190 - i * 58
        strike = counted and i == 2
        band = p(f"M31 {y0}H118L114 {y0 + 7}H32Z")
        if strike:
            band += p(f"M-34 {y0}H139L125 {y0 + 49}L52 {y0 + 54}L43 {y0 + 14}H-38Z", R)
        else:
            band += p(f"M55 {y0 + 3}L108 {y0 + 2}V{y0 + 8}L54 {y0 + 10}Z", P)
        digit = tx(str(i), side * 81, y0 + 45, 42, K if strike else P, align="center")
        body += g(band + g(digit, f"scale({side} 1)"), a=f'data-notch="{i}"')
    body = g(body, f"scale({side} 1)")
    if spilling:
        body = g(body, "translate(70 40) rotate(-120) translate(0 -103)")
    body = put(support + body, x, y)
    return g(
        body,
        a=f'data-dipper="{key}" data-level="{level}" data-state="{"spill" if spilling else "scoop" if immersed else "dry"}"',
    )


def intake(counted):
    # 外水抬升成短舌，跨过低唇，纸口留给读者看见水正在往里走。
    flow = p(
        "M0 949L4 885L18 839L12 793L37 812L45 774L78 787L88 812L93 847L132 885L120 901L76 874L45 837L58 917L75 940L90 956L32 971Z",
        B,
    )
    flow += p(
        "M3 804L1 746L20 767L19 805ZM66 765L73 726L90 742L91 779ZM102 796L132 775L125 799L105 815Z",
        B,
    )
    flow += p("M21 817L50 857L46 887ZM52 795L81 820L84 845Z", P)
    if not counted:
        flow += p(
            "M76 867L101 853L128 879L124 927L161 985H122L107 934L101 887ZM147 909L164 938L152 951L137 947Z",
            B,
        )
    else:
        flow += p("M85 855L108 868L148 889L166 907H111Z", B)
    return flow


def spilling_water():
    # 斗已经空，两股宽水带从嘴边剥离，末端落回水面。
    a = p(
        "M158 690L190 741L162 756L117 776L85 803L60 867L79 928L110 913L93 937L205 933L160 955L19 959L3 918L28 928L17 882L24 817L43 763L71 735L122 721Z",
        B,
    )
    a += p(
        "M196 755L218 791L155 821L121 861L112 897L92 875L105 829L130 803ZM131 922L154 879L201 845L184 884ZM61 724L34 711L51 674L65 694ZM85 707L90 669L117 681L108 701Z",
        B,
    )
    a += p(
        "M36 886L38 810L77 761L53 807ZM67 748L136 727L110 749ZM89 939L184 934L109 948Z",
        P,
    )
    return a


def impact():
    # 大方刚拍在我方的板上，接触缝仍留纸。
    impact = put(square(2, True), 559, -10, 0.953)
    impact += p(
        "M412 -38L372 -103L402 -92L428 -45ZM393 -20L356 -36L360 -53ZM692 -77L711 -157L732 -146L708 -82ZM703 -68L741 -118L754 -99Z",
        R,
    )
    return put(impact, 960, 704, 1, 7)


def battle(phase="dip"):
    assert phase in ("dip", "count", "spill")
    b = box(0, 0, 1920, 1080, P) + shade(box(0, 0, 1920, 1080), 0.107)
    b += p("M0 0H339L293 24L302 50L222 103L0 113Z", U) + p(
        "M1631 0H1920V106L1742 101L1675 64Z", V
    )
    b += tx("对面", 81, 80, 63, P) + tx("我", 1779, 80, 63, P)
    b += tx("斗先舀满，今晚的水归谁", 960, 80, 52, K, align="center", tracking=1)
    b += cuts((537, 59, -2, 86, 8), (1294, 55, 3, 79, 8), c=K)
    left, focus = rack(
        [(boat, 679), (egg, 510), (fruit, 577), (bench, 392)],
        "opp",
        78,
        141,
        120,
        303,
        218,
        U,
        bench if phase == "dip" else None,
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
    b += left + right + support() + carrying_board(phase) + sea()
    b += shade(box(0, 0, 1920, 1080), 0.08)
    b += dipper(False, phase) + dipper(True, phase)
    if phase == "spill":
        b += (
            spilling_water()
            + g(intake(False), "translate(1920 0) scale(-1 1)")
            + impact()
        )
    else:
        b += intake(phase == "count")
    if phase == "dip":
        b += (
            focus
            + put(square(0, True), 798, 561, 0.51)
            + p(
                "M752 389L771 416L772 392ZM797 389L804 417L817 388ZM851 393L832 418L860 399Z",
                R,
            )
        )
    return b


if __name__ == "__main__":
    for stem, phase in [
        ("battle", "dip"),
        ("battle-count", "count"),
        ("battle-spill", "spill"),
    ]:
        export("ui/" + stem, battle(phase), 1920, 1080)
