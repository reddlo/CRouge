"""小实件。承力轮廓、内腔及刀口仍由 carve 和母版处理。"""

from parts import BALL, LIP, TENON
from press import K, U, V, p, put


def lip(x, y, scale=0.91, angle=0):
    return put(LIP, x, y, scale, angle)


def ball(x, y, scale=1, angle=0):
    return put(BALL, x, y, scale, angle)


def foot(x, y, scale=1, angle=0):
    return put(TENON, x, y, scale, angle)


def band(x, y, scale, angle=0, color=U):
    return put(p("M-97 -33L91 -25L107 23L-84 31Z", color), x, y, scale, angle)


def rivet(x, y, scale, color=K):
    return put(p("M-45 -9L-33 -41L-4 -54L35 -42L51 -3L31 34L-11 43L-47 23Z", color),
               x, y, scale)


def rag(x, y, scale, angle, color=V):
    return put(p("M-76 -25L17 -24L79 -6L52 24L-55 43L-68 23Z", color), x, y, scale, angle)
