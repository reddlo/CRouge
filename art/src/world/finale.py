"""一局两端。只取动作落定前的一拍，字、按钮和选择由游戏排。"""

from banks import flat, placard, remnant, tide
from burden import low
from market_days import empty_box
from press import B, K, P, U, V, beam, box, cuts, g, p, put, source
from stage import Stage


def arch(x, y, z, key="protagonist", state="idle", tilt=0):
    return put(source("characters/handle-" + state, key), x, y, z, tilt)


def household(x, y, z, key="owner"):
    return put(source("characters/sealed-idle", key), x, y, z)


def plank():
    b = p("M-44 0H1161L1143 39L1120 39L1142 65L1126 112L627 115L336 109L-43 121Z")
    b += p("M26 57L257 17L415 27L221 39L199 50ZM350 83L675 61L571 84Z"
           "M836 36L1093 20L982 45ZM726 90L821 67L802 92Z", P)
    return b


def base():
    b = p("M241 367L457 98L513 79L557 113L788 367Z")
    b += p("M348 266L473 113L487 171Z", U)
    return b + plank()


def backwater(y=0):
    b = p("M-18 956L87 922L309 929L409 916L711 918L1016 877L1220 886L1174 904L895 927L706 928"
          "L613 961L320 969L161 951L138 967L-11 980ZM173 1002L294 982L468 990L336 1004Z", B)
    return put(b, 0, y)


def title():
    b = put(base(), 0, 741, 1.075)
    b += arch(286, 284, 0.558)
    b += p("M995 741L1010 741L972 793L960 790ZM1035 741H1049L1017 791H1003ZM1071 741H1085L1054 792H1043Z", V)
    return Stage("title", "标题", b, (68, 26, 1098, 245), False, backwater(), (531, 0.768),
                 {"stand": (571, 741), "menu": (1596, 810)}, 0.93)


def night():
    # 只到开场。四枚钉帽与水印各在自己的位置，板还没动。
    b = put(flat((0, 26, 67, 0)), -28, 66, 0.93)
    b += household(266, 214, 0.575)
    b += arch(97, 519, 0.301, "challenger")
    b += put(low(False), -14, 705, 0.424)
    b += p("M679 928L780 911L951 927L1108 974L1033 986L948 954L787 955Z", U)
    return Stage("night8_eve", "第八晚", b, (1205, 756, 665, 293), True, tide(True), (75, 0.981),
                 {"post": (482, 909), "wedge": (197, 958), "cap": (799, 633), "stand": (253, 770)})


def finish(key, name, front, water, marks, sky):
    # 上部让出标题和右侧对白，远板以下给结局统计和回程键。
    return Stage("ending_" + key, name, front, (881, 171, 971, 314), False, water, sky, marks, 0.61)


def settle():
    b = put(plank(), -53, 939, 0.866, -4)
    b += p("M-13 990L226 1004L301 1084H-30Z")
    crates = ((113, 331, 0.86, -19), (308, 269, 0.64, 22), (494, 349, 1.02, -3),
              (730, 277, 0.91, 17), (88, 534, 0.64, 31), (760, 490, 0.76, -31))
    for i, (x, y, z, r) in enumerate(crates):
        end = (401 + (i % 4) * 31, 570 + (i % 2) * 11)
        b += beam(x, y + z * 48, *end, 7 + 2 * (i % 2), U if i % 3 else K)
    for x, y, z, r in crates:
        b += put(empty_box(), x, y, z, r)
        b += put(p("M-27 43L31 47L13 69L40 109L8 96L-2 72L-29 87L-51 107L-41 71Z", U), x, y, z, r)
    b += arch(155, 513, 0.503, tilt=-4)
    b += p("M369 549L424 546L457 627L403 634ZM487 535L531 525L480 634L451 621Z", V)
    return finish("settle", "先住下", b, backwater(69), {"tie": (453, 576)}, (234, 0.84))


def moved():
    # 同一板缝里，一只正路过，一只已经嵌在下面。两只脚的宽度不变。
    b = p("M-6 416L857 412L733 478L434 471L390 503L38 533L-26 513Z")
    b += p("M63 455L300 426L249 446ZM381 433L752 428L627 446Z", P)
    b += arch(361, 155, 0.297, "passing", tilt=4)
    b += p("M-9 484L157 469L95 682L171 838L62 976L-15 918ZM830 453L870 515L865 869L798 903"
           "L744 792L810 747L749 606Z", U)
    b += arch(128, 393, 0.66, "stuck", "last")
    b += p("M-31 979L129 860L293 927L274 967L225 982L89 1083H-29ZM684 977L803 899L995 938"
           "L868 1003L854 984L769 1063Z")
    b += p("M23 961L133 901L180 913L91 925ZM759 977L826 931L919 942Z", V)
    return finish("moved", "动了一下", b, backwater(115),
                  {"inside": (462, 767), "passing": (510, 415)}, (219, 0.861))


def new_home():
    b = put(base(), -90, 655, 0.891, 12)
    b += arch(71, 273, 0.549, "new", "idle", 10)
    b += remnant(221, 641, 0.71, 9) + remnant(369, 689, 0.75, 17) + remnant(309, 516, 0.68, -7)
    b += p("M35 495L534 556L560 633L469 658L39 593Z")
    b += p("M65 538L301 546L463 594L376 589Z", P)
    b += beam(457, 447, 712, 395, 30) + put(placard(0, 0, -8), 682, 468, 0.82)
    b += p("M560 752L668 723L681 661L732 649L744 798L551 814Z", U)
    wet = p("M-22 832L142 809L521 842L628 800L983 782L1168 805L901 843L734 852L515 915L-26 934Z"
            "M748 891L947 882L1004 901L869 913L714 910Z", B)
    return finish("household", "本户", b, wet, {"plaque": (697, 538)}, (180, 0.891))


def rack(x, y, heavy):
    b = beam(0, -22, 10, -166, 26) + beam(217, -11, 235, -174, 31)
    b += p("M-25 -195L256 -202L249 -159L-20 -151Z")
    for i in range(2 if heavy else 1):
        j = 42 + 109 * i if heavy else 117
        b += beam(j, -165, j, -110, 13)
        b += remnant(j, -62, 0.56 if heavy else 0.69, -3 if heavy else 9)
    return put(b + p("M-6 -12L212 -26L249 -1L-22 1Z", V), x, y)


def tonight():
    b = rack(-17, 580, False) + rack(613, 580, True)
    b += put(plank(), -8, 580, 0.83)
    b += arch(210, 624, 0.481)
    b += p("M157 1016L745 1011L917 1044L959 1090L42 1092Z")
    # 垫子把从来没露过的底转出来，慢慢走向画外。
    b += put(low(False), 243, 761, 0.276, 77)
    b += p("M-7 1055L169 1029L163 1078L-12 1088Z", U)
    return finish("tonight", "今晚我来", b, backwater(25),
                  {"pivot": (465, 664), "leaving": (124, 950)}, (205, 0.884))


def level():
    # 踩上去的瞬间，不揭盖。母版封口的盖口与两个扣耳同心。
    b = put(base(), -52, 853, 0.919)
    b += household(83, 284, 0.587)
    b += arch(322, 190, 0.18)
    b += p("M330 335L363 338L354 348L336 349ZM454 340L486 333L478 345L459 348Z", V)
    b += p("M456 851L502 832L540 830L616 827L676 839L748 851Z", B)
    return finish("flat", "平", b, backwater(41),
                  {"left_ear": (350, 335), "right_ear": (471, 335), "water": (597, 844)}, (153, 0.912))


def scenes():
    return [title(), night(), settle(), moved(), new_home(), tonight(), level()]
