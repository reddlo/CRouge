"""板上的事：落、挪、掉水、换形、钉、戳气、滚、临时的臂（§5、§7、§8、§10、§12.2）。

Battle 的一半。每改一次板子就记一条带压力差的事件，再把「发生了什么」放进 self.out 等人响应。
"""
from .actions import Ev
from .log import pile_ref
from .rules import GS, RD, SF, SHAPE_NAMES


class PlankOps:
    def _log_board(self, k, s, o, n, **x):
        if not self.log.on:
            return -1
        return self.log.add(self.t, k, s, self.cause, o, n, self.chain, self.layer,
                            self.board.diff(), **x)

    @staticmethod
    def parts(n, segs):
        """分到几段：平分，除不尽的余数给最里那一段（§3）。"""
        k = len(segs)
        if k == 1:
            return ((segs[0], n),)
        each = n // k
        return tuple((seg, n - each * (k - 1) if i == 0 else each) for i, seg in enumerate(segs))

    def land(self, u, shape, weight, segs):
        """落块（§5）。先戳气，再加分量。整下只算一次「落块」。"""
        if weight <= 0:
            return self.miss(u, "落了个空")
        halves = ((weight + 1) // 2, weight // 2) if u.split else (weight,)
        first_id = -1
        for half in halves:
            for seg, part in self.parts(half, segs):
                if part <= 0:
                    continue
                if "尖" in u.tags:
                    self.prick(u.side, seg, part, u)
                i = self.put(u, u.side, seg, shape, part)
                first_id = i if first_id < 0 else first_id
        self.out.append(Ev("fall", u.side, weight, u, (u.side, segs[0], shape), first_id, u.side))
        return None

    def put(self, u, side, seg, shape, n):
        """往一堆上加一层。"""
        if n <= 0:
            return -1
        self.board.add(side, seg, shape, n)
        nailed = u is not None and u.nailed and shape != GS
        if nailed:
            self.board.add_nail(side, seg, shape, n)
        extra = {"nail": n} if nailed else {}
        return self._log_board("落", u.ref, pile_ref(side, seg, SHAPE_NAMES[shape]), n, **extra)

    def pinned(self, side, seg, u):
        """那一段被按住了：推、裂、归堆、对换、换形、吞、敲、滚都动不了。"""
        if self.pins[side][seg] >= self.t:
            if u is not None:
                self.miss(u, "按着")
            return True
        return False

    def move(self, src, dst, n, how, u):
        """把 n 从一堆挪到另一堆，过垫子也走这里。钉住的不会被叫来挪。"""
        if self.pinned(src[0], src[1], u):
            return
        side, seg, shape = src
        self.board.take_loose(side, seg, shape, n)
        self.board.add(*dst, n)
        i = self._log_board("移", u.ref if u else "板", pile_ref(side, seg, SHAPE_NAMES[shape]), n,
                            to=pile_ref(dst[0], dst[1], SHAPE_NAMES[dst[2]]), how=how)
        if how == "滚" and dst[0] == side:
            self.out.append(Ev("roll", side, n, None, dst, i))
        if dst[0] != side:
            self.out.append(Ev("cross", dst[0], n, u, dst, i, u.side if u else -1))
        if u and u.side != side:
            self.out.append(Ev("hit", side, n, u, src, i, u.side))

    def sink(self, p, n, how, u):
        """掉进水里：滚出头、推出头、敲下来，都算（§8）。"""
        side, seg, shape = p
        if self.pinned(side, seg, u):
            return
        got = self.board.remove(side, seg, shape, n)
        if got <= 0:
            return
        self.drowned[side] += got
        i = self._log_board("减", u.ref if u else "板", pile_ref(side, seg, SHAPE_NAMES[shape]), got, how=how)
        self.out.append(Ev("sink", side, got, u, p, i, u.side if u else -1))
        if u and u.side != side:
            self.out.append(Ev("hit", side, got, u, p, i, u.side))

    def swallow(self, p, n, u):
        side, seg, shape = p
        if self.pinned(side, seg, u):
            return
        self.board.take_loose(side, seg, shape, n)
        u.stash += n
        i = self._log_board("减", u.ref, pile_ref(side, seg, SHAPE_NAMES[shape]), n, how="吞")
        self.note("吞", u, u.ref, n, total=u.stash)
        if side != u.side:
            self.out.append(Ev("hit", side, n, u, p, i, u.side))
        self.stashed(u, n, u)

    def stashed(self, x, n, actor):
        """肚里的数变多了（攒、吞、被递进来、放债），两侧邻居可能要应。"""
        if n > 0:
            self.out.append(Ev("stash", x.side, n, x, None, -1, actor.side))

    def turn(self, p, to, n, u):
        side, seg, shape = p
        if self.pinned(side, seg, u):
            return
        self.board.take_loose(side, seg, shape, n)
        self.board.add(side, seg, to, n)
        i = self._log_board("变", u.ref, pile_ref(side, seg, SHAPE_NAMES[shape]), n, to=SHAPE_NAMES[to])
        self.out.append(Ev("turn", side, n, u, (side, seg, to), i, u.side))
        if side != u.side:
            self.out.append(Ev("hit", side, n, u, p, i, u.side))

    def nail(self, p, n, u):
        side, seg, shape = p
        self.board.add_nail(side, seg, shape, n)
        self._log_board("钉", u.ref, pile_ref(side, seg, SHAPE_NAMES[shape]), n)

    def prick(self, side, seg, n, u):
        got = self.board.remove(side, seg, GS, n)
        if got:
            i = self._log_board("减", u.ref, pile_ref(side, seg, "气"), got, how="戳")
            self.out.append(Ev("pop", side, got, u, (side, seg, GS), i, u.side))
        return got

    def roll(self, sides, u):
        """圆块往低处滚一段（§8）。先算好每堆滚多少，再从最低处开始挪，免得同一块滚两回。"""
        low = 0 if self.posture > 0 else 1
        board = self.board
        path = [(low, 2), (low, 1), (low, 0), (1 - low, 0), (1 - low, 1), (1 - low, 2)]
        plan = []
        for side, seg in path:
            if side not in sides:
                continue
            total = board.w[side][seg][RD]
            if not total:
                continue
            guard = next((x for x in self.guards[side] if "沿" in x.tags and seg in x.segs), None)
            if guard:
                i = self._log_board("挡", guard.ref, pile_ref(side, seg, "圆"), total)
                self.out.append(Ev("block", side, total, guard, (side, seg, RD), i, side))
                continue
            n = board.can_roll(side, seg)
            if n < total and self.log.on and board.w[side][seg][SF]:
                self._log_board("粘", "板", pile_ref(side, seg, "圆"), total - n)
            if n:
                plan.append((side, seg, n))
        for side, seg, n in plan:
            src = (side, seg, RD)
            if side == low:
                if seg == 2:
                    self.sink(src, n, "滚", u)
                else:
                    self.move(src, (side, seg + 1, RD), n, "滚", u)
            elif seg == 0:
                self.move(src, (low, 0, RD), n, "滚", u)
            else:
                self.move(src, (side, seg - 1, RD), n, "滚", u)

    def lever(self, side, seg, n, ticks, up, u):
        old_n, old_until = (self.board.plus if up else self.board.minus)[side][seg]
        top, until = max(old_n, n), max(old_until, self.t + ticks)
        self.board.set_lever(up, side, seg, top, until)
        self.next_due = min(self.next_due, until)
        self._log_board("臂", u.ref, f"{side}/{seg + 1}", top, up=int(up), until=until)
