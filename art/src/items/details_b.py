"""小构件按接缝落刀。钱是实心小方块，泡和绳眼要能透出底色。"""

from parts import p, put
from press import K, beam, n


def _round(rx, ry):
    x, y = n(rx), n(ry)
    u, v = n(rx * .56), n(ry * .56)
    return (f"M-{x} 0C-{x} -{v} -{u} -{y} 0 -{y}C{u} -{y} {x} -{v} {x} 0"
            f"C{x} {v} {u} {y} 0 {y}C-{u} {y} -{x} {v} -{x} 0Z")


def dot(x, y, rx, ry=None, angle=0, ink=K):
    return put(p(_round(rx, ry or rx), ink), x, y, 1, angle)


def eye(x, y, rx, ry, width, angle=0, ink=K):
    return put(p(_round(rx, ry) + _round(rx - width, ry - width), ink), x, y, 1, angle)


def brick(x, y, size, angle=0, ink=K):
    # 散块和入缝的块都保留一角崩边。没有钱眼、圆缘或印字。
    block = p("M-50 -46L36 -50L51 -36L49 48L-46 50Z", ink)
    return put(block, x, y, size / 100, angle)


def net(rows, width, ink=K):
    """各排结点错半个网眼。逐段搭线，重叠的结不挖孔。"""
    lines = []
    for a, b in zip(rows, rows[1:]):
        wide, narrow = (a, b) if len(a) > len(b) else (b, a)
        assert len(wide) == len(narrow) + 1
        for i, (x, y) in enumerate(narrow):
            for X, Y in wide[i:i + 2]:
                lines.append(beam(x, y, X, Y, width, ink))
            lines.append(dot(x, y, width * .68, width * .61, -12, ink))
    return "".join(lines)


def rice(points, ink=K):
    grain = p("M-48 2Q-52 -26 -7 -25Q42 -27 49 -6Q54 21 6 24Q-42 30 -48 2Z", ink)
    return "".join(put(grain, x, y, scale, angle) for x, y, scale, angle in points)
