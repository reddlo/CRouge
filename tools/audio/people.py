"""居民的一个动作就是一句话。用不同的接触面、松紧、先后和余音区分人物。"""
import numpy as np

from cues import Cue
from foley import RATE, Foley, band, edges, put, rng_for, scaled, time
from grain import knock, slice_at


def scrap(a: Foley, number: int, take: int, at: float, start: float, sec: float,
          speed: float = 1., volume: float = .79, low: int = 85, high: int = 11600) -> None:
    v = speed * (.89, 1.03, .96, 1.09)[take - 1]
    x = slice_at(number, start, sec, v, min(.018, sec * .12))
    put(a.y, scaled(band(x, low, high)), at, volume)


def leads(key: str, a: Foley, take: int) -> None:
    i = take - 1
    if key == "dianzi":
        off = (0., .039, .081, .123)
        for j, t in enumerate(off):
            v = .85 if i == j else .45
            put(a.y, knock(j + i, .56 + .048 * j), .012 + t, v)
            a.hit(.021 + t, 178 + 26 * j, .45 * v, .021, hard=.29)
        a.rub(.007, .206, 167, 1530, .32, .17, .56)
    elif key == "yidui":
        scrap(a, 269347, take, .008, (.19, .60, .86, 1.16)[i], .35, .93, .99)
        for j in range(14):
            at = .021 + j * a.u(.017, .023)
            a.hit(at, a.u(612, 1071), a.u(.09, .26), .009, "pot", .55)
        a.hit(a.u(.385, .428), a.u(709, 865), .31, .017, "pot", .61)
    elif key == "daodao":
        scrap(a, 559079, take, .008, (.12, .57, .89, 1.19)[i], .412, .88, .91, 132)
        a.strain(.069, .28, a.u(144, 177), .26, .93)
        a.rub(.089, .266, 558, 3630, .32, .7, .73)
        a.hit(.351, 276, .41, .018, "skin", .28, -.27)
    elif key == "qianqian":
        scrap(a, 508178, take, .006, (.17, .45, .75, 2.09)[i], .295, 1.18, .86, 670)
        a.hit(.017, 516, .22, .058, "pot", .18)
        a.water(.027, .206, .28, 1322)
        a.bubble(a.u(.297, .327), a.u(854, 1180), .47)
        a.bubble(.39, a.u(1277, 1466), .19)
    elif key == "fengkou":
        put(a.y, knock(i, .52), .009, .55)
        a.hit(.018, a.u(82, 107), .85, .017, "skin", .17)
        a.hit(.013, 263, .52, .009, "pot", .17)
        # 单只闷击。封口自己立刻从里面把余音按掉。
        a.y = band(a.y, 59, 824, 3) * np.exp(-time(.22) / .039)


def yard(key: str, a: Foley, take: int) -> None:
    i = take - 1
    if key == "shailiangtian":
        scrap(a, 245839, take, .005, (.16, .42, .69, .99)[i], .45, 1.08, .84, 108, 4180)
        for at in [.03, a.u(.21, .29)]:
            a.rub(at, .204, 120, 4600, .44, .19, .23)
            a.hit(at + .054, a.u(104, 160), .38, .018, "skin", .13, .27)
    elif key == "yiduzi":
        a.hit(.011, 213, .82, .051, "skin", .27, .69)
        a.air(.025, a.u(.392, .479), .54, False)
        a.rub(.143, .293, 660, 1200, .18, .11, .46)
    elif key == "xiangdehen":
        a.rub(.005, .105, 652, 3305, .20)
        a.hit(.054, 483, .72, .23, "iron", .42)
        a.hit(.061, a.u(488, 498), .31, .21, "iron", .29)
        a.hit(.19, 485, .12, .119, "iron", .18)
    elif key == "gedai":
        put(a.y, knock(i, .55), .004, .42)
        a.hit(.012, 149, .79, .042, "pot", .39)
        t = a.u(.169, .216)
        a.hit(t, 634, .42, .033, "pot", .62)
        a.hit(t + .068, 677, .33, .023, "pot", .54)
        a.hit(.32, 154, .33, .029, "pot", .26)


def estuary(key: str, a: Foley, take: int) -> None:
    i = take - 1
    if key == "chengzhe":
        a.rub(.003, .308, 58, 600, .51, .21, .62)
        a.hit(.049, 87, .77, .084, "skin", .19, .4)
        scrap(a, 269347, take, .122, (.21, .57, .72, .99)[i], .22, .69, .33, 172, 1749)
        for at in [.293, a.u(.39, .45)]:
            a.hit(at, a.u(392, 551), .33, .033, hard=.49)
    elif key == "nazhene":
        a.rub(.007, .356, 68, 1287, .65, .18, .89, .91)
        scrap(a, 559079, take, .008, (.19, .56, .75, 1.09)[i], .35, .54, .53, 69, 1760)
        scrap(a, 577648, take, .125, .63 + .158 * i, .262, .59, .49, 91, 1635)
        a.hit(.324, 106, .76, .054, hard=.22)
    elif key == "zhanguang":
        a.rip(.009, .183, 986, .36, 15, .64)
        scrap(a, 547446, take, .082, (.065, .636, 1.19, 2.32)[i], .201, 1.23, .68, 440)
        a.bubble(.194, 431, .43, .73)
        a.hit(.268, 897, .42, .013, hard=.79)


def crack(key: str, a: Foley, take: int) -> None:
    i = take - 1
    if key == "louwang":
        a.hit(.018, 147, 1., .053, "skin", .27, -.43)
        scrap(a, 559079, take, .038, (.04, .44, .86, 1.18)[i], .192, 1.12, .41)
        a.rip(.071, .113, 497, .18, 9, 1.3)
        a.hit(.208, 657, .46, .026, "pot")
        a.bubble(a.u(.36, .41), 615, .28)
    elif key == "biehuang":
        a.hit(.007, 678, .44, .048, "pot", .35)
        scrap(a, 198473, take, .017, .29 + i * .65, .211, 1.31, .75, 420)
        scrap(a, 547446, take, .19, (.053, .624, 1.161, 2.31)[i], .24, .58, .59, 131, 838)
        a.bubble(.292, a.u(139, 177), .57, -.34)
    elif key == "liangpian":
        high, low = (1.27, .70)
        gap = a.u(.095, .141)
        put(a.y, knock(i, high), .009, .78)
        put(a.y, knock(i + 1, low), .009 + gap, .85)
        a.rub(.086 + gap, .119, 271, 1164, .22)
        a.hit(.039 + gap, 165, .47, .032, hard=.26)


def crossroads(key: str, a: Foley, take: int) -> None:
    i = take - 1
    if key == "aigeer":
        scrap(a, 248036, take, .005, (.06, .44, .75, 1.54)[i], .389, .73, .49)
        for j, at in enumerate([.021, .092, .178, .275, .379]):
            a.hit(at, 1401 - j * 175, .29 + j * .056, .046, "iron", .48)
    elif key == "xianyazhe":
        a.hit(.014, a.u(131, 157), .84, .098, "pot", .24, .14)
        a.wheel(.105, .189, .62, 214, False)
        a.hit(.301, 226, .63, .051, "pot", .22)
        a.y = band(a.y, 86, 984, 3)
    elif key == "guotang":
        a.air(.003, .212, .63, True)
        a.air(.209, .268, .54, False)
        t = time(.55)
        for j, hz in enumerate([320, 651, 956]):
            a.y += scaled(band(a.y, hz * .96, hz * 1.04), .44 / (1 + j))
        a.y += .49 * np.roll(a.y, int(RATE * a.u(.059, .078))) * (t > .081)
    elif key == "meichai":
        scrap(a, 344433, take, .004, (.034, .47, .84, 1.49)[i], .297, .87, .91)
        a.rub(.205, .144, 857, 7038, .35, .23, .43)
        a.hit(.319, 519, .25, .012, "skin")
    elif key == "diandian":
        a.hit(.007, 344, .71, .051, "pot", .43)
        put(a.y, knock(i, .84), .077, .57)
        a.hit(.182, 249, .61, .042, "pot", .34)
        a.hit(.296, 328, .38, .027, "pot", .21)
        a.hit(.377, 241, .17, .024, "pot", .19)


def ui(key: str, a: Foley, take: int) -> None:
    i = take - 1
    if key == "lift":
        scrap(a, 559079, take, .005, .27 + .41 * i, .101, 1.28, .34)
        a.hit(.061, 419, .72, .026, "oak", .35, -.12)
    elif key == "place":
        put(a.y, knock(i, .77), .004, .66)
        a.hit(.021, 159, .81, .032, hard=.41)
    elif key == "reject":
        for t, hz in [(.007, 274), (.089, 172)]:
            a.hit(t, hz, .82, .018, "skin", .41, .21)
            a.rub(t, .087, 223, 1445, .38)
    elif key in {"buy", "sell"}:
        buy = key == "buy"
        scrap(a, 269347, take, .053, .37 + i * .351, .213, 1.32, .18 if buy else .45)
        times = [.007, .082, .172] if buy else [.008, .059, .108, .139, .237]
        for j, at in enumerate(times):
            k = j if buy else 2 - .5 * j
            a.hit(at, 412 - k * 98, .84 - .203 * k, .026, hard=.55)
    elif key == "merge":
        put(a.y, knock(i, 1.01), .012, .63)
        put(a.y, knock(i + 1, .81), .071, .61)
        a.strain(.081, .146, 98, .22, .4)
        a.hit(.213, 122, 1., .055, hard=.51)
    elif key == "nest":
        put(a.y, knock(i, 1.17), .008, .76)
        a.wheel(.037, .184, .69, 396, True)
        a.hit(.167, 177, .82, .055, "pot", .32)
    elif key == "swap-part":
        scrap(a, 248036, take, .015, .127 + .517 * i, .214, 1.03, .54)
        a.hit(.029, 788, .52, .028, "iron", .54)
        a.rip(.144, .087, 832, .27, 8)
        a.hit(.259, 242, .91, .038, hard=.78)
    elif key == "page":
        scrap(a, 344433, take, .007, (.267, .66, .89, 1.57)[i], .142, .85, .34, 199, 5800)
        a.rub(.005, .218, 253, 4529, .48, .27, .47)
        a.hit(.168, 332, .24, .014, "skin", .25)


def synth(cue: Cue, take: int) -> np.ndarray:
    a = Foley(cue.seconds, rng_for(cue.key, take))
    if cue.group == "ui":
        ui(cue.key, a, take)
    else:
        for fn in [leads, yard, estuary, crack, crossroads]:
            fn(cue.key.removeprefix("talk-"), a, take)
    return edges(a.y, .003, .032)
