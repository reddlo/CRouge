"""当中五位。欠条穿杆、抵押的物件、传不过去的半句、空包和等东西的小斗。"""

from cutout import Pose
from press import K, P, U, V, beam, cuts, g, p, put

HEIGHTS = (162, 109, 90, 122, 59, 88, 175, 128, 107, 78, 130, 182, 93, 116,
           70, 109, 82, 127, 164, 67)


def bill(i, x, y, slant=0):
    h = HEIGHTS[i]
    if i in (0, 6, 11, 18):
        hoop = p(f"M-66 -{h - 62}L-19 -{h}L34 -{h - 12}L68 -{h - 93}L58 92L13 {h}L-48 {h - 28}L-71 38Z"
                 f"M-39 -{h - 74}L-9 -{h - 35}L22 -{h - 43}L38 -38L29 91L7 {h - 36}L-24 {h - 57}L-43 29Z",
                 V if i == 11 else U)
    else:
        hoop = p(f"M-19 -{h - 18}L-7 -{h}L15 -{h - 3}L19 -18L14 {h - 24}L0 {h}L-20 {h - 29}Z"
                 f"M-9 -{h - 31}L4 -{h - 34}L3 {h - 40}L-7 {h - 40}Z", (U, K, K, V, K)[i % 5])
    if i == 0:
        hoop += p("M-33 28L34 5L34 41L-23 63ZM-29 81L21 66L27 95L-19 102Z", V)
    return g(put(hoop, x, y, 1, slant), a=f'data-bill="{i + 1}"')


def debt(offsets):
    b = p("M32 461L94 435L123 467L121 480L965 483L989 515L941 540L111 546L100 607L37 597Z")
    b += p("M36 478L102 514L104 555L33 531Z", U)
    b += "".join(bill(i, x, y, a) for i, (x, y, a) in enumerate(offsets))
    return b


def ledger():
    positions = (154, 233, 257, 283, 299, 314, 390, 462, 479, 496, 524, 601,
                 672, 696, 724, 741, 762, 778, 853, 933)
    offsets = [(x, 512 + (i % 4 - 2) * 6, -10 + i % 3 * 7) for i, x in enumerate(positions)]
    return Pose("right", (80, 573), debt(offsets)).turn(-32, 506, 511, 1.02)


def basin():
    b = p("M42 706L175 664L253 309L347 164L702 165L815 302L882 607L972 632L988 735"
          "L894 754L98 805L37 776Z")
    b += p("M243 664L321 334L398 239L654 242L738 341L813 629L684 656L297 687Z", P)
    b += p("M309 123L755 128L742 209L315 206Z")
    b += p("M334 152L723 175L408 184Z", U)
    # 沿上两处赎东西时往外划出的刀口。
    return b + cuts((343, 738, 174, 234, 16), (710, 717, -10, 210, 16))


def pawn(tilt=0):
    grip = p("M287 650L301 522L355 464L427 465L476 515L487 621L438 636L429 536"
             "L393 504L354 518L341 637Z", V)
    tongue = p("M-18 -186L20 -201L14 -24L59 2L60 48L-9 80L-63 22L-50 -4L-16 -11Z")
    orb = p("M-61 -65L17 -96L74 -54L85 7L59 62L5 88L-70 65L-91 -3Z", U)
    return grip + put(tongue, 548 + tilt, 583, 0.85, 43 + tilt) + put(orb, 698 - tilt, 552)


def shim(x, y, angle=0):
    return put(p("M-102 22L-54 -34L47 -57L112 22Z", U), x, y, 1, angle)


def pledged():
    return Pose("right", (857, 785), basin() + pawn() + shim(857, 787))


def duct():
    # 两端内沿只在管口断开，到了肚里是一条通路。拐弯处的鼓包里堵着半截东西。
    b = p("M103 124L498 94L527 187L465 217L441 507L459 584L502 639L634 638L655 475"
          "L604 455L626 367L940 392L949 493L885 500L855 710L743 843L552 868L438 918"
          "L256 872L172 744L199 631L209 242L133 249Z")
    b += p("M203 171L455 154L395 185L366 520L388 636L474 720L680 710L719 632L735 451"
           "L668 423L883 442L819 466L793 676L707 778L502 796L385 822L292 762L269 687L286 201Z", P)
    b += p("M127 170L199 131L483 121L431 162L228 188Z")
    b += p("M646 408L881 409L926 449L741 442Z")
    b += p("M188 351L448 309L443 382L197 423Z", V)
    b += p("M657 531L883 555L876 625L650 596Z", U)
    return b


def stuck(x, y, angle):
    return put(p("M-76 -23L-32 -61L-6 -9L72 -40L61 28L5 51L-54 41Z", U), x, y, 1, angle)


def conduit():
    return Pose("left", (425, 891), duct() + stuck(367, 756, 23)).turn(-8)


def parcel():
    b = p("M83 545L513 166L917 555L511 980Z")
    b += p("M199 544L515 279L808 559L509 865Z", P)
    b += p("M246 388L304 342L741 740L681 802Z", U)
    b += p("M252 725L669 318L732 382L308 789Z", V)
    return b


def bow():
    b = p("M484 212L326 185L224 70L329 43L482 128L526 170L613 55L794 66L722 153L558 202Z"
          "M418 149L318 104L351 142ZM596 152L646 100L695 100Z")
    b += p("M453 149L532 132L583 190L520 249L448 225Z", U)
    return b


def pin(x, y, angle):
    tag = p("M-63 5L-16 -30L75 -1L61 141L-81 123Z")
    tag += p("M-43 16L0 -5L51 15L41 117L-59 104Z", P)
    tag += p("M-49 46L-11 26L16 51L34 38L44 88L-28 91Z", U)
    return put(tag, x, y, 1, angle)


def parcelled():
    b = parcel() + bow() + beam(546, 169, 850, 307, 21) + pin(837, 307, -18)
    return Pose("up", (510, 957), b)


def pan():
    b = p("M-161 -62L156 -68L129 65L38 108L-80 89L-142 28Z")
    b += p("M-116 -29L105 -35L80 39L35 67L-72 53Z", P)
    b += p("M-128 11L-77 30L89 13L115 33L80 73L-67 71Z", V)
    return b


def lever():
    b = p("M51 686L217 615L240 570L295 586L813 318L844 383L352 645L313 704L260 684L81 765Z")
    b += p("M245 625L306 615L341 682L296 733L224 708Z", U)
    b += p("M274 649L310 675L268 691L249 657Z", P)
    return b + cuts((369, 574, -28, 336, 16), (103, 698, -27, 109, 8))


def weigh():
    return Pose("right", (247, 695), lever() + put(pan(), 805, 289, 1.13, 3))
