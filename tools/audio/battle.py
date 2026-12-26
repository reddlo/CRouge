"""战斗的触感配方。这里的 f 是各件物体的腔频，不走十二平均律。"""
import numpy as np

from cues import Cue
from foley import Foley, RATE, band, fold, put, rng_for, scaled, time


def rain_side(seconds: float, rng: np.random.Generator) -> np.ndarray:
    a = Foley(seconds + 1, rng)
    t = time(seconds + 1)
    wash = a.noise(seconds + 1, 155, 2250) * .81 + a.noise(seconds + 1, 2900, 9200) * .29
    a.y += wash * (.72 + .11 * np.cos(t * 1.4) + .07 * np.sin(t * 3.17))
    for _ in range(int(seconds * 59)):
        a.bubble(a.u(.01, seconds + .98), a.u(630, 5180), a.u(.018, .115))
    for _ in range(int(seconds * 5)):
        a.hit(a.u(.01, seconds + .95), a.u(216, 920), a.u(.028, .23), .015, "pot", .32)
    return fold(a.y, seconds)


def bed(cue: Cue, rng: np.random.Generator) -> np.ndarray:
    if cue.key == "rain":
        left = rain_side(cue.seconds, rng)
        right = rain_side(cue.seconds, rng)
        return np.column_stack((left + .35 * right, right + .35 * left))
    a = Foley(cue.seconds + 1., rng)
    tight = cue.key == "stress"
    t = 0.
    while t < cue.seconds + 1:
        length = a.u(.105, .42) if tight else a.u(.29, .78)
        a.strain(t, length, a.u(113, 177) if tight else a.u(49, 89), a.u(.5, .97), float(tight))
        a.rub(t, length, 115, 2540 if tight else 630, .19, .16, .70)
        if a.u() < .43:
            a.rip(t + length * .32, length * .28, 743 if tight else 227, .15, 7)
        t += length * a.u(.64, 1.09)
    return fold(band(a.y, 65, 6900), cue.seconds)


def fall(key: str, a: Foley) -> None:
    if key == "square":
        a.hit(.007, 119, 1., .067, hard=.39)
        a.hit(a.u(.016, .029), 166, .48, .035, hard=.49)
        a.rub(.013, .085, 90, 1600, .23)
    elif key == "round":
        a.hit(.007, 182, 1., .041, "pot", .45)
        a.wheel(.044, .285, .97, 177, True)
    elif key == "soft":
        a.hit(.008, 107, .86, .027, "skin", .23, .66)
        a.rub(.011, .067, 420, 7900, .81, .03)
        a.water(.018, .193, .53, 340, -.78, 233)
        a.bubble(.119, 197, .32, .88)
    else:
        a.air(.005, .281, 1., True)
        a.hit(.252, 199, .47, .029, "skin", .11, -.27)
        a.bubble(.264, 480, .27)


def count(key: str, a: Foley) -> None:
    index = ("one", "two", "three", "four").index(key)
    f = (264, 328, 402, 502)[index]
    gap = (.0, .087, .069, .061)[index]
    for i in range(index + 1):
        last = i == index
        at = .012 + i * gap
        a.hit(at, f if last else f * .86, 1. if last else .74, .042 if last else .022, hard=.71)
        a.hit(at + .0018, 126, .56 if last else .34, .040, hard=.19)
    # 留一小口净空给木敲。收尾的水声也在同一个文件，不能被抢掉。
    at = .012 + index * gap
    a.slurp(at + .078, .126, .43, 243 + 53 * index)
    a.hit(at + .152, 184 + index * 42, .17, .016, "pot", .28)


def drops(key: str, a: Foley) -> None:
    if key == "dip":
        a.hit(.009, 172, .85, .058, "pot", .34)
        a.bubble(.021, 122, .62, -.24)
        a.slurp(.041, .335, .96, 247)
    elif key == "spill":
        a.hit(.008, 205, .62, .036, "pot")
        a.water(.025, .536, .93, 580, -1.5, 305)
        a.rub(.097, .389, 84, 730, .93, .19, .49)
        a.water(.292, .308, .57, 740)
    elif key == "steal":
        a.slurp(.009, .194, 1., 441)
        a.hit(.172, 306, .42, .02, "pot")
    elif key == "cut":
        a.hit(.008, 277, .81, .025, hard=.35)
        a.water(.029, .245, 1., 506, -1.6)
        a.bubble(.187, 166, .48)
    elif key == "snap":
        a.hit(.009, 127, .95, .048)
        a.rip(.009, .07, 730, .94, 12)
        a.hit(.029, 1179, .82, .089, "iron", .83, .11)
        a.air(.035, .191, .31, False)
        a.hit(.273, 952, .43, .053, "iron")
        a.hit(.401, 806, .20, .023, "iron")


def water(key: str, a: Foley) -> None:
    if key == "sink":
        a.hit(.010, 98, .68, .035, "skin", .27, .5)
        a.bubble(.018, 143, 1., -.43)
        a.water(.017, .311, .87, 613, 1.2, 278)
        a.water(.21, .193, .57, 1105)
    elif key == "pour":
        a.hit(.013, 256, .32, .058, "pot")
        a.water(.009, .315, 1., 442, 1.51, 385)
        a.slurp(.116, .162, .51, 313)
    elif key == "overflow":
        a.water(.003, .161, .91, 1221, .7)
        a.water(.093, .164, .68, 931, -.6)
    elif key == "waste":
        for i in range(6):
            a.bubble(.018 + i * .043, a.u(441, 1483), .8 - i * .09)
    elif key == "drain":
        a.air(.004, .23, .52, True)
        a.slurp(.056, .211, 1., 481)
    elif key == "tide":
        a.rub(.008, .435, 75, 1270, .8, .39, 1.)
        a.water(.092, .32, .46, 730, -1.)
    elif key == "rise":
        a.rub(.006, .572, 82, 625, .86, .26, .95)
        a.water(.023, .583, .64, 512, 2.4, 297)
        for i in range(6):
            a.bubble(.067 + i * .079, a.u(167, 241) * 1.32 ** i, .43)


def move(key: str, a: Foley) -> None:
    if key == "roll":
        a.wheel(.005, .309, 1., 152, False)
        a.hit(.296, 131, .64, .024, hard=.28)
    elif key == "push":
        a.rub(.009, .187, 105, 2140, .67, .14)
        a.strain(.005, .162, 77, .62, .48)
        a.hit(.157, 129, .43, .024)
    elif key == "split":
        a.hit(.008, 214, .81, .026)
        a.rip(.009, .146, 562, .9, 24, 1.48)
        a.hit(.147, 176, .4, .034)
    elif key == "join":
        a.hit(.009, 164, .79, .031)
        a.hit(.056, 118, .95, .045, hard=.36)
    elif key == "cross":
        a.rub(.007, .217, 280, 3170, .62, .29)
        a.hit(.019, 216, .71, .034)
        a.hit(.151, 391, .7, .029)
    elif key == "carve":
        for t in [.009, .107]:
            a.rub(t, .092, 920, 5840, .57)
            a.rip(t, .079, 818, .46, 8, 1.47)
    elif key == "pin":
        a.hit(.009, 1345, 1., .058, "iron", .93)
        a.hit(.015, 132, .97, .047)
        a.rip(.011, .063, 463, .26, 9)
    elif key == "block":
        a.hit(.009, 218, 1., .042, hard=.82)
        a.hit(.075, 253, .39, .023)
    elif key == "stick":
        a.rip(.008, .177, 611, .42, 10, .69)
        a.bubble(.032, 211, .61, .89)
        a.hit(.173, 133, .62, .023, "skin", .17, .6)


def mouth(key: str, a: Foley) -> None:
    if key == "smear":
        a.hit(.008, 173, .9, .034, "skin", .42, .42)
        a.water(.018, .131, .51, 661)
        a.rub(.032, .207, 151, 2570, .52, .22, .95)
    elif key == "lid":
        a.hit(.009, 501, .62, .022, "pot")
        a.hit(.041, 158, 1., .024, hard=.61)
        a.rip(.041, .028, 530, .28, 5)
    elif key == "open":
        a.hit(.009, 244, .66, .026, "pot")
        a.air(.014, .164, .33, True)
        a.hit(.123, 561, .68, .056, "pot", .52, -.16)
    elif key == "peel":
        a.rip(.005, .115, 411, .45, 11)
        a.hit(.099, 264, .59, .027, "skin", .18, -.56)
    elif key == "leak":
        a.air(.006, .141, .73, False)
    elif key == "pop":
        a.hit(.006, 482, 1., .013, "skin", .85, .83)
        a.rub(.007, .126, 811, 9390, .81)
    elif key == "gulp":
        a.wheel(.008, .131, .89, 195, False)
        a.bubble(.124, 132, .71)
        a.hit(.129, 113, 1., .037, "pot", .25, .21)


def details(key: str, a: Foley) -> None:
    # 相同的榫头在架子、肚里、板底各有不同厚度和回弹。
    profiles = {
        "ring": (345, .026, "skin", .42, .38),
        "answer": (489, .022, "oak", .58, -.08),
        "plank": (108, .071, "oak", .59, .04),
        "notch": (758, .013, "oak", .91, .02),
        "store": (314, .037, "pot", .37, .11),
        "tip": (198, .041, "pot", .63, -.16),
        "lever": (149, .045, "oak", .39, .04),
        "miss": (126, .019, "skin", .24, .11),
        "limit": (389, .015, "oak", .72, .02),
    }
    f, decay, kind, hard, bend = profiles[key]
    a.hit(.007, f, 1., decay, kind, hard, bend)
    if key in {"notch", "miss", "lever"}:
        a.rub(.008, .119, f, f * 8, .61, .23)
    if key in {"limit", "store", "tip", "lever", "plank"}:
        a.hit(.075 if key != "limit" else .042, f * 1.31, .57, decay * .61, kind)


def outcome(key: str, a: Foley) -> None:
    if key == "win":
        a.water(.01, 1.14, .69, 643, -1.42, 328)
        a.hit(.07, 222, .73, .137, "pot")
        a.slurp(.571, .377, .51, 189)
        a.hit(.934, 118, .88, .12, hard=.35)
        a.hit(1.039, 291, .35, .075)
    elif key == "lose":
        a.strain(.009, .633, 74, .79, .58)
        for i in range(5):
            a.hit(.109 + .072 * i, 331 - 49 * i, .51 + i * .086, .054, "pot", .38)
        a.hit(.827, 152, .58, .106, "pot", .19)
        a.bubble(1.082, 483, .24)
    else:
        a.hit(.009, 208, .72, .081)
        a.hit(.242, 209, .71, .083)
        a.strain(.357, .319, 71, .38, .32)


RECIPES = [
    (fall, "square round soft gas"),
    (count, "one two three four"),
    (drops, "dip spill steal cut snap"),
    (water, "sink pour overflow waste drain tide rise"),
    (move, "roll push split join cross carve pin block stick"),
    (mouth, "smear lid open peel leak pop gulp"),
    (outcome, "win lose draw"),
]


def synth(cue: Cue, take: int) -> np.ndarray:
    rng = rng_for(cue.key, take)
    if cue.group in {"air", "beam"}:
        return bed(cue, rng)
    a = Foley(cue.seconds, rng)
    recipe = next((fn for fn, keys in RECIPES if cue.key in keys.split()), details)
    recipe(cue.key, a)
    return a.y
