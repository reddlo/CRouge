"""垫子与一堆。支点在底下，认人的缺口却都在上面。"""

from xml.etree import ElementTree as ET

from press import P, U, V, cuts, g, p, put
from residents import FOUR, fulcrum, heap


def holes():
    # 四孔共用一条旧槽。纯墨斜钻，不留容易被当成眼白的亮边。
    rim = p("M405 406L614 404L609 450L403 455Z", U)
    rim += p("M404 409L617 404L609 418L399 422Z", V)
    for x in FOUR:
        bore = p("M-6 -16L11 -17L15 -9L4 12L-12 15L-15 6Z")
        rim += g(put(bore, x, 430), a=f'data-bore="{x}"')
    return rim


def low(rest):
    # 保留母版承力轮廓、积层、补丁和翻身支点，只替换旧孔断面。
    pieces = ET.fromstring("<g>" + fulcrum(False) + "</g>")
    old = [node for node in pieces if node.get("data-bore")]
    if len(old) != 4:
        raise ValueError("垫子母版背凹已变")
    for node in old:
        pieces.remove(node)
    body = "".join(ET.tostring(node, encoding="unicode") for node in pieces) + holes()
    return g(body, "translate(1022 1056) rotate(180)") if rest else body


def saddle(x, y, angle):
    # 整条背凹一起动，孔距不能跟着身体压扁。
    seat = p("M357 465L387 402L407 371L444 395L582 394L611 364L657 373L615 412L601 465L492 475Z", U)
    seat += p("M357 461L379 406L398 395L421 444L402 473Z", V)
    return put(g(seat + holes(), "translate(-513 -429)"), x, y, 1, angle)


def heave():
    # 挺起左肩，托在一头，把整条板梢向右上方挑起。
    a = p("M23 663L87 588L174 521L231 491L296 499L472 456L519 444L575 457L706 557L998 667L988 683L690 661L594 650L545 697L269 699L237 663L97 680Z")
    a += p("M136 632L252 549L404 553L515 495L581 509L797 625L575 597L517 665L302 658L279 629Z", U)
    a += p("M219 602L269 570L433 576L530 528L616 554L548 554L461 596ZM280 619L462 610L566 576L531 620L386 633Z")
    a += p("M268 631L449 635L554 612L508 654L333 647Z", P)
    a += saddle(385, 533, -13)
    a += p("M107 475L399 444L619 408L876 378L889 445L702 465L492 490L117 548Z")
    a += p("M842 385L886 374L902 445L854 451Z", U)
    # 一件载荷压住低端，板子从背凹斜挑出去，和身子分清。
    a += p("M135 460L123 395L138 382L212 376L230 390L232 451L207 461Z")
    a += p("M128 455L227 447L232 462L133 473Z", U)
    a += cuts((157, 513, -9, 196, 8), (606, 443, -7, 185, 16), (712, 596, 17, 122, 8))
    return a


def omit():
    # 试图把漏数的一晚挤没。整副肩往窄边缩，压带下还漏出一截白。
    a = p("M30 663L154 631L270 604L401 552L564 547L618 494L650 493L688 526L831 530L867 503L907 518L942 567L995 686L946 701L607 698L465 680L339 689L102 684Z")
    a += p("M203 660L407 584L564 580L645 555L842 585L912 667L653 663L480 644Z", U)
    a += p("M346 628L434 593L617 597L643 572L822 601L852 622L646 603L618 620L469 614Z")
    a += p("M322 660L493 631L644 642L862 641L902 666L626 670L476 654Z", P)
    a += saddle(755, 566, 2)
    a += p("M427 563L473 540L599 552L701 703L608 720L513 698Z", U)
    a += p("M402 573L445 558L514 589L729 682L697 713L520 641L442 617Z", V)
    a += p("M576 627L695 592L717 614L624 672Z")
    a += cuts((107, 663, -14, 167, 8), (905, 555, 57, 114, 16))
    return a


def leaving():
    # 短肩先走，原地留下一片退掉的垫木。
    a = p("M28 664L109 491L178 402L254 374L283 405L427 423L462 398L517 409L629 497L764 545L799 600L604 586L566 573L448 586L392 632L292 641L246 683L107 691Z")
    a += p("M122 611L210 458L398 467L467 449L587 527L743 575L464 541L389 600L242 627Z", U)
    a += p("M180 541L227 482L457 494L516 520L249 507L220 536ZM150 587L189 551L449 523L394 557L225 571Z")
    a += p("M129 628L249 592L367 574L420 554L384 608L254 622L182 654L111 656Z", P)
    a += saddle(345, 451, 7)
    a += p("M760 675L966 625L994 651L991 690L771 690Z")
    a += p("M776 673L958 639L974 649L946 662Z", U)
    a += cuts((66, 640, -62, 121, 16), (116, 527, -49, 83, 8), (645, 533, 15, 113, 8))
    return a


def shells():
    # 母版已有四十个壳。拆开它们的摆位组，保留每一个空腔、缺角和那颗包扎过的。
    source = ET.fromstring("<g>" + heap() + "</g>")
    return [ET.tostring(row[0], encoding="unicode").split(">", 1)[1].rsplit("</g>", 1)[0]
            for row in source]


def pile(places, scale):
    if len(places) != 40:
        raise ValueError(f"一堆应有四十粒，实际 {len(places)} 粒")
    pieces = []
    for i, (chip, (x, y, angle)) in enumerate(zip(shells(), places, strict=True)):
        attrs = f'data-grain="{i + 1}"' + (' data-apex="edge"' if i >= 38 else "")
        pieces.append(g(put(chip, x, y, scale, angle), a=attrs))
    return "".join(pieces)


def row(x, y, stride, count, seed):
    return [(x + stride * j, y + (j * 13 + seed * 5) % 11 - 5,
             (seed * 23 + 17 * j) % 31 - 15) for j in range(count)]


def taller():
    # 使劲跟大件比高，最上面仍然给它留了一粒的空位。
    places = []
    for i, (x, n) in enumerate(((282, 6), (312, 5), (339, 5), (362, 4), (393, 4),
                                (426, 4), (448, 4), (471, 3), (492, 3))):
        places.extend(row(x, 925 - i * 88, 92, n, i))
    return pile(places + [(486, 118, -31), (675, 141, 24)], 1.014)


def close_ranks():
    # 两边往中间挤。留空的那一粒，谁也没肯去填。
    places = []
    for i, (x, n) in enumerate(((154, 3), (135, 3), (148, 3), (172, 3),
                                (219, 3), (291, 2), (330, 2))):
        places.extend(row(x, 864 - i * 98, 103, n, i))
        places.extend(row(998 - x, 873 - i * 98, -103, n, i + 3))
    return pile(places + [(395, 179, 17), (603, 189, -20)], 1.12)


def send_off():
    # 一粒走，三十九粒追到坡梢，又停下。留出整整两步空地。
    places = []
    for i, (x, n) in enumerate(((88, 9), (99, 8), (115, 7), (137, 6), (146, 4), (175, 3))):
        places.extend(row(x, 877 - i * 77, 81, n, i + 9))
    places.insert(6, (938, 864, 34))
    places.extend([(169, 418, -13), (347, 422, 32)])
    return pile(places, 0.887)
