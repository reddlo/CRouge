"""板子：两边各三段，每段四种形状各一堆，所以每边天然最多十二堆（§5、§7）。

w[边][段][形状] 是分量；nail[边][段][形状] 是这堆里钉住的分量，永远不超过 w。
气记在「它顶着的那一段」名下，不管是谁放的。
"""
from .rules import RD, SF


class Board:
    __slots__ = ("arms", "w", "nail", "plus", "minus", "_cache", "prot", "prot_side")

    def __init__(self, arms):
        self.arms = arms                                   # arms[边][段]
        self.w = [[[0] * 4 for _ in range(3)] for _ in range(2)]
        self.nail = [[[0] * 4 for _ in range(3)] for _ in range(2)]
        # 临时的臂：[至多算多少分量, 到第几拍为止]
        self.plus = [[[0, 0] for _ in range(3)] for _ in range(2)]
        self.minus = [[[0, 0] for _ in range(3)] for _ in range(2)]
        self._cache = None                                 # 压力算过一次就记着，板子一动就作废
        self.prot = None                                   # 对面动手时：这一边护着的分量（当钉住的看）
        self.prot_side = -1

    def net(self, side, seg):
        """一段的净分量：方圆软之和减去板底的气，不低于零。"""
        a, b, c, gas = self.w[side][seg]
        left = a + b + c - gas
        return left if left > 0 else 0

    def pressures(self):
        """(我的压力, 对面的压力)。"""
        if self._cache is None:
            self._cache = (self._pressure(0), self._pressure(1))
        return self._cache

    def diff(self):
        me, foe = self._cache or self.pressures()
        return me - foe

    def _pressure(self, side):
        total = 0
        for seg in range(3):
            net = self.net(side, seg)
            if not net:
                continue
            total += net * self.arms[side][seg]
            up, down = self.plus[side][seg][0], self.minus[side][seg][0]
            if up:
                total += net if net < up else up
            if down:
                total -= net if net < down else down
        return total

    def loose(self, side, seg, shape):
        """没钉住的分量：推、换形、并、裂、对换、吞都只动得了这一部分。"""
        n = self.w[side][seg][shape] - self.nail[side][seg][shape]
        if side == self.prot_side:
            n -= self.prot[seg][shape]
        return n if n > 0 else 0

    def can_roll(self, side, seg):
        """这一段的圆块有多少滚得动：扣掉钉住的，再扣掉同段软块粘住的等量（§8）。"""
        round_w = self.w[side][seg][RD]
        held = self.nail[side][seg][RD] + self.w[side][seg][SF]
        return round_w - held if round_w > held else 0

    # ---------- 改板子只走下面几个口子 ----------

    def add(self, side, seg, shape, n):
        self.w[side][seg][shape] += n
        self._cache = None

    def take_loose(self, side, seg, shape, n):
        """拿走没钉住的 n。调用的人保证不超过 loose。"""
        self.w[side][seg][shape] -= n
        self._cache = None

    def add_nail(self, side, seg, shape, n):
        self.nail[side][seg][shape] += n

    def set_lever(self, up, side, seg, n, until):
        (self.plus if up else self.minus)[side][seg] = [n, until]
        self._cache = None

    def remove(self, side, seg, shape, n):
        """拿走 n，先拿没钉的，剩下不够才动钉住的。返回真正拿走的量。"""
        have = self.w[side][seg][shape]
        got = n if n < have else have
        left = have - got
        self.w[side][seg][shape] = left
        if self.nail[side][seg][shape] > left:
            self.nail[side][seg][shape] = left
        self._cache = None
        return got

    def heaviest(self, side, segs, shapes, light=False, loose=False):
        """在给定的段和形状里挑一堆。平手取靠外的段，再按方圆软气的顺序。返回 (段, 形状) 或 None。"""
        best, best_w = None, 0
        for seg in sorted(segs, reverse=True):
            row = self.w[side][seg]
            for shape in shapes:
                have = self.loose(side, seg, shape) if loose else row[shape]
                if have <= 0:
                    continue
                if best is None or (have < best_w if light else have > best_w):
                    best, best_w = (seg, shape), have
        return best
