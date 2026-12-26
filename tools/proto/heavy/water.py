"""水和口：灌与溢、糊盖敞、记水位（§6.2、§9）。Battle 的另一半。"""
from .actions import Ev
from .log import pile_ref
from .rules import PRICES, SF


class WaterOps:
    def note_water(self, u):
        """水位只在「不按老样子涨」的时候记一笔；since 是这笔水位已经算到第几拍的雨，
        从下一拍起每拍涨 格数 × rate，到肚量为止。"""
        if self.log.on and u.c.cap:
            rate = 0 if u.done else u.rate(self.rules.rate_cap)
            self.log.add(self.t, "水", u.ref, self.cause, n=u.water, ch=self.chain, lv=self.layer,
                         rate=rate, cap=u.c.cap, since=max(self.rained, u.starts))

    def pour(self, u, target, n):
        """灌：水从 u 走到 target，再往外溢（§6.2）。每到下一件漏两成，中间每空一格再漏两成。

        水的性子：经过 no_leak 或 pass_water 的那件，从它接着走的那一步不漏；pass_water、sieve 一滴不装；
        sieve 把流到的全算白流；backflow 装不下的往里走（找里侧最近、这一回还没经过的）。
        """
        keep = 100 - self.rules.leak_pct
        if target is u:
            steps = 0
        elif target.cell > u.cell:
            steps = target.cell - u.last_cell
        else:
            steps = u.cell - target.last_cell
        first, x, w, came, seen = True, target, n, u, []
        side = self.units[target.side]
        while True:
            if came is u or not (came.no_leak or came.pass_water):
                for _ in range(steps):
                    w = w * keep // 100
            if w <= 0:
                return
            room = 0 if (x.done or not x.c.cap or x.sieve or x.pass_water) else x.c.cap - x.water
            take = w if w < room else room
            x.water += take
            i = self.log.add(self.t, "灌" if first else "溢", u.ref, self.cause, x.ref, take,
                             self.chain, self.layer, come=w)
            if take:
                self.note_water(x)
            if x is not u:
                self.out.append(Ev("wet", x.side, w, x, None, i, u.side))
            w -= take
            seen.append(x)
            if w <= 0:
                return
            if x.backflow:
                pool = [y for y in side if y.cell < x.cell and y not in seen]
                nxt = pool[-1] if pool else None
            else:
                nxt = next((y for y in side if y.cell > x.last_cell and y not in seen), None)
            if x.sieve or nxt is None:
                i = self.log.add(self.t, "白流", x.ref, self.cause, n=w, ch=self.chain, lv=self.layer)
                self.out.append(Ev("waste", x.side, w, x, None, i, u.side))
                return
            self.out.append(Ev("spill", x.side, w, x, None, i, u.side))
            steps = (x.cell - nxt.last_cell) if x.backflow else (nxt.cell - x.last_cell)
            first, came, x = False, x, nxt

    def mouth(self, x, kind, ticks, u, keep=False):
        """给口子上状态。同一种只留更长的，不叠时间（§9）。"""
        until = self.t + ticks
        if kind == "糊":
            if "滑" in x.tags or x.lid_until:          # 口沿磨滑了的糊不上
                return self.miss(u, "糊不上")
            if x.goo_until and self.rules.goo_stack:
                stacked = self._goo_stack(x, ticks, u, keep)
                if stacked is not None:
                    return stacked
                until = x.goo_until
            else:
                if until <= x.goo_until:
                    return self.miss(u, "已经糊着")
                x.goo_until = until
                x.goo_w = self._goo_w(ticks, u)
                x.goo_src, x.goo_by = u.ref, u
                x.goo_keeper = u if keep else None      # keep：到点那团落回糊它的那件开口底下
        elif kind == "盖":
            if self.t - x.unlid_at <= self.rules.relid_ticks:     # 揭盖后 20 拍内盖不上
                return self.miss(u, "刚揭开")
            if until <= x.lid_until:
                return self.miss(u, "已经盖着")
            x.lid_until = until
        else:
            if until <= x.open_until:
                return self.miss(u, "已经敞着")
            x.open_until = until
        self.next_due = min(self.next_due, until)
        i = self.note("口", u, x.ref, ticks, how=kind, until=until)
        self.note_water(x)
        if kind == "糊":
            self.out.append(Ev("goo", x.side, ticks, x, None, i, u.side))
        elif kind == "盖":
            self.out.append(Ev("lid", x.side, ticks, x, None, i, u.side))
        return None

    def _goo_w(self, ticks, u):
        return self.rules.goo_w_per_sec * ticks * PRICES["tier"][u.c.tier] // (100 * self.rules.ticks_per_sec)

    def _goo_drop(self, owner, n):
        """一团软块落到 owner 自己的开口底下，记在它名下（挤下来的、溢出来的）。"""
        if n <= 0:
            return
        for seg, part in self.parts(n, owner.segs):
            if part:
                self.board.add(owner.side, seg, SF, part)
                self._log_board("落", owner.ref, pile_ref(owner.side, seg, "软"), part, how="糊掉下来")

    def _goo_stack(self, x, ticks, u, keep):
        """已经糊着又来一下（试验开关 goo_stack）：1 接着加时间到顶；2 旧的挤下来、新的重计；3 加到顶，多的当场落回糊它的那边。
        返回 None 表示照常记一条「口」，否则是 miss 的结果。"""
        mode, cap = self.rules.goo_stack, self.t + self.rules.goo_cap
        if mode == 2:
            self._goo_drop(x.goo_by or u, x.goo_w)
            x.goo_until = self.t + ticks
            x.goo_w = self._goo_w(ticks, u)
        else:
            add = min(ticks, max(0, cap - x.goo_until))
            over = ticks - add
            if add <= 0 and mode == 1:
                return self.miss(u, "糊到顶")
            x.goo_until += add
            x.goo_w += self._goo_w(add, u)
            if mode == 3 and over > 0:
                self._goo_drop(u, self._goo_w(over, u))
            if add <= 0:
                return self.note("口", u, x.ref, 0, how="糊", until=x.goo_until)
        x.goo_src, x.goo_by = u.ref, u
        x.goo_keeper = u if keep else None
        return None

    def unmouth(self, x, kind, how, u=None):
        """状态没了。糊住的那团软块会掉到这件物品自己的板上；被抹掉的不会。"""
        if self.chain == 0:
            self.begin_system()
        i = self.log.add(self.t, "揭", u.ref if u else "板", self.cause, x.ref, 0,
                         self.chain, self.layer, how=how, was=kind)
        if kind == "盖":
            x.lid_until = 0
            x.unlid_at = self.t
            self.out.append(Ev("unlid", x.side, 0, x, None, i))
        elif kind == "敞":
            x.open_until = 0
        else:
            x.goo_until = 0
            n, x.goo_w = x.goo_w, 0
            keeper, x.goo_keeper = x.goo_keeper, None
            if keeper is not None and how == "到点" and n > 0:
                self.note_water(x)
                for seg, part in self.parts(n, keeper.segs):
                    if part:
                        self.board.add(keeper.side, seg, SF, part)
                        self._log_board("落", keeper.ref, pile_ref(keeper.side, seg, "软"), part, how="糊掉下来")
                return
            if how == "到点" and n > 0:
                for seg, part in self.parts(n, x.segs):
                    if part:
                        self.board.add(x.side, seg, SF, part)
                        self._log_board("落", x.goo_src, pile_ref(x.side, seg, "软"), part, how="糊掉下来")
        self.note_water(x)
