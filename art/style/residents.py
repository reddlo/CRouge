"""五位居民与提手。主角的破绽跟随姿态，悬线只从画面上沿裁断。"""

from press import B, K, P, U, V, cuts, export, g, outline, p, poly, put, water

SPACING = 54
FOUR = [432 + j * SPACING for j in range(4)]


def shallow(up=False):
    # 盘沿的缺嘴和旧补片在两态间整体翻转。
    profile = p(
        "M46 401L115 413L292 402L519 369L823 291L946 226L986 242L958 317L925 367L930 347L879 409Q662 617 315 610L203 579L113 524L43 447Z"
    )
    inside = "M84 431L296 425L577 386L759 328L932 274Q779 524 389 551L279 548L187 520Z"
    profile += (
        p(inside, P)
        + p("M857 277L940 212L982 228L951 303L922 300L898 340Z", V)
        + p("M880 262L904 248L926 311L908 334Z", U)
    )
    if not up:
        legs = p(
            "M165 555L237 538L242 702L255 775L102 771L102 731L157 714ZM398 587L458 560L472 697L390 710L366 680L401 661ZM708 473L781 455L824 576L779 702L876 720L880 775L729 775L691 727L744 601Z"
        )
        legs += p("M715 548L814 528L846 563L828 634L720 620Z", U) + p(
            "M708 543L742 529L848 593L830 621ZM727 609L717 581L804 521L823 552Z", V
        )
        legs += cuts((114, 750, 1, 91, 8), (773, 749, 0, 62, 8))
        return (
            legs
            + profile
            + water(inside, 484, "pooled")
            + p("M374 557L635 527L649 573L579 594L565 617L427 639L395 628Z", U)
            + p("M403 580L633 535L639 554L426 602Z", V)
            + p("M33 413L22 384L46 397L75 417Z", B)
        )
    spill = p(
        "M26 774L63 727L318 711L535 738L735 716L920 706L991 757L915 782L694 803L602 793L633 805L289 821L189 802L112 811Z",
        B,
    )
    spill += p(
        "M709 733Q804 708 871 620L982 483L959 635L927 687L992 648L956 756L884 781ZM121 653L44 547L39 640L89 711Z",
        B,
    )
    spill += p(
        "M1003 418L940 478L941 425L982 371ZM843 589L858 497L904 455L902 522ZM41 508L24 471L65 478L86 532Z",
        B,
    )
    spill += cuts(
        (164, 764, 1, 266, 16), (339, 782, -1, 158, 8), (708, 757, -10, 161, 16)
    )
    legs = p(
        "M276 612L157 393L225 242L169 216L223 128L322 182L283 261L241 260L266 287L231 376L354 558ZM464 521L429 339L503 301L525 340L500 355L561 507ZM708 515L827 306L920 337L902 397L844 378L791 565Z"
    )
    legs += p("M159 342L194 295L263 333L245 404L155 385Z", U) + p(
        "M151 324L166 300L266 372L250 399ZM156 359L247 307L272 330L179 393Z", V
    )
    effort = p(
        "M140 231L58 151L102 137L149 209ZM184 151L156 55L185 64L204 130ZM307 115L359 71L385 81L339 126Z"
    )
    # 倒扣才露出底面。旧印用同一节距，收尾略有差别。
    underside = p(
        "M39 743L96 659L149 611Q309 481 528 478L652 486L762 522L846 578L916 641L977 753L917 737L775 692L543 681L229 713L103 761L69 798Z"
    )
    underside += p(
        "M99 746L154 700Q481 598 807 678L913 733L728 721L464 714L173 766Z", P
    )
    underside += p("M41 748L90 668L134 643L150 713L110 783L61 794Z", V) + p(
        "M65 701L82 674L147 726L124 751Z", U
    )
    for i, x in enumerate(FOUR):
        end = (116, 113, 123, 117)[i]
        groove = p(f"M-13 3L-5 -6L12 -4L14 1L10 {end - 23}L4 {end}L-6 {end - 14}Z", U)
        groove += p(f"M-10 0L4 -2L-2 14L-1 {end - 14}L-6 {end - 34}Z", P)
        underside += g(put(groove, x, 514, 1, 7), a=f'data-trace="{x}"')
    # 倒扣后让两边落地，水从短腿一侧冲出去。
    return (
        spill
        + legs
        + underside
        + p(
            "M56 781L138 728L289 749L243 758L307 771L208 792L156 783ZM858 745L918 679L940 720L992 712L946 766Z",
            B,
        )
        + effort
    )


def fulcrum(rest=False):
    # 先做有缓坡和陡肩的楔，再嵌背凹。横道属于肚子里的积层，不是刻痕。
    body = p(
        "M24 656L148 592L288 513L390 405L412 379L446 407L584 408L618 370L677 371L781 391L856 485L998 659L977 677L827 671L766 679L285 683L92 678Z"
    )
    body += p(
        "M349 460L389 402L415 370L445 393L583 397L611 368L681 376L668 401L611 415L592 469L430 473L386 452Z",
        U,
    )
    body += p("M339 470L372 412L391 405L424 457L413 484Z", V)
    for x in FOUR:
        body += p(f"M{x - 14} 421l12 -6l16 4l-1 18l-8 8l-19 -4Z", P, f'data-bore="{x}"')
    core = "M212 629L321 552L392 494L595 490L670 434L752 458L892 627L763 633Z"
    body += p(core, U)
    body += p(
        "M259 595L383 511L794 507L808 524L370 532L352 545L823 540L836 556L333 559L310 574L849 570L867 591Z"
    )
    body += p("M237 610L474 602L865 601L893 630L201 636Z", P)
    body += cuts(
        (92, 638, -29, 194, 16), (169, 611, -29, 97, 8), (811, 474, 49, 149, 16)
    )
    if rest:
        # 短肩着地，宽缝翻到上面。旧孔仍属于背凹。
        return g(body, "translate(1022 1056) rotate(180)")
    return body


def heap(loose=False):
    # 四十只壳都有自己的一小片纸白。塔尖的空位从来不填。
    a = ""
    k = 0
    counts = [12, 11, 9, 6, 2] if loose else [8, 8, 7, 6, 5, 4, 2]
    dx, dy, z = (78, 73, 0.855) if loose else (112, 104, 1.21)
    offset = [0, -52, -53, 10, 51] if loose else [-12, 24, -9, 10, 31, 47, 51]
    for row, count in enumerate(counts):
        for col in range(count):
            top = row == len(counts) - 1
            x = 512 + offset[row] + (col - (count - 1) / 2) * dx * (2.06 if top else 1)
            y = (849 if loose else 851) - dy * row
            y += (13 * col + 7 * row) % 15 - 7
            if loose and row == 0 and col in (0, 11):
                x += -26 if not col else 22
                y += 20
            if loose and row == 2 and col == 8:
                x += 55
                y -= 57
            if loose and top:
                y += 9 if col else -7
            ang = (col * 23 + row * 13) % 29 - 14
            if top:
                ang = (-22, 20)[col]
            rim = [
                "M-46 -36L-30 -44L40 -42L44 -8L39 39L-42 43Z",
                "M-45 -12Q-41 -47 -7 -47L19 -43Q47 -33 45 4L35 32Q8 53 -23 37L-43 20Z",
                "M-46 -28L-11 -45L37 -40L46 25L23 43L-36 34Z",
                "M-43 -16L-26 -40Q10 -55 34 -30L46 0Q41 42 6 43L-22 38Q-47 24 -43 -16Z",
                "M-43 -40L36 -43L47 25L23 43L-39 37Z",
            ][k % 5]
            core = outline(poly(rim).buffer(-20 - (k % 4) * 2))
            chip = p(rim, U if k % 9 == 1 else K) + p(core, P, 'data-hollow="yes"')
            if k == 6:
                chip += p("M-46 -28L44 -22L43 -12L-45 -11Z", V)
            attrs = f'data-grain="{k + 1}"' + (' data-apex="edge"' if top else "")
            a += g(put(chip, x, y, z, ang), a=attrs)
            k += 1
    assert k == 40
    return a


def knot(x, y, tilt):
    loop = p(
        "M-22 -40L9 -44L18 -29L47 -22L55 3L27 19L43 42L23 53L-8 27L-22 31L-46 2L-39 -16L-12 -18Z"
    )
    loop += p("M-23 -21L16 -33L33 8L17 24L-2 17Z", U)
    loop += p("M-30 6L13 -14L24 -7L-18 17Z", P)
    return g(put(loop, x, y, 1, tilt), a='data-knot="tied"')


def pouch(slipped=False):
    # 线下只鼓出 105 像素。零件积在下半兜，最下面卡着一小截断头。
    a = p(
        "M-15 -5L13 -5L16 5L37 16L55 37L60 62L48 84L20 99L-13 100L-42 91L-57 72L-58 44L-47 24L-18 9Z"
    )
    a += p("M-36 34L-12 18L12 16L34 31L45 52L40 69L19 83L-11 86L-31 78L-43 61Z", P)
    a += p("M-26 3L21 0L24 10L-22 17Z", V)
    old = p("M-42 53L-29 43L-25 56L-32 61L-28 68L-36 70ZM3 34L36 48L32 56L1 43Z", U)
    old += p("M-22 45L-9 36L6 45L6 56L-5 64L-20 60ZM-13 48L-7 45L-2 53L-11 54Z")
    old += p(
        "M-18 72L26 53L32 63L18 69L23 76L17 84L8 73L-13 82Z", K, 'data-remnant="1"'
    )
    return a + (g(old, "rotate(-15 0 61)") if slipped else old)


def drop(high=False):
    # 静止时线长 840。闪避时端点移到 (804, 588)，线长仍约 840。
    if not high:
        a = p(
            "M481 0H513L510 199L517 512L512 737L518 846L488 846L484 698L488 461L481 225Z"
        )
        a += knot(499, 330, -4)
        a += put(pouch(), 503, 840)
    else:
        a = p(
            "M180 0H224L331 102L529 310L714 479L817 583L795 605L668 478L514 338L309 129Z"
        )
        a += knot(439, 238, -44)
        a += put(pouch(True), 804, 588, 1, -31)
    return g(a, a='data-cord="840" data-pouch="105"')


def sealed(fall=False):
    a = p(
        "M288 175L730 139L775 266L775 487L787 761L799 952L279 964L288 785L281 573L293 411Z"
    )
    a += p(
        "M232 92L387 82L398 96L450 93L461 77L591 70L605 85L656 82L667 65L743 61L813 74L824 206L722 227L257 241Z"
    )
    a += p("M238 246L805 209L801 272L276 302Z", U)
    a += p("M211 171L270 165L294 344L246 358ZM759 139L853 124L850 272L805 315L755 301Z")
    # 两处浅压印只落在盖的上边缘，留住中间那一截完整的墨。
    a += p("M387 82L398 96L450 93L461 77L453 116L401 120Z", U, 'data-impression="1"')
    a += p("M591 70L605 85L656 82L667 65L658 101L603 106Z", U, 'data-impression="2"')
    # 左边多压了一块楔，三道交错的死封条。
    a += p("M229 281L293 246L337 376L267 396Z", V) + p(
        "M287 366L391 275L395 310L318 410Z", U
    )
    a += cuts((735, 599, 87, 201, 16), (714, 671, 87, 112, 8), (315, 903, 1, 138, 8))
    if not fall:
        return g(a, "rotate(4 512 512)")
    return g(a, "translate(0 88) rotate(82 512 512)") + p(
        "M751 320L944 313L933 373L848 381L795 368ZM766 317L803 256L860 268L825 344Z", U
    )


NAMES = [
    ("wedge", fulcrum, "rest"),
    ("heap", heap, "scatter"),
    ("dangling", drop, "recoil"),
    ("shallow", shallow, "spilled"),
    ("sealed", sealed, "fallen"),
]
HANDLE = ("idle", "carry", "aloft", "last")


def grip(x, y, tilt):
    # 一截用到顺手的握片。短边朝左，右上角咬掉一口，右边箍住。
    a = p(
        "M-196 -39L-149 -82L-61 -84L-46 -72L64 -75L104 -94L141 -86L135 -58L195 -46L203 58L177 84L83 67L-91 72L-150 100L-194 82Z"
    )
    a += p("M-172 -36L-130 -61L-111 -55L-104 77L-159 95Z", U)
    a += p("M98 -77L123 -90L150 -85L169 70L135 82L109 69Z", V)
    strokes = {
        -14: ((-78, -42, -2, 133, 16), (-45, -21, -4, 66, 8)),
        9: ((-181, 29, -81, 59, 8),),
        18: ((-37, 43, 5, 122, 16), (12, 28, 6, 64, 8)),
        2: ((-77, 37, -4, 78, 8),),
    }
    a += cuts(*strokes[tilt])
    return g(put(a, x, y, 1, tilt), a='data-grip="worn"')


def lug(x, y, tilt, split=False):
    # 原来扣在两端的铰耳。一个孔完好，另一个撕开了口，空隙真正透底。
    if split:
        ear = p(
            "M-82 -99L24 -107L45 -62L94 -33L111 34L68 85L-15 82L-54 59L-40 35L7 35L43 24L39 -9L10 -31L-34 -31L-60 -23L-86 -43Z"
        )
        ear += p("M-80 -92L18 -112L33 -80L-75 -51Z", U)
    else:
        ear = p(
            "M-86 -51L-22 -67L-9 -131L77 -117L91 -49L81 22L37 66L-92 61L-115 25L-110 -22ZM-63 -12L-23 -25L5 -3L-4 26L-62 20Z"
        )
    return g(put(ear, x, y, 1, tilt), a=f'data-lug="{"open" if split else "closed"}"')


def handle(pose):
    from items import bottle, icon, stone

    if pose == "idle":
        ribbon = p(
            "M130 723L182 553L213 483Q292 320 444 228L548 172L691 146L758 170Q889 267 877 525L859 661L749 656L762 549Q792 346 680 273L546 291L433 360L346 446Q253 555 229 736Z"
        )
        ribbon += cuts((258, 469, -53, 163, 16), (280, 464, -55, 79, 8))
        return ribbon + grip(559, 215, -14) + lug(159, 752, 2) + lug(825, 717, 21, True)
    if pose == "carry":
        ribbon = p(
            "M96 695L140 513L205 389L322 313L512 292L704 334L806 408L856 500L920 670L801 689L758 564L720 514Q670 459 559 436L399 414L310 438L241 509L199 710Z"
        )
        ribbon += cuts((774, 433, 49, 133, 16), (805, 495, 51, 84, 8))
        sling = p("M451 352L470 337L542 533L509 539ZM484 355L589 513L567 528L463 381Z")
        sling += p("M505 516L567 494L587 535L527 557Z", V)
        small = put(
            icon(bottle, "borrowed", small=True, level=650), 405, 542, 0.266, -10
        )
        return (
            ribbon
            + grip(456, 358, 9)
            + lug(140, 761, -8)
            + lug(858, 751, -10, True)
            + sling
            + small
        )
    if pose == "aloft":
        # 板梢弹起，脚与板之间留出整片空纸，拱本身仍然是空的。
        board = p(
            "M51 890L311 856L616 787L857 686L967 609L980 705L888 765L632 870L326 934L70 971Z"
        )
        board += cuts((462, 868, -14, 165, 16), (724, 804, -23, 132, 8))
        board += p(
            "M106 599L52 710L91 724ZM188 613L168 762L218 752ZM813 634L855 689L868 650ZM748 605L768 701L791 673Z",
            U,
        )
        ribbon = p(
            "M91 416Q150 181 291 133L393 114L611 193Q805 274 871 388L880 424L793 460L750 412L647 355L540 320L343 254L260 271L196 369L164 447Z"
        )
        ribbon += cuts((680, 265, 31, 169, 16), (716, 305, 33, 88, 8))
        return (
            board
            + ribbon
            + grip(467, 212, 18)
            + lug(135, 459, 27)
            + lug(823, 491, 30, True)
        )
    if pose == "last":
        board = p(
            "M38 778L312 792L576 814L798 848L989 864L972 939L783 928L603 896L341 879L48 850Z"
        )
        board += p("M101 824L381 828L328 844L152 846Z", U)
        board += cuts((601, 854, 9, 191, 16), (763, 895, 5, 78, 8))
        board += p(
            "M69 705L19 648L58 645ZM81 656L58 591L87 613ZM881 965L976 961L945 992Z", U
        )
        ribbon = p(
            "M124 687L120 491L177 368L267 298L406 235L617 231L726 284L834 400L894 588L900 725L792 721L750 585L708 445L652 379L553 357L387 360L301 437L245 512L241 689Z"
        )
        ribbon += cuts((152, 495, 95, 106, 16), (164, 486, 86, 74, 8))
        wedge = p("M543 326L636 346L744 479L792 626L686 722L724 642L578 417Z", U)
        wedge += put(icon(stone, "wedged", small=True, level=432), 196, 222, 0.62, 1)
        return (
            board
            + ribbon
            + grip(461, 265, 2)
            + lug(186, 731, 3)
            + lug(832, 771, 6, True)
            + wedge
        )
    raise ValueError(pose)


def build():
    for key, fn, pose in NAMES:
        for alt in (False, True):
            suffix = pose if alt else "idle"
            export(
                "characters/" + key + "-" + suffix,
                fn(alt),
                attrs=f'data-kind="character" data-object="{key}" data-state="{suffix}"',
            )

    for pose in HANDLE:
        export(
            "characters/handle-" + pose,
            handle(pose),
            attrs=f'data-kind="character" data-object="handle" data-state="{pose}"',
        )


if __name__ == "__main__":
    build()
