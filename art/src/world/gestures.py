"""街坊的另两态。同一个人留住一处旧伤，支点和肚里的东西一起动。"""

from cutout import Pose
from press import B, K, P, U, V, beam, box, clip, cuts, g, p, put
import dryers as dry
import riverside as bank
import traders as trade


def turn(body, start, end, angle, scale=1):
    return put(g(body, f"translate({-start[0]} {-start[1]})"), *end, scale, angle)


def flutter():
    b = dry.pole()
    b += p("M174 249L427 244L395 346L219 490L90 498L150 443L65 434L176 344Z")
    b += p("M197 266L364 288L208 404L123 418L226 337Z", V)
    b += p("M597 251L862 252L789 365L621 545L434 582L497 518L358 556L408 481L513 454L434 438L583 331Z", U)
    b += p("M615 281L679 288L613 386L505 448L579 375ZM766 275L855 268L723 397L618 444Z")
    b += p("M220 491L229 523L168 529Z", B)
    return Pose("left", (812, 255), b + dry.pegs()).turn(19, 442, 619, 0.91)


def soaked():
    b = dry.pole()
    b += p("M182 232L458 228L419 525L467 641L440 803L543 880L289 876L310 839"
           "L114 859L148 784L50 813L84 700L192 684L165 410Z")
    b += p("M229 281L371 283L326 540L414 736L330 700L299 775L218 721L276 568Z", V)
    b += p("M601 237L880 257L838 599L920 754L882 791L970 849L761 820L697 851L560 780L631 714L592 490Z", U)
    b += p("M629 297L684 405L649 626L608 643ZM799 350L838 284L802 602L761 637Z")
    b += p("M207 698L326 811L419 751L414 813L503 870L338 852L202 824L97 859L146 760Z"
           "M619 691L702 747L846 676L893 762L808 747L735 821L598 757ZM541 862L795 858L621 905Z", B)
    return Pose("down", (331, 855), b + dry.pegs()).turn(4, 512, 485, 0.97)


def fume():
    b = p("M443 726L291 571L241 373L281 208L420 85L571 36L687 75L797 204L860 338L817 534"
          "L695 698L577 773L455 740Z")
    cavity = "M476 689L329 552L284 357L326 217L478 105L594 82L703 140L802 314L782 493L700 636L576 725Z"
    b += p(cavity, P) + clip(p("M225 177L510 36H822L841 682L645 585L523 671L316 537Z", V), cavity, "fume")
    b += put(dry.creases(), 222, 30, 0.67, 12)
    b += p("M477 731L559 720L528 787L442 904L277 978L157 914L178 888L298 923L410 866Z")
    b += dry.tie(513, 755, 19)
    return Pose("right", (201, 916), b).turn(13, 508, 493, 0.96)


def deflate():
    b = p("M143 505L211 390L352 489L444 388L552 495L635 455L738 564L809 619L815 670"
          "L730 728L505 705L278 747L110 687L56 550Z")
    b += p("M150 556L242 496L345 557L442 447L492 562L603 528L677 596L712 660L487 626"
           "L292 695L154 622Z", P)
    b += p("M162 554L232 512L340 595L397 541L484 610L295 654Z", V)
    b += put(dry.creases(), -42, 273, 0.88)
    b += p("M790 672L948 704L983 793L956 810L907 748L761 703ZM853 597L824 485L881 538L893 425L959 520Z", V)
    b += dry.tie(797, 663, 65)
    return Pose("down", (297, 713), b)


def toll():
    # 铛舌不在，不给它添回去。把圈外震开的两道边刻出来。
    b = dry.hollow() + p("M296 253L402 193L598 169L764 236L592 213L402 234Z", U)
    b += p("M376 150L493 96L620 119L505 136Z")
    b += p("M222 758L420 800L554 776L667 754L542 824L378 839Z", V)
    b += p("M271 877L393 889L528 871L425 923Z")
    return Pose("up", (96, 513), b).turn(-66, 533, 502)


def mute():
    outline = "M32 494L136 423L362 399L648 390L922 424L988 502L945 572L740 607L323 606L118 568Z"
    hole = "M220 480L410 453L715 455L832 480L733 500L366 504Z"
    b = p(outline + hole)
    b += p("M57 505L299 533L593 536L893 502L950 488L914 553L689 584L283 576L142 548Z", U)
    b += p("M645 497L769 492L745 517L692 525Z", P)
    b += p("M125 554L340 567L384 622L355 653L221 631L207 678L177 646Z", V)
    b += cuts((171, 456, -8, 133, 8))
    return Pose("right", (660, 591), b).turn(-8, 512, 657)


def promote():
    b = dry.steps() + dry.child(480, 216, -12)
    return Pose("up", (269, 794), b).turn(-21, 518, 532, 0.92)


def tip():
    b = turn(dry.steps(), (512, 512), (427, 506), 78, 0.88)
    b += dry.child(828, 819, 81)
    return Pose("right", (252, 810), b)


def offer():
    b = turn(bank.pantry(), (512, 512), (424, 555), 0, 0.8)
    b += bank.leftover(339, 304, 27) + bank.sill(637, 259, 28)
    b += bank.leftover(863, 434, 32) + bank.leftover(478, 479, -14)
    b += p("M125 408L315 269L482 275L593 307L439 311L324 365L202 492Z")
    return Pose("right", (613, 810), b)


def emptied():
    b = turn(bank.pantry(True), (512, 512), (638, 510), -69, 0.78)
    b += bank.leftover(182, 782, -66) + bank.sill(396, 895, -5)
    b += p("M494 542L360 512L274 608L171 610L228 660L328 643L411 560Z"
           "M315 787L451 795L771 921L976 953L802 968L667 953L585 926L469 913Z", B)
    return Pose("left", (812, 741), b)


def shoulder():
    b = turn(bank.stone(), (636, 537), (508, 533), 30, 0.92)
    b += turn(bank.stump(), (620, 535), (514, 520), 13, 1.27)
    return Pose("up", (409, 854), b)


def drop_stone():
    b = turn(bank.stone(), (512, 530), (408, 650), -47, 0.83)
    b += turn(bank.stump(), (620, 535), (605, 509), -35, 1.17)
    return Pose("down", (174, 901), b)


def gather():
    b = bank.rod() + bank.chips()
    b += p("M372 269L214 63L118 143L233 284L140 303L330 443Z", U)
    b += p("M560 378L786 185L747 299L927 277L730 465L624 417Z", V)
    b += p("M235 238L93 188L150 258L65 363L385 317ZM809 268L743 368L858 322L913 239Z")
    return Pose("left", (508, 925), b).turn(-36, 507, 508, 0.91)


def peel():
    b = turn(bank.rod(), (512, 512), (394, 484), -15, 0.89)
    b += turn(bank.chips(), (500, 500), (617, 701), 66, 0.67)
    b += p("M237 410L327 353L385 455L408 559L320 494L295 564Z", U)
    b += p("M487 341L538 470L499 443L432 405L492 395ZM767 407L850 478L738 513Z", V)
    return Pose("down", (501, 845), b)


def hoist():
    b = bank.catch(387, 404, -14) + bank.catch(696, 336, 10)
    b += bank.net((291, 102), 606, (511, 583)) + bank.lost()
    return Pose("up", (940, 98), b)


def rent():
    b = bank.catch(575, 606, 53)
    b += bank.net((123, 568), 894, (584, 851)) + bank.catch(826, 904, 20)
    b += p("M758 776L700 905L647 916L741 747ZM746 799L831 776L800 732Z", V)
    return Pose("right", (940, 570), b).turn(2, 514, 503, 0.96)


def clear():
    b = put(box(-350, -289, 700, 800, B) + box(-350, 131, 700, 425, V)
            + box(-350, 216, 700, 400, U), 498, 531, 1, 13)
    return Pose("left", (458, 898), bank.vial(b)).turn(-13)


def stirred():
    b = box(270, 229, 500, 690, B)
    b += p("M246 208L555 332L518 413L705 488L700 908L249 975Z", V)
    b += p("M335 387L426 439L427 324L509 528L471 647L683 554L596 941L275 819Z", U)
    return Pose("down", (629, 555), bank.vial(b)).turn(71)


def compress():
    b = turn(bank.thick(), (494, 504), (512, 500), -18, 0.98)
    b += turn(bank.thin(), (590, 480), (570, 504), -20, 0.99)
    b += turn(bank.pinch(0, 0, 24), (0, 0), (532, 478), 18, 0.79)
    return Pose("up", (433, 921), b).turn(24, 520, 496, 0.93)


def slip():
    b = turn(bank.thick(), (490, 480), (477, 421), 23, 0.93)
    b += turn(bank.thin(), (592, 482), (580, 517), -27, 0.94)
    b += bank.pinch(467, 805, 28)
    return Pose("down", (488, 814), b)


def collect():
    xs = (144, 193, 207, 222, 231, 247, 302, 343, 358, 375, 393, 444, 483, 500, 515, 535, 559, 571, 637, 701)
    fees = [(x, 510, 5 - i % 5 * 4) for i, x in enumerate(xs)]
    return Pose("up", (73, 542), trade.debt(fees)).turn(-74, 500, 504)


def refund():
    xs = (161, 294, 365, 390, 413, 443, 504, 577, 588, 607, 624, 694, 764, 789, 803, 853, 873, 921)
    fees = [(x, 517, 5 - i % 4 * 5) for i, x in enumerate(xs)]
    rod = Pose("down", (937, 520), trade.debt(fees)).turn(22, 482, 449, 0.96)
    b = rod.body + trade.bill(18, 818, 813, 54) + trade.bill(19, 630, 940, 75)
    return Pose("down", rod.pivot, b)


def demand():
    b = turn(trade.basin() + trade.pawn(-16), (512, 512), (488, 460), -23, 0.93)
    b += trade.shim(174, 922, -4)
    return Pose("left", (158, 908), b)


def topple():
    b = turn(trade.basin() + trade.pawn(10), (512, 512), (561, 456), 72, 0.89)
    b += trade.shim(847, 890, 19)
    return Pose("right", (498, 905), b)


def repeat():
    b = trade.duct() + trade.stuck(314, 639, -22)
    return Pose("right", (642, 823), b).turn(40, 492, 504, 0.88)


def choke():
    b = trade.duct() + trade.stuck(473, 765, 45)
    b += trade.stuck(372, 730, -17)
    return Pose("down", (305, 844), b).turn(-82, 495, 503, 0.99)


def present():
    body = trade.parcel() + trade.bow()
    raised = turn(body, (513, 178), (418, 185), -14, 0.87)
    raised += beam(454, 187, 805, 104, 19)
    raised += put(trade.pin(0, 0, -21), 796, 125, 1.54)
    return Pose("right", (560, 829), raised)


def rejected():
    b = turn(trade.parcel(), (512, 512), (435, 597), 44, 1)
    b += turn(trade.bow(), (489, 205), (675, 337), 113, 0.79)
    b += p("M684 395L747 418L804 726L882 849L849 863L779 743L725 438Z")
    b += trade.pin(852, 849, -62)
    b += p("M328 414L360 410L530 707L475 615L488 769L447 681Z", U)
    return Pose("down", (308, 888), b)


def compare_load():
    b = turn(trade.lever(), (817, 350), (773, 222), -21, 0.99)
    b += put(trade.pan(), 754, 202, 1.17, -11)
    b += p("M668 116L740 51L826 78L863 151L824 209L696 201Z", U)
    return Pose("up", (368, 743), b)


def unbalance():
    b = turn(trade.lever(), (817, 350), (751, 594), 56, 0.96)
    b += put(trade.pan(), 760, 589, 1.21, 54)
    b += p("M844 768L949 780L941 884L825 859Z", U)
    return Pose("down", (717, 562), b)


PAIRS = {
    "shailiangtian": (flutter, soaked), "yiduzi": (fume, deflate), "xiangdehen": (toll, mute),
    "gedai": (promote, tip), "chengzhe": (offer, emptied), "nazhene": (shoulder, drop_stone),
    "zhanguang": (gather, peel), "louwang": (hoist, rent), "biehuang": (clear, stirred),
    "liangpian": (compress, slip), "aigeer": (collect, refund), "xianyazhe": (demand, topple),
    "guotang": (repeat, choke), "meichai": (present, rejected), "diandian": (compare_load, unbalance),
}
MOVES = {key: {"eager": first, "upset": second} for key, (first, second) in PAIRS.items()}
