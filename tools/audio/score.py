"""《沉的那头》原创谱。一个重复提问的短簧片，最后一步总有东西迟到。"""
from typing import NamedTuple

import numpy as np

from instruments import Band


class Track(NamedTuple):
    key: str
    name: str
    bars: int
    bar_sec: float
    swing: float
    trigger: str
    sources: str

    @property
    def seconds(self) -> float:
        return round(self.bars * self.bar_sec, 3)


TRACKS = [
    Track("title", "借半块", 24, 3.2, .082, "标题与选提法", "bass reed air pluck 596484 506662"),
    Track("day", "都说自己承重", 64, 3., .17, "白天路口、事、摊子、挑选", "bass reed air pluck 596484 213919"),
    Track("dusk", "还差一口", 32, 3.5, .034, "傍晚前整理", "bass air 596484 506662"),
    Track("battle-1", "压一晚·底", 48, 2.5, .066, "整晚，低音管和低音拨弦", "bass reed air"),
    Track("battle-2", "压一晚·手", 48, 2.5, .066, "压力差增加时渐入，手拍、木桶", "596484 213919"),
    Track("battle-3", "压一晚·沿", 48, 2.5, .066, "逼近水线或沾水时，急拨和短簧", "pluck reed air"),
    Track("seal", "本户没动", 40, 2.8, .012, "第八晚封口，最后一根钉崩后接压一晚", "bass reed air pluck 506662"),
    Track("ending", "空出来的脚步", 16, 3.5, .055, "结局画面，末句前停，一次", "bass reed air pluck 596484"),
]

# 四元组是小节内的格位、离根音几个半音、占几格、力度。
# 同一句里，末音常比它该落的地方晚半格。下一句可以只接其后半。
ASK = [(0, 0, 2.4, .79), (3, 1, 1.16, .60), (5, -5, 2.3, .92), (10.5, -7, 1.4, .55)]
OBJECT = [(1.5, -5, 1.9, .75), (4, -5, 1.35, .53), (7, 2, 2.4, .76), (12.5, 0, 2.7, .89)]
WEIGH = [(0, 0, 2.6, .81), (5.5, 7, 1.1, .49), (7, 6, 1.6, .67), (11, 3, 2.2, .80)]
BRIDGE = [(2, 2, 2, .68), (4, 3, 1.3, .52), (7, -2, 2.3, .91), (14, -5, 1.6, .55)]
PAUSE = [(0, -5, 1.7, .7), (3, -5, 1.55, .53), (12, -4, 1.3, .41)]
RETURN = [(3, -7, 1.4, .54), (6, -2, 1.7, .71), (8.5, 1, 1.33, .65), (10.5, 0, 3.1, .81)]
LINES = [ASK, OBJECT, WEIGH, BRIDGE, PAUSE, RETURN]


TITLE = (50, 43, 50)
DAY = (50, 50, 53, 48, 43, 51, 48, 50)
BATTLE = (50, 48, 50, 53, 51, 50)


def pedal(track: Track) -> list:
    roots = {"title": TITLE, "day": DAY, "battle-1": BATTLE, "battle-3": BATTLE}
    if track.key == "battle-2":
        return [None]*track.bars
    if track.key in roots:
        offset = -5 if track.key == "battle-3" else -12
        return [roots[track.key][i//8]+offset for i in range(track.bars)]
    return [38]*track.bars


def title(b: Band, n: int) -> None:
    phrase, j = divmod(n, 8)
    root = TITLE[phrase]
    if j in (0, 2, 5):
        b.line(n, "bass", root - 12, [(0, 0, 6, .96), (10, 7, 2, .51)])
    if j in (0, 1, 3, 6):
        b.line(n, "reed", root, LINES[(j + phrase * 2) % 6], .94)
    if j == 2:
        b.add(n, 2, "air", root + 1, .73, 5.7)
        b.add(n, 9, "air", root - 5, .60, 5)
    if j in (1, 4, 5, 6):
        b.line(n, "pluck", root + 12, [(1, 0, 2, .43), (5, 3, 1.4, .44), (8, -5, 4.5, .68)])
    if j == 7:
        b.add(n, 9.5, "hinge", 0, .34, 3)
        b.add(n, 13.5, "heel", 0, .54, 2.5)
    elif j in (0, 3, 4, 6):
        b.beat(n, "rim", "...3.....5....2.", .66)
        b.beat(n, "bucket", "6.....3....4....", .59)


def day(b: Band, n: int) -> None:
    song, j = divmod(n, 8)
    root = DAY[song]
    if n == 0:
        b.line(n, "pluck", 57, [(0, 7, 2, .69), (2, 5, 1.6, .54), (6, 0, 3, .86), (11, 1, 2, .49)])
        b.beat(n, "rim", "...5.....3..4...", .73)
        b.beat(n, "bucket", ".....5.........3", .66)
        b.add(n, 7.5, "bass", 38, .81, 4.3)
        b.add(n, 13.5, "reed", 45, .67, 1.68)
        return
    # 八个摊位。隔一个摊只剩搬货的人敲两下，闲下来再接着讲价。
    bass = (0, -5, 0, 2, 3, -2, -5, 0)[j]
    if j != 7 or song % 2:
        b.add(n, 0 if j != 4 else 1.5, "bass", root - 12 + bass, .88, 5.5)
    if j in (0, 3, 5, 6):
        b.add(n, 9 if song % 3 else 10.5, "bass", root - 5 + bass, .60, 3)
    line = LINES[(song * 3 + j + j // 2) % 6]
    if j in [(0, 2, 3, 5), (1, 2, 4, 6), (0, 3, 5, 6), (0, 4, 6)][song % 4]:
        b.line(n, "reed", root, line, .94 if song != 5 else .77)
    if j == 6 and song % 2 == 0:
        b.add(n, .75, "air", root - 5, .64, 7.3)
    if j in (1, 2, 4, 5) and song != 4:
        response = [RETURN, WEIGH, BRIDGE, OBJECT][(song + j) % 4]
        b.line(n, "pluck", root + (7 if song % 2 else 12), response, .78)
    if j == 7:
        b.beat(n, "bean", "..3.2.......2...", .68)
        if song % 2:
            b.add(n, 11.25, "reed", root - 7, .39, 1.41)
        return
    b.beat(n, "bucket", ["5........3......", "......4......2..", "4.......3......."][n % 3], .7)
    if (n + song) % 3 == 0:
        b.beat(n, "clap", "....5........2..", .72)
    if j in (2, 3, 6):
        b.beat(n, "rim", ["...3....4..2....", ".....4...3.....2"][song % 2], .76)
    if song in (1, 5, 6):
        b.beat(n, "brush", "..2....3..2...3.", .61)


def dusk(b: Band, n: int) -> None:
    phrase, j = divmod(n, 8)
    if j != 7:
        b.add(n, .5 if j == 4 else 0, "bass", 38, .84, (5., 3.4, 6., 4.)[n % 4])
    if j in (0, 2, 5, 6):
        step = [2., 5., 7., 3.5][phrase]
        b.add(n, step, "air", 38, .81, [9., 5.2, 4., 7.1][phrase])
    if j in (2, 4, 6):
        b.add(n, 11.5 if phrase < 2 else 10., "bass", 38, .48, 2.)
    if j in (1, 4, 7):
        b.beat(n, "rim", [".......3........", "....2..4.....2.."][phrase % 2], .46)
    if j == 3:
        b.add(n, 11, "hinge", 0, .26, 3.)
    if phrase > 1 and j in (0, 3, 5):
        b.beat(n, "cloth", "....2.....3...2.", .66)


def battle(b: Band, n: int, layer: int) -> None:
    phrase, j = divmod(n, 8)
    root = BATTLE[phrase]
    pivot = root + [0, -2, -5, 0, 3, 2, -5, -5][j]
    if layer == 1:
        b.add(n, 0, "bass", pivot - 12, .99, 4.4)
        if j in (0, 1, 3, 4, 6):
            b.add(n, 9 if phrase % 2 else 10., "bass", pivot - 5, .73, 2.2)
        if j in (0, 2, 3, 5, 6):
            b.line(n, "reed", root, LINES[(phrase + j) % 6], .82)
        if j == 4:
            b.add(n, .5, "air", root - 5, .76, 6.)
            b.add(n, 9.5, "reed", root - 4, .64, 1.8)
        if j == 7:
            b.add(n, 8, "reed", pivot, .58, 2.2)
    elif layer == 2:
        hands(b, n, phrase, j)
    else:
        string = [(0, 0, 1.8, .91), (3, 7, 1.3, .52), (6, 0, 1.3, .58), (9, 1, 2, .82),
                  (12, -5, 2.2, .68), (14.5, 0, 1.3, .49)]
        if j in (0, 1, 3, 4, 6):
            b.line(n, "pluck", pivot + 12, string if (n + phrase) % 3 else RETURN, .91)
        if j in (2, 4, 5):
            b.line(n, "reed", root + 7, LINES[(phrase + j + 2) % 6][:3], .65)
        if j == 7:
            b.line(n, "pluck", pivot + 12, [(5, 0, 1.8, .53), (14, 1, 1.6, .61)])


def hands(b: Band, n: int, phrase: int, j: int) -> None:
    if j == 7:
        b.beat(n, "bucket", "6..3...........3")
        return
    b.beat(n, "bucket", ["7.....5....4....", "7..3.....4...5..", "6.....5...3..6.."][n % 3])
    b.beat(n, "heel", ["6.......4.......", "...3....6.....4."][j % 2], .73)
    palm = ["....5.......3...", "....3........5..", "......4.....3..."][phrase % 3]
    b.beat(n, "cloth" if j in (1, 4) else "clap", palm, .78)
    if j in (1, 3, 5, 6):
        b.beat(n, "rim", ["..4....5.2....3.", "..4..2...4.2...4"][phrase % 2])
    if j in (2, 4, 6):
        b.beat(n, "bean", "....3..2..4..2..")
    if j == 3 or phrase in (1, 5):
        b.beat(n, "brush", "..3...2...4...3.")


def seal(b: Band, n: int) -> None:
    phrase, j = divmod(n, 8)
    # 听起来总有四下，第几下被捂住逐段前移。让真正崩掉的钢钉独占高频。
    for i, step in enumerate((0., 3.5, 7.5, 12.)):
        if j == 7 and i > 0:
            continue
        if i == (3 - phrase) % 4:
            b.add(n, step, "cloth", 0, .51, 1.7)
        else:
            b.add(n, step, "heel", 0, [.91, .48, .72, .56][i], 2.7)
    if j in (0, 2, 4, 6):
        b.add(n, 0, "air", 38, .81, [6, 7.5, 5.1, 8.4][j // 2])
        b.add(n, 11, "reed", 39, .56, 1.74)
    if j in (1, 3, 5):
        b.line(n, "bass", 38, [(0, 0, 3.8, .87), (7.5, -1, 1.9, .58), (12, 0, 2.7, .77)])
        b.add(n, 4, "pluck", 57 + (0, -2, 1, 0, -1)[phrase], .53, 2.4)
    if j == 6:
        b.add(n, 8.5, "hinge", 0, .31, 2.7)
    if j == 7:
        b.add(n, 11.5, "reed", 38, .84, 1.4)


def ending(b: Band, n: int) -> None:
    if n in (0, 4, 8, 12):
        b.add(n, 0, "bass", 38, .8, 6)
        b.line(n, "reed", 50, ASK[:max(1, 4 - n // 4)], .82)
    if n in (1, 5, 6, 9):
        b.line(n, "pluck", 57, RETURN[:3], .77)
    if n in (2, 7, 11):
        b.add(n, 1, "air", 45, .63, 6)
        b.add(n, 8, "air", 43, .59, 4)
    if n not in (3, 10, 14, 15):
        b.beat(n, "rim", ".....4......3...", .76)
    if n == 13:
        b.add(n, 3., "bass", 38, .52, 5)


def compose(track: Track) -> np.ndarray:
    band = Band(track.key, track.bars, track.bar_sec, track.swing, loop=track.key != "ending")
    pieces = {"title": title, "day": day, "dusk": dusk, "seal": seal, "ending": ending}
    for n in range(track.bars):
        if track.key.startswith("battle-"):
            battle(band, n, int(track.key[-1]))
        else:
            pieces[track.key](band, n)
    print(f"{track.key} {track.bars} 小节，{band.count} 个音", flush=True)
    return band.mix()
