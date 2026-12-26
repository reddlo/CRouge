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
            return self.miss(u, "放的重量是零")
        inner = weight * u.leak_in // 100      # 带小：其中几成挪到往里一段
        rest = weight - inner
        out_half = rest // 2 if u.split_out else 0     # 分两半，一半往外一段
        rest -= out_half
        halves = ((rest + 1) // 2, rest // 2) if u.split else (rest,)
        pieces = [pair for half in halves for pair in self.parts(half, segs)]
        if inner:
            pieces.append((max(0, segs[0] - 1), inner))
        if out_half:
            pieces.append((max(segs) + 1, out_half))
        first_id, landed = -1, []
        for seg, part in pieces:
            if part <= 0:
                continue
            if seg > 2:                        # 梢段再往外：落下去就掉进水里
                self.put(u, u.side, 2, shape, part)
                self.sink((u.side, 2, shape), part, "掉", u)
                continue
            if "尖" in u.tags:
                self.prick(u.side, seg, part, u)
            i = self.put(u, u.side, seg, shape, part)
            first_id = i if first_id < 0 else first_id
            if seg not in landed:
                landed.append(seg)
        self.out.append(Ev("fall", u.side, weight, u, (u.side, segs[0], shape), first_id, u.side, tuple(landed)))
        for y in self.units[u.side]:           # 赊到外侧邻居落块的，同一步里一起落下
            if y.owe_out and y.owed > 0 and (y.nb_out is u or u in y.nb_out_x):
                n, y.owed = y.owed * (100 + y.owe_bonus) // 100, 0
                self.land(y, y.owe_shape, n, y.segs)
        return None

    def put(self, u, side, seg, shape, n):
        """往一堆上加一层。"""
        if n <= 0:
            return -1
        self.board.add(side, seg, shape, n)
        if u is not None and u.guard and shape != GS:      # 护着：这么多拍内对面碰不到
            self.shields.append((side, seg, shape, n, self.t + u.guard))
        nailed = u is not None and u.nailed and shape != GS
        if nailed:
            self.board.add_nail(side, seg, shape, n)
        extra = {"nail": n} if nailed else {}
        return self._log_board("落", u.ref, pile_ref(side, seg, SHAPE_NAMES[shape]), n, **extra)

    def pinned(self, side, seg, u):
        """那一段被按住了：推、裂、归堆、对换、换形、吞、敲、滚都动不了。"""
        if self.pins[side][seg] >= self.t:
            if u is not None:
                self.miss(u, "被按住，动不了")
            return True
        return False

    def seat_guard(self, src, dst, u):
        """占座：对面送过来的块（对面动手，或滚过垫子）进不了带 guard_seg 的那件的开口那段。"""
        if not (u is None and src[0] != dst[0]) and not (u is not None and u.side != dst[0]):
            return None
        return next((x for x in self.units[dst[0]] if x.guard_seg and dst[1] in x.segs), None)

    def move(self, src, dst, n, how, u):
        """把 n 从一堆挪到另一堆，过垫子也走这里。钉住的不会被叫来挪。"""
        if self.pinned(src[0], src[1], u):
            return
        keeper = self.seat_guard(src, dst, u)
        if keeper is not None:
            if u is not None:
                self.miss(u, "那一段被占着")
            else:
                i = self._log_board("挡", keeper.ref, pile_ref(*src[:2], SHAPE_NAMES[src[2]]), n)
                self.out.append(Ev("block", dst[0], n, keeper, src, i, dst[0]))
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
        if u is not None and u.side != side and self.board.prot_side == side:
            n = min(n, self.board.w[side][seg][shape] - self.board.prot[seg][shape])   # 护着的敲不掉
            if n <= 0:
                return self.miss(u, "被护着，削不动")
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
