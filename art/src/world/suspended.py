"""倒倒的绳路与浅浅的三脚。水面独立于盘沿，不跟腿一同旋转。"""

from math import atan2, cos, dist, sin
from xml.etree import ElementTree as ET

from press import B, P, U, V, cuts, g, p, points, put, water
from residents import drop, knot, pouch


def parts_bag(slip=False):
    # 袋口束紧，袋底两角沉下去。零件紧贴、斜叠，避免小图缩成一张脸。
    a = p("M-22 -5L20 -5L92 35L83 80L62 96L-43 100L-91 86L-100 32ZM-48 31L-3 9L45 31Z")
    a += p("M-76 43L71 40L55 78L-42 86L-72 70Z", P)
    a += p("M-108 23L-79 25L-74 78L-98 76ZM73 25L105 20L92 71L69 89Z", V)
    old = p("M-67 65L-38 50L-11 67L-18 85L-46 85ZM-14 66L4 45L21 49L8 61Z", U)
    old += p("M17 71L31 53L52 54L53 66L29 67Z", V)
    old += p("M-51 61L-31 42L-14 58L-23 69ZM12 75L43 63L42 84L23 85Z")
    # 只露母版原有的一小截断头。
    stub = ET.fromstring("<g>" + pouch() + "</g>").find(".//*[@data-remnant]")
    old += ET.tostring(stub, encoding="unicode")
    return a + (g(old, "rotate(-10 0 61)") if slip else old)


def hang(recoil):
    # 原来的落点和结不变。受挫时，兜带和零件还没跟上突然绷直的绳。
    a = drop(recoil)
    bag = parts_bag(recoil)
    if recoil:
        bag += p("M-81 38L-146 11L-157 32L-90 63Z", V)
        bag += p("M-110 83L-195 81L-153 100ZM-104 104L-149 150L-121 137Z", U)
    if a.count(pouch(recoil)) != 1:
        raise ValueError("倒倒母版兜口已变")
    return a.replace(pouch(recoil), bag)


def rope(route, tie, angle, slip, cloth):
    # 拽绳时总长不变。沿中心线留出粗细差，最后一段同时决定兜口的落点。
    rest = 840 - sum(dist(a, b) for a, b in zip(route, route[1:-1]))
    x, y = route[-2]
    dx, dy = route[-1]
    heading = atan2(dy - y, dx - x)
    if rest < 16:
        raise ValueError("兜口前的绳头太短")
    tip = x + cos(heading) * rest, y + sin(heading) * rest
    route = route[:-1] + [tip]
    left, right = [], []
    for i, (x, y) in enumerate(route):
        a, b = route[max(0, i - 1)], route[min(i + 1, len(route) - 1)]
        h = atan2(b[1] - a[1], b[0] - a[0])
        width = (16, 15, 17, 14, 16)[i % 5]
        dx = width * sin(h) if i else width / sin(h)
        dy = width * cos(h) if i else 0
        left.append((x - dx, y + dy))
        right.append((x + dx, y - dy))
    # 回折处两股绳相叠，不能把交点挖成透明洞。
    cord = p(points(left + right[::-1])).replace("evenodd", "nonzero")
    cord += knot(*tie)
    sack = put(parts_bag(slip) + cloth, *tip, 1, angle)
    return g(cord + sack, a='data-cord="840" data-pouch="105"')


def reach():
    # 绳先送下半截，再拐出去，夹子已经探到兜外。
    route = [(797, 0), (703, 132), (541, 375), (461, 476), (321, 695)]
    clamp = p("M-86 39L-119 18L-141 51L-118 85L-85 65Z", U)
    clamp += p("M-137 38L-104 50L-146 164L-133 186L-144 227L-176 235L-163 202L-190 191L-207 223L-223 190L-203 156L-179 151Z")
    return rope(route, (541, 375, 36), 21, True, clamp)


def shrink():
    # 往上缩，绳子先把自己绕了一圈。包口转向里头，旧件还从底下露着。
    route = [(457, 0), (446, 212), (503, 304), (633, 279), (638, 192),
             (581, 158), (522, 204), (526, 243), (564, 461)]
    shield = p("M-85 51L55 21L81 45L38 60L-50 83L-88 74Z", V)
    shield += p("M52 26L83 50L68 78L41 65Z", U)
    return rope(route, (446, 212, -7), -8, True, shield)


def swing_away():
    # 告别时收上去，兜里的旧垫圈落下一只。
    route = [(781, 0), (650, 72), (392, 165), (215, 208), (148, 275), (135, 373)]
    ring = p("M148 174L180 139L218 144L245 173L231 222L181 226L152 209ZM176 183L189 166L215 172L211 198L182 199Z", U)
    return rope(route, (392, 165, 68), -6, False, ring)


def bind(x, y, angle):
    cast = p("M-55 -44L41 -56L64 -22L49 36L-20 55L-63 34Z", U)
    cast += p("M-60 -40L-35 -56L65 14L51 46ZM-57 11L28 -58L56 -37L-35 47Z", V)
    return put(cast, x, y, 1, angle)


def pour():
    # 一把倒给人，没等水自己走。绑过的腿在后边踢起来。
    legs = p("M270 447L328 492L193 675L108 644L80 693L30 671L63 544L156 590Z")
    legs += p("M416 533L497 544L514 722L412 733L392 691L441 677ZM664 538L724 508L692 686L657 766L744 776L746 835L586 829L566 763L614 658Z")
    legs += bind(226, 565, 31)
    legs += cuts((630, 805, 1, 88, 8), (65, 649, -76, 70, 8))
    body = p("M39 197L119 207L246 291L438 369L684 439L824 450L807 513L735 561L566 614L446 599Q194 567 82 336Z")
    inside = "M103 260L229 323L388 394L613 458L782 476L676 523L553 550L436 543L295 501L170 385Z"
    body += p(inside, P) + water(inside, 463, "rush")
    body += p("M50 202L126 202L146 278L82 333L63 288Z", V)
    body += p("M59 259L127 230L137 255L75 288Z", U)
    body += p("M328 535L537 581L609 586L590 628L427 621L298 566Z", U)
    body += p("M336 540L529 583L504 612L332 564Z", V)
    rush = p("M466 468L576 464L796 430L861 442L911 485L965 604L918 570L917 636L865 526L827 508L775 501L644 523Z", B)
    rush += p("M933 665L888 591L894 667L920 703ZM953 579L1001 618L992 677L962 650ZM921 743L947 767L944 818L910 800Z", B)
    return legs + body + rush


def plug():
    # 在底下拿短腿顶住那块补片。没承认的水从另一侧淌下来。
    legs = p("M178 550L272 558L303 656L175 712L242 726L238 763L67 758L72 704L202 653ZM550 544L602 546L633 699L464 690L470 620L525 628ZM704 553L816 535L906 644L843 703L940 719L943 769L727 767L735 716L796 652Z")
    legs += bind(824, 641, -31)
    legs += cuts((115, 739, 0, 83, 8), (775, 744, -2, 141, 16))
    body = p("M33 419L93 387L204 406L444 411L688 397L973 336L991 382L939 485L793 570L642 614L316 624L172 579L68 509Z")
    inside = "M79 436L241 446L440 443L762 418L933 379Q814 557 536 554L313 552L184 520Z"
    body += p(inside, P) + water(inside, 506, "deny")
    body += p("M910 345L979 312L990 371L959 423L907 402Z", V)
    body += p("M921 343L956 326L979 393L949 418Z", U)
    body += p("M261 557L372 550L572 581L713 550L754 605L655 652L411 649L291 618Z", U)
    body += p("M297 542L391 557L472 604L687 562L720 586L478 656L376 630Z", V)
    leak = p("M348 617L395 637L361 716L355 764L333 732L338 698L321 706ZM324 773L361 812L349 850L312 841L307 806ZM256 883L346 871L412 885L389 903L295 905Z", B)
    return legs + body + leak


def parting():
    # 用短腿作轴往左跨，盘口回了一次头。水在最低的那一小角，身后只剩一滴。
    legs = p("M286 622L357 638L307 747L181 804L170 849L56 842L60 794L208 729ZM435 611L502 583L548 800L591 822L586 869L446 862L455 801ZM546 496L619 460L717 591L857 572L872 513L933 507L947 627L714 683L666 662Z")
    legs += bind(695, 614, -53)
    legs += cuts((94, 819, -18, 101, 8), (507, 762, 77, 74, 8), (769, 629, -13, 122, 16))
    body = p("M30 509L97 512L221 484L386 427L607 313L758 198L809 119L859 134L847 221L784 371L661 512Q495 681 269 684L180 666L105 617Z")
    inside = "M85 537L221 515L407 451L640 322L801 196L729 346L652 437L514 546L364 608L251 622L154 598Z"
    body += p(inside, P) + water(inside, 590, "last")
    body += p("M753 202L796 111L835 91L867 153L822 238Z", V)
    body += p("M770 180L794 143L855 182L838 211Z", U)
    body += p("M297 634L419 596L540 525L578 581L450 656L340 687Z", U)
    body += p("M339 631L497 568L506 591L368 661Z", V)
    body += p("M898 691L924 743L917 775L888 784L868 760L876 727Z", B)
    return legs + body
