"""重建本目录全部 SVG 和 PNG。刀痕位置由手工指定，只有刀口整形参与计算。"""

import math
import os
import re
from functools import lru_cache
from html import escape
from io import BytesIO
from pathlib import Path

import resvg_py as res
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont
from PIL import Image

root = Path(__file__).resolve().parent

K, P, B, R = "#191C26", "#F6F5EE", "#55BCCD", "#FF603E"


def fmt(pt):
    return " ".join(f"{v:.1f}".removesuffix(".0") for v in pt)


def towards(a, b, r):
    t = min(0.22, r / max(1, math.dist(a, b)))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


@lru_cache(None)
def cut(d):
    if d.startswith("M0 ") or "h" in d:
        return d
    pen = RecordingPen()
    parse_path(d, pen)
    out = ""

    def run(ops):
        if len(ops) < 3:
            return ""
        s = ""
        a = ops[-1][1][-1]
        for i, (kind, args) in enumerate(ops):
            pt = args[-1]
            nxt = ops[(i + 1) % len(ops)][1][0]
            if kind == "curveTo" or kind == "qCurveTo":
                s += ("C" if kind == "curveTo" else "Q") + " ".join(map(fmt, args))
                a = pt
                continue
            r = 4.5 if i % 3 == 1 else 2.25
            if math.dist(pt, nxt) < 16:
                r = 1
            target = towards(pt, ops[i - 1][1][-1], r)
            if not i:
                s += "M" + fmt(target)
            else:
                x, y = a
                dx, dy = target[0] - x, target[1] - y
                length = math.hypot(dx, dy)
                if length > 74 and abs(dy) > 0.8:
                    for j in range(1, math.ceil(length / 51)):
                        t = j / math.ceil(length / 51)
                        k = 1.5 * math.sin(j * 14.83 + i * 6.15 + x * 0.14 + y * 0.08)
                        s += "L" + fmt(
                            (x + t * dx + k * dy / length, y + t * dy - k * dx / length)
                        )
                s += "L" + fmt(target)
            a = towards(pt, nxt, r)
            s += "Q" + fmt(pt) + " " + fmt(a)
        return s + "Z"

    ops = []
    for op in pen.value:
        if op[0] in ("endPath", "closePath"):
            if ops and ops[-1][1][-1] == ops[0][1][-1] and ops[-1][0] == "lineTo":
                ops.pop()
            if len(ops) < 3:
                return d
            out += run(ops)
            ops = []
        else:
            ops.append(op)
    return out or d


def p(d, c=K, carve=True):
    return f'<path fill="{c}" d="{cut(d) if carve else d}"/>\n'


def gouge(x, y, angle, length, w=8, c=P):
    assert w in (8, 16, 32)
    # rounded lift; broad belly, interrupted taper
    d = f"M0 0 Q{-w * 0.36} {-w * 0.57} {w * 0.72} {-w * 0.56} L{length * 0.56} {-w * 0.35} L{length} 0 L{length * 0.4} {w * 0.40} Q0 {w * 0.62} 0 0Z"
    return f'<path fill="{c}" transform="translate({x} {y}) rotate({angle})" d="{d}"/>'


def g(body, t="", a=""):
    return f'<g transform="{t}" {a}>\n{body}</g>\n'


def put(body, x, y, z=1, r=0):
    return g(body, f"translate({x} {y}) rotate({r}) scale({z})")


def box(x, y, w, h, c=K):
    return p(f"M{x} {y}h{w}v{h}h-{w}Z", c)


def clip(body, d, id):
    return f'<defs><clipPath id="{id}">{p(d)}</clipPath></defs>' + g(
        body, "translate(0)", f'clip-path="url(#{id})"'
    )


def svg(body, w=1024, h=1024):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n{body}</svg>'


def render(s, width=None):
    return Image.open(
        BytesIO(res.svg_to_bytes(svg_string=s, width=width, skip_system_fonts=True))
    ).convert("RGBA")


def save(name, body, w=1024, h=1024):
    s = svg(body, w, h)
    (root / (name + ".svg")).write_text(s, encoding="utf8")
    a = render(s)
    a.save(root / (name + ".png"))
    return a


def cavity(d, y, id):
    return p(d, P) + clip(p(f"M0 {y}H1050V1050H0Z", B), d, id)


# bowl in local plate coordinates, left to right
bowlcut = "M55 337Q203 416 333 426C538 464 825 422 965 344C864 440 645 492 380 462L287 447L306 446Q130 417 55 337"
dish = (
    p(
        "M35 351L45 312L93 324Q190 401 361 422C583 457 827 417 949 328L985 329L978 368Q939 438 826 476L771 491L781 483C609 546 287 511 166 451Q71 406 35 351Z"
    )
    + p(
        "M55 337Q203 416 333 426C538 464 825 422 965 344C864 440 645 492 380 462L287 447L306 446Q130 417 55 337",
        P,
    )
    + p(
        "M92 385Q140 418 183 428L166 432L122 414ZM193 431L243 444L226 450L190 439ZM647 490L728 482L702 493L656 500ZM747 476L856 436L817 462L769 478Z",
        P,
    )
    + p("M936 339L950 310L996 319L986 357L953 366Z", R)
    + p("M935 334L961 328L952 347L927 355Z")
)
dish += (
    gouge(424, 485, 6, 117, 8)
    + gouge(462, 499, -1, 46, 8)
    + gouge(887, 427, -32, 59, 8)
)


def plate(up=False):
    if not up:
        legs = (
            p(
                "M187 540L203 662L149 675L146 703L244 706L243 656L265 555ZM403 557L399 608L367 615L372 655L462 651L463 540ZM729 464L746 552L706 644L750 693L850 692L853 649L787 643L777 630L817 552L792 429Z"
            )
            + p(
                "M225 605L224 688L212 691L213 634ZM430 593L418 633L433 625Z M763 619L793 552L796 570L775 614Z",
                P,
            )
            + p("M728 560L740 519L826 537L819 577L781 570L779 576Z", R)
            + p("M743 541L807 556L759 553Z")
        )
        gpath = cut(bowlcut)
        return (
            legs
            + g(dish, "translate(-57 168) rotate(-12 512 410) translate(57 -80)")
            + f'<defs><clipPath id="puddle"><path transform="translate(-57 168) rotate(-12 512 410) translate(57 -80)" d="{gpath}"/></clipPath></defs><g clip-path="url(#puddle)">'
            + box(0, 551, 1024, 113, B)
            + "</g>"
        )
    legs = (
        p(
            "M240 551L201 461L263 347L223 333L269 262L333 302L278 375L286 394L266 456L314 495ZM512 530L477 414L550 383L571 414L542 427L589 506ZM730 556L785 436L873 472L861 505L810 497L797 578Z"
        )
        + p("M196 425L221 384L297 424L284 464L261 450L252 456Z", R)
        + p("M209 417L265 437L245 437Z")
        + p(
            "M259 477L245 455L258 454ZM523 441L550 492L534 484ZM792 463L772 517L771 490Z",
            P,
        )
    )
    return (
        p(
            "M24 681Q50 650 145 649L240 655L275 646L591 658Q682 663 730 681L659 696L304 703L139 716L87 707L146 687ZM753 690Q793 668 831 689Q823 711 764 705ZM49 611Q-11 534 28 528Q64 520 49 611Z M858 549Q903 448 946 474C979 514 931 531 858 549ZM935 569Q994 508 1005 545Q1011 571 935 569",
            B,
        )
        + legs
        + g(dish, "translate(1024 990) rotate(180)")
        + p(
            "M184 336Q140 314 137 275Q154 265 165 294ZM182 258Q166 205 201 201L202 251Z M332 247Q389 207 387 247L350 265Z"
        )
    )


def egg(id="egg", y=480, heavy=False):
    outer = "M388 786C260 757 181 651 185 512C192 309 343 84 483 63L514 66L539 60C692 69 842 343 831 552Q830 713 629 794L667 706L586 717L592 658L493 713L437 671L396 742L339 712Z"
    inner = (
        "M337 519C336 391 436 200 508 204C585 200 693 380 682 518Q677 570 639 600L627 545L504 604L420 555L390 615Q345 589 337 519Z"
        if heavy
        else "M239 516C244 344 380 117 506 117C627 112 784 361 775 533Q768 633 688 684L713 643L639 653L646 581L500 656L427 604L375 684L320 658L326 688Q237 636 239 516Z"
    )
    return (
        p(outer)
        + cavity(inner, y, id)
        + p(
            "M211 413L234 348L247 339L221 409ZM233 425L220 468L211 459L222 433ZM710 254L742 296L748 319L721 295ZM726 318L745 346L740 356ZM217 613L253 657L243 662L213 634ZM236 673L265 683L275 703Z",
            P,
        )
        + p("M446 91L459 66L559 48L574 84L531 93L524 81Z", R)
        + p("M480 56L548 47L543 76L489 77Z")
        + p(
            "M512 736C584 732 633 780 632 848C627 926 577 975 501 970C432 968 380 921 387 840Q392 747 512 736Z"
        )
        + p("M514 775Q592 781 593 846Q588 935 499 930C391 917 407 778 514 775Z", R)
        + p("M420 890L440 919L428 919ZM442 930L475 939L459 945Z", P)
        + gouge(524, 101, 8, 53)
        + gouge(540, 88, 13, 55)
    )


def bench(id="bench", y=375):
    return (
        p(
            "M261 428L372 435L343 701L251 695L259 661ZM662 440L752 415L806 678L715 697ZM171 558L821 546L841 594L185 614Z"
        )
        + p(
            "M156 409L277 427L254 553L232 552L224 601L249 601L199 796L55 788L67 749L89 745ZM745 401L855 403L898 589L891 612L952 770L799 793L776 623L795 618L791 568L764 571Z"
        )
        + p(
            "M171 499L132 715L116 731L134 602ZM819 534L857 702L845 696L815 610Z M282 668L292 602L300 668Z",
            P,
        )
        + p("M80 682L97 644L239 655L223 716L165 709L156 720L71 709Z", R)
        + p("M104 679L208 681L188 693Z")
        + p(
            "M36 279L108 233L414 226L451 241L478 227L970 217L986 301L972 452L577 460L566 500L455 500L447 462L319 469L304 454L293 473L42 475Z"
        )
        + cavity(
            "M86 321L933 306L926 405L556 415L542 438L481 439L474 418L89 428Z", y, id
        )
        + p(
            "M64 285L199 255L393 250L366 260L171 272ZM594 256L944 240L904 254L777 254L798 260L612 268Z M112 449L231 440L212 451ZM854 438L950 417L931 435Z",
            P,
        )
        + p("M460 308L471 258L552 254L567 313Z", P)
        + p("M463 232L554 231L568 257L456 263Z", R)
        + gouge(804, 744, -72, 56)
        + gouge(824, 751, -80, 30)
        + gouge(351, 584, 1, 127)
        + gouge(341, 571, 0, 66)
    )


def boat(id="boat", y=709):
    return (
        p(
            "M377 624L467 101L510 88L456 632ZM483 82Q551 31 670 87L623 114L648 159L492 140Z"
        )
        + p("M485 78Q536 33 658 77L604 101L638 154L478 129Z", R)
        + p("M531 166Q766 251 836 519Q723 486 476 543Z")
        + p("M567 230Q707 302 765 467Q640 458 525 489Z", P)
        + p("M565 271Q621 308 678 396L630 372L646 404L542 437Z", R)
        + p("M418 209L363 541L123 511Q227 345 418 209Z")
        + p("M365 295L320 497L202 484Q269 377 365 295Z", P)
        + p("M309 380L250 463L254 439ZM717 325Q769 378 797 476L759 411Z", P)
        + p(
            "M34 545L173 578Q481 621 840 558L982 516Q960 672 793 814L768 810L745 843L563 865L546 900L473 899L452 867L202 849L169 812L189 819Q67 701 34 545Z"
        )
        + cavity(
            "M105 610Q536 700 901 591Q862 696 728 785L290 801Q171 742 105 610Z", y, id
        )
        + p(
            "M59 579L96 610L169 747L135 717ZM809 765L902 657L881 698ZM237 819L417 836L300 838ZM566 838L737 805L704 827Z",
            P,
        )
        + p("M940 514L1000 497L989 556L918 578Z", R)
        + p("M399 230L527 192L523 218L395 256ZM344 498L501 484L488 513L345 524Z")
        + gouge(252, 622, 9, 109)
        + gouge(234, 606, 9, 47)
        + gouge(588, 842, -4, 59)
    )


names = ["shallow", "overturned", "egg", "heavy-egg", "bench", "boat"]
arts = [
    save(n, b)
    for n, b in zip(
        names, [plate(), plate(True), egg(), egg(heavy=True), bench(), boat()]
    )
]
font = TTFont(os.environ.get("NOTO_SC", "C:/Windows/Fonts/NotoSansSC-VF.ttf"))
cmap = font.getBestCmap()


@lru_cache(None)
def glyphs(weight):
    return font.getGlyphSet(location={"wght": weight})


@lru_cache(None)
def letter(ch, weight):
    gs = glyphs(weight)
    glyph = gs[cmap[ord(ch)]]
    pen = SVGPathPen(gs)
    glyph.draw(pen)
    return pen.getCommands(), glyph.width


def tx(s, x, y, size, color=K, weight=800, align="left", tracking=0):
    z = size / font["head"].unitsPerEm
    a = ""
    pos = 0
    for ch in s:
        d, w = letter(ch, weight)
        if d:
            a += g(f'<path fill="{color}" d="{d}"/>', f"translate({pos:g} 0)")
        pos += w + tracking / z
    x -= {"left": 0, "center": 0.5, "right": 1}[align] * (pos * z - tracking)
    return g(
        a, f"translate({x:g} {y}) scale({z:g} {-z:g})", f'aria-label="{escape(s)}"'
    )


def scene(n, b):
    im = save(n, b, 1920, 1080)

    return im


def roundblock():
    return p(
        "M-73 1C-73 -48 -34 -74 2 -74C42 -76 75 -42 75 0C76 49 40 75 -1 74Q-69 71 -73 1Z"
    ) + p("M-59 20L-27 51L-36 54L-55 38ZM-24 56L9 61L-8 66Z", P)


def square(c=K):
    return p("M-69 -71L41 -75L69 -72L75 31L69 43L73 72L-65 74L-74 66L-77 -48Z", c) + p(
        "M-65 19L-55 28L-53 56L-64 45Z M-43 57L35 51L22 60L-37 65Z M-21 43L-11 37L13 41Z",
        P,
    )


def shelf(x, y, step, items, prefix, active=-1):
    focus = ""
    # overhead timber, one hook per cell
    b = box(0, 0, step * 7, 20) + p(f"M0 2L{step * 2} -5L{step * 7} 0Z")
    for j in range(7):
        b += put(
            p("M-14 8L13 3L9 24L-13 25Z", K) + p("M-5 0L6 0L4 16L-6 16Z", P),
            step * (j + 0.5),
            0,
        )
    i = 0
    for j, (kind, ywater) in enumerate(items):
        units = {"e": 1, "s": 2, "b": 3}[kind]
        obj = {"e": egg, "s": bench, "b": boat}[kind](prefix + str(j), ywater)
        x0 = (i + units * 0.5) * step
        scale = step * {"e": 0.00122, "s": 0.00190, "b": 0.00246}[kind]
        y0 = step * 1.27 - {"e": 530, "s": 520, "b": 490}[kind] * scale
        q = p(f"M{x0 - 5} 13h10L{x0 + 4} {y0 + scale * 300}h-9Z")
        if kind == "b":
            q = p(f"M{x0 - 12} 14h9L{x0 - 17} {y0 + scale * 145}h-8Z")
        group = q + put(obj, x0 - 512 * scale, y0, scale)
        if i == active:
            focus = put(group, x, y)
        else:
            b += group
        i += units
    assert i == 7 and (active == -1 or focus)
    return put(b, x, y), focus


def battle():
    b = box(0, 0, 1920, 1080, P)
    b += tx("对面", 79, 76, 40) + tx("我", 1837, 76, 40, align="right")
    b += tx("第 5 晚", 965, 74, 34, align="center") + p(
        "M802 57L875 51L875 62ZM1048 53L1121 58L1048 63Z"
    )
    left, focus = shelf(
        78, 110, 120, [("b", 725), ("e", 523), ("e", 380), ("s", 319)], "l", 5
    )
    b += left
    b += shelf(1002, 110, 120, [("e", 493), ("s", 370), ("b", 760), ("e", 582)], "r")[0]
    # the fulcrum is squat, with a broad flat foot
    b += p(
        "M700 952L877 822L942 798L985 805L1059 842L1235 946L1149 954L1127 947L1102 956Z"
    ) + p(
        "M775 924L881 846L931 827L817 917ZM818 931L877 892L866 909ZM1028 846L1148 916L1113 907Z",
        P,
    )
    # cut end, torsion splits
    plank = p(
        "M-888 1L-735 -3L-700 1L-685 -2L-165 0L74 -3L588 0L885 -4L897 42L873 60L899 62L897 83L809 86L803 78L760 85L90 86L-56 81L-277 87L-643 82L-860 88L-888 78L-876 45L-905 40Z"
    ) + p(
        "M-878 24L-614 18L-677 25L-661 27L-826 34ZM-851 64L-603 44L-539 47L-772 68ZM-511 66L-447 57L-269 65ZM-182 23L-45 18L-67 27ZM208 63L632 54L556 66L372 64L381 68Z M516 21L847 14L821 23L846 28L688 37L757 24ZM737 63L816 49L788 63Z",
        P,
    )
    plank += (
        put(square(), -700, -73)
        + put(square(), -544, -65, 0.88)
        + put(square(), -680, -200, 0.74)
    )
    plank += put(roundblock(), -325, -73) + p(
        "M-255 -128L-120 -112L-212 -107ZM-234 -85L-78 -72L-183 -67ZM-234 -46L-156 -40L-251 -32Z"
    )
    plank += put(roundblock(), 461, -73)
    plank += p(
        "M464 -4Q386 4 364 -27C336 -68 373 -80 336 -105C287 -140 316 -168 349 -158C371 -151 383 -132 392 -157C405 -207 432 -206 463 -171Q475 -154 505 -155Q462 -115 447 -96C397 -39 506 -64 512 -17Q509 -4 464 -4Z",
        B,
    ) + p("M364 -122Q394 -91 392 -54L376 -74ZM407 -31L456 -20Q410 -16 407 -31Z", P)
    # pushing bladder
    plank += (
        p(
            "M560 83L702 82C782 121 761 188 708 183C693 250 591 253 568 184C489 191 478 97 560 83Z"
        )
        + p("M571 87L694 86Q775 142 690 162Q644 256 588 159Q485 147 571 87Z", B)
        + p("M593 143L633 99L676 143L644 130L643 186L623 190L621 130Z", K)
        + p(
            "M594 240L608 276L609 246ZM642 250L651 293L657 248ZM694 225L716 260L710 218Z"
        )
    )
    plank += (
        gouge(-601, 32, -3, 121)
        + gouge(-535, 21, -2, 94)
        + gouge(301, 26, -2, 144)
        + gouge(317, 38, -2, 62)
    )
    b += put(plank, 960, 731, 1, -7)
    b += p(
        "M0 917L89 917L111 926L216 918L569 919L618 925L734 916L938 921L1176 917L1741 921L1819 916L1920 920V1080H0Z",
        B,
    )
    b += p(
        "M0 933L115 929L248 941L83 945ZM154 966L434 957L396 969ZM502 943L657 942L639 950ZM1340 956L1578 943L1674 948L1475 951L1496 956ZM1700 979L1920 967L1920 975Z",
        P,
    )
    b += p(
        "M53 922L6 870L30 873L61 916ZM91 918L139 893L128 916ZM131 918L251 904L227 925Z",
        B,
    )
    b += tx("沾水", 70, 1032, 46) + tx("一声", 187, 1032, 46)
    # single press reduction
    b += f'<g opacity=".14">{box(0, 0, 1920, 1080)}</g>'
    b += p(
        "M682 187L729 174L930 181L904 267L894 263L921 331L861 335L833 273L726 284L715 328L680 339L697 259L679 257Z",
        R,
    )
    b += focus
    b += p(
        "M712 168L673 139L703 145L730 163ZM921 170L949 141L964 153L936 172ZM941 218L984 194L977 222Z",
        R,
    )
    b += p(
        "M767 351L784 414L786 352ZM811 331L822 406L831 332ZM859 342L856 403L871 350Z", R
    ) + put(square(R), 798, 501, 1.06)
    return b


fight = scene("battle", battle())


def yard():
    b = box(0, 0, 1920, 1080, P)
    # heat disc eaten away by two streaks of wind
    b += p(
        "M322 264C309 144 401 49 527 50Q681 53 725 199L620 216L730 211C754 329 657 455 526 458C420 461 342 394 326 293L432 273Z",
        R,
    )
    b += p(
        "M381 188L424 104L405 158ZM468 84L539 66L515 78ZM633 391L689 321L672 361Z", P
    )
    # rigid distant beam with a shut tank and two nails
    b += p("M1038 606H1840V635H1038ZM1357 659L1412 635H1454L1527 659Z", carve=False)
    b += p("M1121 618L1335 616L1299 621ZM1486 627L1798 617L1724 626Z", P)
    b += p(
        "M1603 606V570L1630 558V511H1623V495H1717V508H1708L1709 553L1737 565V606Z M1558 606V579H1549V568H1584V579H1577V606ZM1761 606V579H1752V568H1787V579H1779V606Z"
    )
    b += p("M1622 507L1718 507V518H1622ZM1599 567L1739 564V574L1601 578Z", B)
    b += p(
        "M960 675L1313 670L1336 674L1681 667L1790 671L1920 663V689L1812 685L1802 690L1444 687L1427 694L1087 690L1106 684ZM1577 708L1796 702L1771 711Z",
        B,
    )
    # massive fractured high end on diagonal
    b += p(
        "M43 530L305 621L300 629L321 626L932 866L910 864L1249 989L1465 1080H907L573 957L562 945L554 951L210 822L271 833L4 729L23 671L155 688L30 649L54 633L21 622Z"
    )
    b += p(
        "M67 565L418 700L325 677L338 688L137 613L155 610ZM49 613L136 643L91 633ZM38 707L361 806L331 803L556 886L421 848L450 864L222 790L270 795ZM302 732L466 784L435 781ZM447 709L772 841L686 819L699 832L625 800L627 791L499 743ZM568 903L812 982L799 985L950 1044L746 984L752 993ZM784 877L1059 969L1037 970L1165 1022L890 930L900 922ZM1014 1061L1104 1079L1167 1080ZM62 691L213 722L168 720Z",
        P,
    )
    b += p("M0 813L285 919L239 913L597 1059L551 1047L0 890ZM0 937L406 1080H0Z", B)
    b += (
        gouge(86, 736, 21, 124, 16)
        + gouge(94, 758, 22, 69)
        + gouge(572, 832, 23, 211, 16)
        + gouge(557, 838, 21, 138)
        + gouge(788, 941, 20, 106, 16)
        + gouge(832, 968, 20, 69)
        + gouge(933, 1009, 21, 110, 16)
        + gouge(955, 1034, 22, 68)
        + gouge(1148, 994, 21, 158, 16)
    )
    # post, worn and bound to plank
    b += p(
        "M149 594L188 271L172 251L192 234L206 152L244 128L265 152L224 397L234 385L206 601Z"
    ) + p("M198 384L215 277L205 382L190 441ZM215 212L222 157L242 148Z", P)
    b += p("M131 578L219 599L209 631L119 607ZM118 615L205 638L199 652L111 635Z", R)
    # drying rope blowing upward with the empties
    b += p(
        "M165 211Q442 337 807 178Q934 126 1072 118L1081 130Q953 138 802 199Q451 353 160 224Z"
    )
    # first pinned patch and second split, long sheet
    b += (
        p(
            "M267 249L382 264Q370 322 408 349L340 344L333 327L331 344L284 337Q271 329 267 249Z",
            B,
        )
        + p("M281 225L309 232L300 285L285 281ZM359 242L381 245L375 294L353 290Z")
        + p("M288 298L306 331L292 325Z", P)
    )
    b += (
        p(
            "M480 267L660 240Q688 305 811 315L786 329L812 336L735 341L678 319L693 334L638 321L679 352L752 370Q625 409 533 351Z"
        )
        + p("M514 284Q544 331 603 353Q549 347 514 284M591 269L636 300L623 297Z", P)
        + p("M477 243L500 239L508 294L484 293ZM623 226L642 214L656 270L636 281Z")
    )
    # a pegged, flying empty sack pulling the line taut
    b += p(
        "M807 198L862 173C922 191 1007 167 1067 205L1139 190L1092 229L1109 256Q1036 283 945 270Q897 258 879 229Z",
        B,
    )
    b += p("M868 192L896 215L884 212ZM1026 256L1075 238L1062 253Z", P) + p(
        "M813 163L834 152L852 212L830 216Z"
    )
    b += p(
        "M1053 133L1067 99L1094 105L1075 146ZM1186 160Q1260 105 1349 149L1305 161L1333 165Q1254 206 1186 160ZM1429 119L1468 95L1520 103L1489 125Z"
    )
    b += p("M1220 155L1266 146L1249 155Z", P)
    # two hollow, dry, cracked containers sitting on the slope
    b += p(
        "M264 616Q233 567 271 506L307 480L302 433L273 438L279 401L480 378L492 416L463 421L468 448Q565 465 564 578L547 636L530 650L543 648L513 709Z"
    )
    b += (
        p(
            "M303 586Q278 532 348 490L338 425L428 415L432 471Q512 488 516 568L479 655Z",
            P,
        )
        + p(
            "M384 382L410 384L400 427L420 477L392 470L390 528L372 451L396 456L373 428Z",
            P,
        )
        + p("M362 426L380 449L361 468L378 490L345 541L361 495L343 471Z")
    )
    b += p(
        "M292 416L350 407L337 417ZM521 515L547 552L535 586ZM295 628L356 641L372 656Z", P
    )
    b += p("M562 732L606 581L670 605L645 697L757 743L805 657L858 686L762 809Z") + p(
        "M620 614L657 628L631 699L609 692ZM675 726L748 753L736 759Z", P
    )
    b += p("M622 584L664 606L689 665L759 646L803 670L754 735L644 692L654 667Z", B) + p(
        "M651 595L659 567L678 580L673 610ZM733 607L740 554L765 535L749 598ZM814 630L855 601L889 615L850 627Z"
    )
    # broken rims fly out of reach
    b += p(
        "M874 552L925 516L955 523L924 583L908 557ZM1001 425L1060 374L1139 382L1120 439L1085 441L1092 417L1069 445Z",
        R,
    ) + p("M1027 421L1060 389L1116 395L1107 410L1066 404L1050 428Z", P)
    b += p("M1190 339L1228 292L1251 300L1232 329ZM1290 274L1336 263L1331 281Z")
    b += (
        gouge(273, 578, -84, 41)
        + gouge(286, 601, -78, 28)
        + gouge(500, 667, -67, 50)
        + gouge(232, 187, 97, 101)
        + gouge(246, 180, 97, 69)
    )
    return b


land = scene("yard", yard())


def shop():
    b = box(0, 0, 1920, 1080, P)
    b += tx("摊子", 80, 138, 87, K, 950, tracking=-4) + tx(
        "第 5 天", 85, 195, 32, K, 680
    )
    # canopy and peg
    b += p(
        "M321 0H1920V35L1752 39L1688 34L1274 45L799 38L787 44L477 30L448 40L313 29Z"
    ) + p("M360 18L644 14L498 23ZM1442 27L1680 8L1611 23Z", P)
    b += p("M647 49L923 53L939 238L826 243L782 285L734 244L645 251L652 194Z", R)
    b += (
        put(egg("se"), 395, 48, 0.205)
        + put(bench("ss"), 649, 7, 0.267)
        + put(boat("sb"), 986, 40, 0.227)
    )
    # closed silhouettes, a watering can and a well bucket
    b += p(
        "M1389 210L1380 171L1296 96L1306 72L1344 86L1340 98L1380 124L1381 93L1418 89L1414 72L1472 69L1473 90L1504 93L1503 103C1593 69 1588 177 1511 186L1508 211Z"
    ) + p("M1503 127C1554 101 1558 152 1507 161Z", P)
    b += p(
        "M1668 119Q1668 53 1736 49Q1809 44 1811 117L1827 120L1800 218L1687 216L1655 115Z"
    ) + p("M1686 114Q1688 67 1737 67Q1787 65 1794 116Z", P)
    b += p(
        "M311 257L631 253L621 268L313 276ZM938 264L1398 253L1355 259L1881 256L1873 274L1008 276Z"
    )
    # card
    b += p(
        "M71 329L151 306L927 309L959 302L1471 312L1468 584L1457 592L1468 603L1471 742L759 741L727 747L107 743L76 726Z"
    )
    b += p("M535 328L821 324L1450 331L1451 714L558 722L538 698L548 533L537 511Z", P)
    b += p("M93 342L165 323L137 336ZM449 724L502 710L493 722Z", P)
    b += p("M89 345L525 324L515 701L94 723Z", B)
    b += put(bench("big", 445), 92, 308, 0.417)
    # labels
    b += tx("冷板凳", 595, 427, 77, K, 930, tracking=-2) + tx(
        "2 格 · 方 · 8 秒 · 厚", 1383, 418, 37, K, 720, "right"
    )
    b += p("M592 451L1387 445L1380 456L918 455L940 459L589 458Z")
    b += tx("接满：落方 82 → 正下方", 595, 515, 40, K, 720)
    b += tx("己方高着时，每秒：下一块 +13", 595, 576, 40, K, 720)
    b += tx("肚里：空着", 595, 636, 40, K, 720) + tx(
        "越没人理，越有话说。", 598, 695, 31, K, 510
    )
    # grouped actions
    b += p("M1514 316L1845 306L1831 347L1843 344L1842 437L1510 449Z", R) + tx(
        "买下 6 块", 1676, 395, 49, K, 900, "center"
    )
    b += p("M1511 484L1840 477L1846 591L1524 595L1512 585Z") + tx(
        "再看一眼 1 块", 1678, 551, 38, P, 820, "center"
    )
    b += (
        p("M1516 634L1841 625L1843 738L1511 740Z")
        + p("M1529 644L1828 638L1830 725L1526 727Z", P)
        + tx("走了", 1677, 698, 42, K, 800, "center")
    )
    b += p("M0 790L482 777L757 790L1260 777L1303 785L1920 772V1080H0Z", B)
    b += tx("我的架子", 79, 900, 44, K, 900)
    b += shelf(360, 812, 105, [("s", 380), ("e", 510), ("b", 703), ("e", 412)], "mine")[
        0
    ]
    b += (
        p("M1264 826L1274 827L1268 1038L1258 1017Z")
        + put(square(), 1383, 941, 0.58)
        + put(square(), 1411, 881, 0.40, 6)
    )
    b += tx("14", 1492, 977, 123, K, 960) + tx("块", 1662, 975, 56, K, 830)
    return b


market = scene("shop", shop())


def make_sheet():

    def sub(n, tag):
        a = (
            (root / (n + ".svg"))
            .read_text("utf8")
            .split(">", 1)[1]
            .rsplit("</svg>", 1)[0]
        )
        return re.sub(r'(id="|url\(#)([a-zA-Z0-9]+)', lambda m: m[1] + tag + m[2], a)

    def place(i, x, y, w, h, bw=False):
        x0, y0, x1, y1 = arts[i].getbbox()
        s = min((w - 0.2) / (x1 - x0), (h - 0.2) / (y1 - y0))
        a = sub(names[i], ("black" if bw else "art") + str(i))
        if bw:
            a = re.sub('fill="#[A-F0-9]+"', 'fill="#000000"', a)
        return put(a, x + (w - (x1 + x0) * s) / 2, y + (h - (y1 + y0) * s) / 2, s)

    b = box(0, 0, 2080, 2760, P)
    b += place(0, 84, 31, 850, 353) + place(1, 1097, 24, 889, 378)
    b += tx("浅浅　平常", 90, 431, 32, K, 780) + tx(
        "受挫", 1956, 431, 32, K, 780, "right"
    )
    b += p("M73 465L1841 463L2011 471L95 477Z")
    for i, (label, x) in enumerate(
        [("滚蛋", 66), ("滚蛋 · 沉", 518), ("冷板凳", 997), ("水涨船", 1510)]
    ):
        b += place(i + 2, x, 507, 450, 318) + tx(
            label, x + 225, 885, 32, K, 790, "center"
        )
    b += box(76, 930, 1928, 1088) + put(sub("battle", "fight"), 80, 934)
    for x, n in [(80, "yard"), (1056, "shop")]:
        b += box(x - 4, 2050, 952, 539) + put(sub(n, n), x, 2054, 944 / 1920)
    b += tx("64 px", 80, 2695, 31, K, 820)
    for i, x in zip([2, 4, 5], [806, 1008, 1210]):
        b += place(i, x, 2647, 64, 64, True)
    b += p("M1451 2677L2000 2670L1978 2683ZM212 2674L663 2681L240 2684Z")

    save("sheet", b, 2080, 2760)


make_sheet()
