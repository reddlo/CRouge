"""晒场与当中。东西越干，绳越紧。市口在收摊前把空斗挂回板梢。"""

from xml.etree import ElementTree as ET

from press import B, P, U, V, beam, clip, cuts, p, put
from stage import Stage
import places


def drying(late):
    # 母版的断罐和拴绳还在。向低处斜过去，给右下方多留半张纸。
    near = places.yard().removeprefix(places.base())
    if 'id="sky"' in near:
        raise ValueError("晒场母版底版变动")
    shapes = ET.fromstring("<g>" + near + "</g>")
    # 把迎风飞散的残片收掉，这里要看清哪一根绳拴着什么。
    chips = ("M654 528", "M890 467", "M963 345", "M750 773")
    b = put("".join(ET.tostring(n, encoding="unicode") for n in shapes
                    if not n.get("d", "").startswith(chips)), 48, 9, 0.93, 6)
    # 一根向上拉的绳，两件晒货。最末端是一只被拴住的空匣子。
    if late:
        b += p("M757 201Q909 312 1156 173L1168 182Q932 338 751 215Z")
        b += p("M815 246L920 244L992 342L1056 360L1027 375L1066 383L1003 397L923 363L888 322Z", V)
        b += p("M967 247L1062 216L1125 267L1214 285L1176 307L1200 314L1122 333L1064 308L1028 284Z", U)
        b += p("M808 218L831 220L843 274L820 267ZM898 225L921 221L929 275L904 274ZM974 219L993 213L1008 260L984 274ZM1043 197L1068 190L1077 243L1058 254Z")
        b += put(empty_box(), 1154, 158, 0.81, -14)
    else:
        b += p("M755 202Q903 394 1174 288L1175 303Q901 422 746 216Z")
        b += p("M811 269L941 323L936 484L908 468L888 514L855 487L831 506L806 475Z", V)
        b += p("M991 335L1104 319L1117 423L1094 403L1073 444L1030 419L1008 454Z", U)
        b += p("M809 248L834 267L832 312L809 298ZM910 288L932 298L928 352L904 345ZM993 299L1012 297L1020 352L998 354ZM1080 293L1100 288L1107 341L1085 347Z")
        b += put(empty_box(), 1196, 270, 0.82, -19)
    return b


def empty_box():
    a = p("M-98 -67L60 -73L104 -21L91 65L-79 70L-108 31Z")
    a += p("M-69 -41L53 -45L68 25L-58 43Z", P)
    a += p("M-97 28L-72 21L-44 65L-79 73Z", V)
    return a + cuts((68, -45, 74, 73, 8))


def market(late):
    # 沿断板截出斜切口，近摊、远摊与杠杆的相对位置沿用定型稿。
    near = places.crossing().removeprefix(places.base(True))
    if 'id="fixed-plank"' in near:
        raise ValueError("当中母版底版变动")
    outline = "M-100 -130H1530L1458 752L1502 792L1460 815L1510 859L1461 1009L1422 1100H-100Z"
    b = put(clip(near, outline, "broken"), -42, 129, 0.882)
    b += p("M1179 819L1256 823L1254 865L1280 889L1264 956L1201 953L1186 933Z", V)
    b += p("M1184 843L1265 885L1257 910L1177 865Z", U)
    # 交易的一头是货架，另一头有一只收块的斗。卖空以后，斗里只剩一块。
    b += beam(1052, 805, 1093, 683, 14)
    b += beam(1229, 829, 1197, 676, 14)
    b += p("M1053 664L1231 661L1220 710L1206 729L1099 733L1067 711Z")
    b += p("M1083 678L1206 673L1190 710L1102 715Z", P)
    if late:
        b += p("M1118 705L1107 658L1161 646L1168 698Z", U)
        b += p("M21 403L113 421L303 398L526 403L696 382L683 492L589 470L537 485L397 457L265 501L162 475L54 489Z", U)
        b += p("M44 417L128 442L225 419L223 457L159 446L55 473ZM411 413L631 399L574 432Z", V)
    else:
        b += p("M1088 681L1107 646L1150 657L1141 698Z", U)
        b += p("M1150 688L1162 647L1212 657L1197 699Z")
        b += p("M1140 681L1151 650L1162 654L1149 690Z", V)
    return b


def scenes():
    for late in (False, True):
        suffix = "-late" if late else ""
        moisture = "" if late else p("M886 514L905 552L886 575L873 558ZM1071 444L1083 488L1061 485Z", B)
        yield Stage("shaichang" + suffix, "晒场", drying(late), (1288, 744, 590, 308),
                    late, moisture, (152, 0.943))
        yield Stage("dangzhong" + suffix, "当中", market(late), (1330, 744, 548, 308),
                    late, sky_pos=(98, 0.96))
