"""水口与板缝。找得到受力的地方，才知道它会朝哪边倒。"""

from cutout import Pose
from press import B, K, P, U, V, beam, box, clip, cuts, g, p, put, water


def pantry(spilling=False):
    # 被坐平的底一直出到两边。右上角翻开，塞了别人家的门槛。
    shape = ("M105 405L51 382L35 295L126 252L279 282L376 368L590 330L763 231L886 179"
             "L983 250L977 355L904 386L857 362L935 514L980 639L916 776L846 842H153L63 797"
             "L40 691L59 548L148 429Z")
    belly = ("M255 404L343 446L644 411L769 310L797 415L867 502L909 647L847 734L756 765"
             "L219 770L114 716L119 626L204 503Z")
    surface = put(box(-690, 0, 1380, 948, B), 357, 574, 1, 69) if spilling else ""
    b = p(shape) + p(belly, P)
    b += clip(surface, belly, "larder") if spilling else water(belly, 586, "larder")
    b += p("M46 315L148 282L262 329L260 404L174 350L82 369ZM777 290L885 220L946 267L925 341L885 294L813 346Z", U)
    b += p("M120 722L301 736L372 680L455 703L464 758L605 758L673 710L828 724L786 779L202 787Z", V)
    b += p("M427 720L478 693L549 710L589 753L467 755Z", P)
    return b


def leftover(x, y, angle):
    b = p("M-122 -12L-58 -29L-46 -79L7 -90L43 -48L89 -53L133 8L113 65L43 92L-89 67Z")
    b += p("M-78 1L-27 -15L-10 -48L26 -7L74 -20L102 19L21 47L-52 37Z", V)
    return put(b, x, y, 1, angle)


def sill(x, y, angle):
    bar = p("M-199 -39L160 -52L158 -84L227 -83L238 65L-190 62Z")
    bar += p("M-163 9L204 -14L205 37L-119 19Z", U)
    return put(bar + cuts((-113, -19, -3, 174, 8)), x, y, 1, angle)


def hoarder():
    b = pantry() + leftover(380, 302, 9) + leftover(508, 239, -32)
    b += sill(558, 385, -14)
    b += p("M222 350L378 396L433 470L312 436L203 403ZM617 429L778 269L831 371L774 419Z")
    b += p("M229 346L389 420L311 400Z", U)
    b += p("M175 575L333 565L367 633L325 696L191 689L151 622Z", U)
    b += p("M211 596L320 587L330 639L189 632Z", P)
    return Pose("left", (390, 832), b)


def stone():
    b = p("M34 446L81 336L179 287L306 255L387 283L455 255L516 300L739 315L846 286"
          "L952 369L983 453L892 502L708 508L631 548L547 523L198 575L85 541Z")
    b += p("M41 448L171 499L286 486L362 381L334 500L462 462L650 491L867 408L948 446"
           "L878 480L720 479L613 527L532 503L211 546L112 516Z", U)
    b += p("M265 279L386 298L318 348L344 385L213 464L285 379L264 350L334 314Z", V)
    return b + cuts((108, 362, -20, 143, 16), (510, 327, 8, 271, 16))


def stump():
    b = p("M534 567L637 508L718 531L725 588L677 616L719 737L798 771L786 824"
          "L501 820L482 783L560 740L571 637L515 617Z")
    b += p("M540 574L611 553L694 561L715 586L618 583L546 608Z", P)
    b += p("M535 768L621 731L666 645L678 736L734 785L605 774Z", V)
    return b


def bear():
    load = Pose("left", (633, 539), stone()).turn(-15, 633, 539, 0.95, (633, 539))
    return Pose("left", (585, 814), load.body + stump())


def rod():
    b = p("M433 146L469 79L561 102L578 245L546 518L571 926L485 960L432 841L452 554Z")
    b += p("M469 175L497 126L522 142L529 253L504 568L535 891L501 908L484 772L477 524Z", P)
    return b


def chips():
    b = p("M448 790L352 842L377 759L245 684L343 623L250 574L288 523L220 478L353 373"
          "L279 307L384 263L338 143L480 173L518 74L561 184L721 123L673 249L769 265"
          "L686 383L803 450L721 488L761 621L668 615L730 752L632 725L610 836L541 782Z", U)
    b += p("M282 522L193 473L249 381L351 389L394 291L494 406L391 487L430 590Z")
    b += p("M569 252L632 225L669 167L647 287L732 273L637 414L563 376Z", V)
    b += p("M544 619L643 451L734 528L686 608L846 731L661 699L599 786Z")
    b += p("M404 194L317 164L340 253L389 287ZM792 357L642 390L663 436L733 418Z")
    b += p("M282 632L370 564L394 652L525 748L416 724L323 799Z", V)
    b += p("M215 470L259 410L358 415L301 447L307 495Z", P)
    return b


def sticky():
    return Pose("right", (507, 925), rod() + chips()).turn(9)


def net(at, bottom, patch):
    # 两边的斜绳逐格共用交点。只有交点和稀疏的绳线着墨，格子真正透底。
    def knot(u, v):
        low = 4 * u * (1 - u)
        height = at[0] * (1 - u) + at[1] * u
        x = 78 + 862 * u + (0.5 - u) * v * 314
        y = height + low * (bottom - height) * 0.48 + v * ((bottom - height) * (0.47 * low + 0.05))
        return x, y

    b = ""
    for u in range(9):
        for v in range(5):
            xy = knot(u / 8, v / 4)
            if u:
                b += beam(*xy, *knot((u - 1) / 8, v / 4), 36 if v in (0, 4) else 17)
            if v:
                b += beam(*xy, *knot(u / 8, (v - 1) / 4), 24 if u in (0, 8) else 16)
    hook = p("M-49 -31L-18 -73L33 -72L48 -14L13 30L-34 23ZM-15 -40L7 -51L21 -26L-4 -11Z")
    b += put(hook, 78, at[0]) + put(hook, 940, at[1])
    b += put(p("M-126 -73L93 -90L127 30L41 66L-92 54Z", V)
             + p("M-77 -95L-53 -99L-36 -34L-56 -26ZM54 -103L75 -111L88 -45L63 -39Z"), *patch)
    return b


def catch(x, y, angle):
    return put(p("M-119 -62L-43 -132L75 -107L136 -23L104 91L-37 107L-123 44Z", U)
               + p("M-83 -40L-12 -77L74 -54L59 15L-41 35Z", P), x, y, 1, angle)


def lost():
    return p("M536 840L593 864L560 916L508 889ZM640 725L687 701L702 756L658 763Z", U)


def hammock():
    b = catch(496, 492, 9) + net((162, 242), 808, (464, 779)) + lost()
    return Pose("down", (76, 163), b)


VIAL = ("M368 189L642 195L658 350L607 620L538 815L492 885L410 725L362 488Z")


def vial(belly):
    b = p("M274 84L685 96L731 142L683 203L705 337L639 672L554 858L485 982L360 749L304 475"
          "L312 204L267 177Z")
    b += p(VIAL, P) + clip(belly, VIAL, "vial")
    b += p("M299 146L390 120L675 141L636 163L388 151Z", V)
    b += p("M401 831L458 867L564 798L583 837L511 913L426 895Z", U)
    return b


def settle():
    # 内壁随瓶身斜插，水面和泥面独立保持水平。
    b = put(box(-350, -200, 700, 800, B) + box(-350, 0, 700, 800, V)
            + box(-350, 152, 700, 600, U), 505, 554, 1, -17)
    return Pose("right", (490, 961), vial(b)).turn(17)


def thick():
    b = p("M444 51L603 87L505 515L334 950L159 939L329 488Z")
    b += p("M325 538L460 610L443 671L300 601Z", U)
    return b + cuts((464, 104, 106, 315, 16), (261, 806, -70, 113, 8))


def thin():
    b = p("M588 139L706 174L680 411L714 614L841 828L869 918L735 933L635 666L588 433Z")
    b += p("M662 685L687 631L752 761L777 844Z", V)
    return b + cuts((618, 396, 76, 165, 16))


def pinch(x, y, angle):
    return put(p("M-89 29L-61 -48L-18 -32L27 -79L64 -23L92 -9L67 53L22 42L-18 81L-44 53Z", U)
               + p("M-52 21L9 -33L49 -18L-3 29Z", V), x, y, 1, angle)


def twins():
    b = thick() + thin() + pinch(553, 502, -10)
    return Pose("inward", (780, 913), b)
