"""复刻时共用的通孔、方块和短线，尺寸仍按母版 1024 画布。"""

from parts import HERE
from press import B, K, P, U, V, beam, p, put


def white(path):
    return p(path, P)


def block(x, y, size=100, deg=0, color=K):
    """流通的块没有钱眼，两侧是短平面。"""
    return put(p("M-50 -43L39 -49L51 -36L47 43L-41 50L-51 36Z", color),
               x, y, size / 100, deg)


def ring(x, y, size, deg=0, color=K):
    return put(p("M-96 -28Q-67 -113 19 -100Q94 -88 99 -9Q94 85 15 99"
                 "Q-95 98 -96 -28ZM-56 -16Q-41 -67 17 -59Q69 -39 55 21"
                 "Q37 69 -21 51Q-64 30 -56 -16Z", color), x, y, size / 200, deg)


def ripple(x, y, w, deg=0, color=K):
    return put(p("M-234 19Q-278 -12 -102 -37L-152 -6L-202 6"
                 "Q-40 37 186 -9L123 -33Q362 -6 156 28L-68 48Z", color),
               x, y, w / 480, deg)


def cord(x, y, count, step=60, angle=0, color=P):
    data = "".join(put(p("M-14 31L-4 9L27 -33L39 -28L11 18L2 32Z", color),
                       i * step, 0) for i in range(count))
    return put(data, x, y, 1, angle)


def foam(x, y, diameter):
    """泡沫中心透空，只有细边与不匀的拼口。"""
    return put(p("M-86 -43Q-41 -122 45 -83Q118 -42 83 45Q35 120 -49 84"
                 "Q-118 35 -86 -43ZM-63 -31Q-25 -97 41 -54Q84 -25 58 37"
                 "Q28 82 -35 61Q-85 32 -63 -31Z"), x, y, diameter / 194)
