"""六种弯法。保留磨过的握片、一开一合的扣耳，轮廓先说清怎么弯。"""

import argparse
from xml.etree import ElementTree as ET

from portraits import HERE, OUT, STYLE, save_pair
from cutout import Pose, compare, check_knives
from neighbors import tile, silhouette_sheet, export, sample
from PIL import Image
from press import U, V, cuts, p, put
from residents import grip, lug
import check


def ears(left=166, right=835, y=782):
    # 扣耳上铆的是扁销，铰接处照样留着母版的断口。
    a = lug(left, y, 2) + lug(right, y - 35, 21, True)
    pin = p("M-48 -18L27 -26L47 0L32 27L-43 19Z", V)
    pin += p("M-27 -9L23 -12L5 6L-35 9Z")
    return a + put(pin, left + 27, y - 71, 1, -4) + put(pin, right, y - 95, 1, 15)


def regular():
    b = p("M104 727L111 490L151 362L236 239L345 179L516 152L679 168L793 240L877 362L912 501"
          "L905 708L782 694L776 476L730 371L646 307L505 278L381 298L282 383L236 507L226 729Z")
    b += grip(535, 206, 2) + ears()
    b += cuts((153, 471, -67, 152, 16), (844, 430, 81, 123, 8))
    return Pose("front", (162, 835), b)


def together():
    # 高而瘦。肩膀仍然分开，靠近的是下头两个扣耳。
    b = p("M378 80L642 68L771 207L788 325L738 519L681 645L683 725L588 714L581 602L645 361"
          "L623 264L528 197L424 216L358 308L373 446L447 646L439 769L336 754L313 656"
          "L219 419L232 207Z")
    b += p("M323 678L453 655L450 699L333 731ZM578 646L682 671L694 725L572 694Z", U)
    b += grip(500, 143, 9) + ears(401, 612, 854)
    b += cuts((305, 335, 78, 149, 16), (736, 254, 92, 123, 8))
    return Pose("inward", (397, 904), b)


def hooked():
    # 下端向两边反卷。耳仍铰在臂内侧，不能把闭耳也拆成断口。
    b = p("M45 453L117 402L190 508L119 492L127 588L162 661L206 630L224 441L203 258L284 191L453 166"
          "L785 200L839 296L785 502L784 648L857 647L889 574L895 482L821 503L919 386L989 452L1003 597"
          "L943 755L832 804L688 768L669 625L681 437L706 304L492 287L339 313L344 518"
          "L311 745L242 795L112 780L26 672L25 559Z")
    b += p("M43 521L121 513L124 541L32 567ZM895 507L989 481L992 530L893 548Z", U)
    b += grip(531, 226, 9) + ears(243, 760, 806)
    b += cuts((272, 326, 84, 173, 16))
    return Pose("outward", (247, 851), b)


def slouch():
    b = p("M76 752L86 359L118 254L212 223L321 299L454 400L568 403L763 262L846 266"
          "L912 353L948 721L807 741L766 423L673 501L556 541L430 527L287 467L219 391L207 730Z")
    b += grip(526, 439, 2) + ears(153, 855)
    b += p("M109 358L128 269L219 243L184 334ZM794 293L837 294L880 371L823 353Z", U)
    b += cuts((157, 416, 93, 197, 16), (863, 462, 82, 135, 16))
    return Pose("down", (849, 829), b)


def another():
    b = p("M65 723L100 444L164 271L291 147L479 91L666 132L793 189L893 341L952 651"
          "L847 688L801 408L699 264L568 215L423 208L266 293L204 476L179 740Z")
    b += p("M250 740L238 519L300 389L435 302L596 304L729 407L780 537L752 735L664 720"
           "L676 568L640 479L555 423L445 439L363 517L362 725Z")
    b += p("M255 500L277 437L377 483L357 538ZM627 478L586 441L712 394L744 443Z", V)
    b += p("M131 625L344 625L363 712L301 757L111 711ZM663 630L911 571L926 667L678 745Z")
    b += p("M150 651L331 637L345 683L158 701ZM689 654L879 608L897 651L680 707Z", U)
    b += grip(475, 156, -14) + ears(179, 824)
    b += cuts((161, 395, -64, 116, 8))
    return Pose("inward", (188, 833), b)


def pocked():
    b = p("M79 722L90 632L157 620L155 573L93 549L103 400L178 378L174 328L119 314"
          "L133 200L253 150L308 206L353 198L346 124L577 147L688 132L688 181L739 208"
          "L793 152L928 213L931 364L842 388L851 446L947 440L942 594L881 587L866 642"
          "L941 672L936 719L759 735L742 537L755 283L301 303L267 467L303 710Z"
          "M208 269L218 221L259 239L270 276L233 296ZM805 483L866 494L872 537L819 552L788 525Z"
          "M185 650L228 589L261 628L239 672L197 687Z")
    b += p("M150 559L176 572L179 634L93 654L94 628L151 614ZM140 313L191 316L214 393"
           "L107 422L105 397L171 373L167 339ZM853 364L915 351L932 363L847 394L861 431"
           "L909 430L854 461L812 395ZM883 585L869 646L937 678L885 673L840 657L855 580Z", U)
    b += p("M231 186L276 249L375 226L348 196L305 203L255 151ZM652 147L656 211L743 250"
           "L803 171L786 154L733 206L687 173L687 136Z", V)
    b += grip(535, 207, 2) + ears(176, 827)
    b += cuts((221, 443, 92, 116, 16), (786, 307, 91, 173, 8))
    return Pose("front", (181, 836), b)


BENDS = {"周正": ("plain", regular), "并脚": ("jia", together), "两头钩": ("gou", hooked),
         "塌腰": ("dou", slouch), "弯里弯": ("tao", another), "一身坑": ("ding", pocked)}
MASTER = {"平常": ("idle", "right", (154, 807)), "携物": ("carry", "left", (149, 808)),
          "离地": ("aloft", "up", (140, 479)), "最后一件": ("last", "down", (175, 786))}
FOLDER = HERE / "bends"
KEY = "tishou"


def plans():
    for code, face, pivot in MASTER.values():
        src = STYLE / f"characters/handle-{code}.svg"
        yield "提手", KEY, code, Pose(face, pivot, ""), src, OUT / KEY / f"{code}.png"
    for code, fn in BENDS.values():
        src = FOLDER / f"{code}.svg"
        yield "提手", KEY, code, fn(), src, OUT / KEY / f"{code}.png"


def draw(jobs):
    new = []
    for _, key, code, pose, src, _ in jobs:
        if src.parent == FOLDER:
            save_pair(src.with_suffix(""), pose.svg(key, code))
            new.append(src)
    save_pair(HERE / "sheets/bends", tile(new, 3, 406))
    silhouette_sheet(new, 3).save(FOLDER / "silhouettes.png")


def validate(jobs):
    check.expect(check.check(FOLDER) == 0, "弯法母版未过")
    check.expect(len(BENDS) == 6 and len(jobs) == 10, "弯法或提手动作缺张")
    masks = {}
    originals = {}
    for _, key, code, pose, src, _ in jobs:
        root = ET.parse(src).getroot()
        with Image.open(src.with_suffix(".png")) as pic:
            check.expect(pic.getpixel(pose.pivot)[3] >= 128, f"{code} 支点悬空")
            if src.parent != FOLDER:
                check.check_resident(root, pic, originals)
                continue
            check.expect(root.get("data-object") == key and root.get("data-state") == code, f"{src} 名称错")
            lugs = [g.get("data-lug") for g in root.iter() if g.get("data-lug")]
            check.expect(sorted(lugs) == ["closed", "open"], f"{code} 扣耳须为一闭一开")
            check.expect([g.get("data-grip") for g in root.iter() if g.get("data-grip")] == ["worn"],
                         f"{code} 握片错误")
            check.expect(pic.crop((462, 558, 562, 712)).getbbox() is None, f"{code} 拱心未空")
            feet = [pic.crop((x, 0, x + 512, 1024)).getbbox()[3] for x in (0, 512)]
            check.expect(abs(feet[0] - feet[1]) <= 3, f"{code} 扣耳没落在同一板面")
            check_knives(root, src)
            masks[code] = sample(src)
    compare("六种弯法", masks)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("proof", "publish", "check"))
    parser.add_argument("--skip-engine", action="store_true")
    args = parser.parse_args()
    jobs = list(plans())
    if args.action == "proof":
        draw(jobs)
    validate(jobs)
    if args.action != "proof":
        states = {k: row[0] for k, row in (MASTER | BENDS).items()}
        export(jobs, args.action == "publish", args.skip_engine, states)


if __name__ == "__main__":
    main()
