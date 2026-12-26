"""零件扩展：03 号文档里新加的触发、条件、动作和开关，挂到原型的登记表上。

heavy/ 一行不改。import 这个文件就生效；要打一场用 run_ext，它认得下面这些写在 placed["ctx"] 里的开关
（改落块的那几个要同时写 ext: 1）：
  shift_out 落完往外挪一段的次数   echo_in 里侧那段多落百分之几   soft_pct 其中百分之几变软
  gas_pct 顺带往对面同段顶百分之几的气   skip_first 头几次响不落、攒着一起落   no_leak 从它身上往外溢不漏
  backflow 溢出的水往里走   fade 每响一次轻百分之几（最低四成）   grow 每响一次重百分之几（封顶两成）
  goo_after / lid_after 响完自己糊住、盖住几拍   lose_own 响一次把己方最重一堆掉百分之几
  rest4 每响三次歇一次   quiet 不引发「谁响」「谁落」   cond_all 接满时额外要满足的条件
"""
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from heavy import actions as A                       # noqa: E402
from heavy import formula as F                       # noqa: E402
from heavy import targets                            # noqa: E402
from heavy.actions import ACTIONS, Ev, amount        # noqa: E402
from heavy.engine import Battle                      # noqa: E402
from heavy.rules import GS, RD, RULES, SF, SQ        # noqa: E402
from heavy.triggers import CONDITIONS, TRIGGERS      # noqa: E402
from heavy.units import Unit                         # noqa: E402

# ---------- 触发 ----------

TRIGGERS.update({
    "in_ring": ("ring", lambda u, e: e.unit is u.nb_in and e.unit is not None),
    "out_ring": ("ring", lambda u, e: e.unit is u.nb_out and e.unit is not None),
    "side_ring": ("ring", lambda u, e: e.unit is not None and (e.unit is u.nb_in or e.unit is u.nb_out)),
    "front_ring": ("ring", lambda u, e: e.unit is u.front and e.unit is not None),
    "dump_own": ("dump", lambda u, e: e.side == u.side),
    "break_me": ("break", lambda u, e: e.side == u.side),
    "break_opp": ("break", lambda u, e: e.side != u.side),
    "lidded": ("lid", lambda u, e: e.unit is u),
    "lidded_side": ("lid", lambda u, e: e.unit is not None and (e.unit is u.nb_in or e.unit is u.nb_out)),
})


# ---------- 条件 ----------

def _shapes_here(b, u):
    return sum(1 for s in (SQ, RD, SF) if any(b.board.w[u.side][seg][s] > 0 for seg in u.segs))


def _seg_diff(b, u):
    return sum(b.board.net(u.side, s) - b.board.net(1 - u.side, s) for s in u.segs)


def _alone_size(b, u):
    return sum(1 for x in b.units[u.side] if x.c.cells == u.c.cells) == 1


def _rack_full(b, u):
    return not any(x.out_empty for x in b.units[u.side])


def _sides(u):
    return [x for x in (u.nb_in, u.nb_out) if x]


CONDITIONS.update({
    "belly_item": lambda b, u, e: u.inner is not None,
    "belly_errand": lambda b, u, e: bool(u.ctx.get("errand")),
    "seg_near": lambda b, u, e: u.segs[0] == 0,
    "seg_mid": lambda b, u, e: 1 in u.segs,
    "sides_diff": lambda b, u, e: len({x.c.cells for x in _sides(u)}) == 2,
    "sides_same": lambda b, u, e: len(_sides(u)) == 2 and len({x.c.cells for x in _sides(u)}) == 1,
    "alone_size": lambda b, u, e: _alone_size(b, u),
    "one_shape": lambda b, u, e: _shapes_here(b, u) == 1,
    "three_shapes": lambda b, u, e: _shapes_here(b, u) == 3,
    "has_dent": lambda b, u, e: u.ctx.get("dents", 0) > 0,
    "counting_me": lambda b, u, e: b.touching == u.side and b.called > 0,
    "counting_opp": lambda b, u, e: b.touching == 1 - u.side and b.called > 0,
    "front_empty": lambda b, u, e: u.front is None,
    "front_stuck": lambda b, u, e: u.front is not None and bool(u.front.goo_until or u.front.lid_until),
    "heavier_here": lambda b, u, e: _seg_diff(b, u) > 0,
    "lighter_here": lambda b, u, e: _seg_diff(b, u) < 0,
    "first_ring": lambda b, u, e: u.rings <= 1,
    "late_ring": lambda b, u, e: u.rings >= 3,
    "rich": lambda b, u, e: u.ctx.get("money", 0) >= 6,
    "rack_full": lambda b, u, e: _rack_full(b, u),
    "few_items": lambda b, u, e: len(b.units[u.side]) <= 5,
    "open_mouth": lambda b, u, e: bool(u.open_until),
})


# ---------- 动作 ----------

_land_segs = A.land_segs


def land_segs(b, u, act):
    """借座：这一下从别人的开口底下落。用一次就没。"""
    seat = u.ctx.pop("seat", None)
    return seat if seat else _land_segs(b, u, act)


A.land_segs = land_segs


def act_unnail(b, u, act, ev, pct):
    spec = act["pile"]
    side = u.side if spec.get("side") == "own" else 1 - u.side
    nailed = b.board.nail[side]
    best = max(((nailed[g][s], g, s) for g in range(3) for s in (SQ, RD, SF)), key=lambda x: (x[0], x[1], -x[2]))
    if best[0] <= 0:
        return b.miss(u, "没钉子")
    n = min(best[0], amount(b, u, act, ev, pct))
    b.board.add_nail(side, best[1], best[2], -n)
    b.note("加", u, f"{side}/{best[1] + 1}", n, how="起钉")


def act_untag(b, u, act, ev, pct):
    hit = False
    for x in targets.items(b, u, act.get("who", "front")):
        gone = x.tags & set(act["tag"])
        if gone:
            x.tags -= gone
            b.note("加", u, x.ref, 0, how="撕签", tag="".join(sorted(gone)))
            hit = True
    if not hit:
        b.miss(u, "没得撕")


def act_unlid(b, u, act, ev, pct):
    done = False
    for x in targets.items(b, u, act.get("who", "sides")):
        if x.lid_until:
            b.unmouth(x, "盖", "揭", u)
            done = True
    if not done and not act.get("quiet"):
        b.miss(u, "没盖着")


def act_level(b, u, act, ev, pct):
    """匀水：两侧邻居拉到一样满。挪动的那部分漏两成。"""
    x, y = u.nb_in, u.nb_out
    if not x or not y or not x.c.cap or not y.c.cap or x.done or y.done:
        return b.miss(u, "没得匀")
    total = x.water + y.water
    want_x = total * x.c.cap // (x.c.cap + y.c.cap)
    hi, lo, move = (x, y, x.water - want_x) if x.water > want_x else (y, x, want_x - x.water)
    if move <= 0:
        return b.miss(u, "没得匀")
    hi.water -= move
    b.note("抽", u, hi.ref, move)
    b.note_water(hi)
    got = move * (100 - b.rules.leak_pct) // 100
    lo.water = min(lo.c.cap, lo.water + got)
    b.note("灌", u, lo.ref, got, come=got)
    b.note_water(lo)
    b.out.append(Ev("wet", lo.side, got, lo, None, -1, u.side))


def act_seat(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "in"))
    if not who:
        return b.miss(u, "扑空")
    for x in who:
        x.ctx["seat"] = u.segs
        b.note("加", u, x.ref, 0, how="借座")


def act_shake(b, u, act, ev, pct):
    """抖肚子：肚里套着的那件现在就做一遍，力道有上限。"""
    did = False
    for x in targets.items(b, u, act.get("who", "self")):
        if x.inner:
            power = min(amount(b, u, act, ev, 100), b.inner_power(x))
            did |= b.do_full_of(x, x.inner, power * pct // 100)
    if not did:
        b.miss(u, "肚里没东西")


def act_hurry(b, u, act, ev, pct):
    """催：让某件现在就响，肚里有几成水出几成力，水清掉。"""
    who = targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "扑空")
    for x in who:
        gap = (x.c.base_ticks * 100 + b.rules.rate_cap - 1) // b.rules.rate_cap
        if not x.c.cap or x.lid_until or x.done or x.water <= 0:
            b.miss(u, "催不动")
            continue
        if b.t - x.last_ring < gap:
            b.miss(u, "太快")
            continue
        power = min(100, 100 * x.water // x.c.cap)
        x.water, x.last_ring = 0, b.t
        x.rings += 1
        b.note_water(x)
        b.do_full_of(x, x.c, power - 1 if power == 100 else power)


def act_pin(b, u, act, ev, pct):
    """按住一段：这一段的块若干拍里谁也搬不走，也不滚；落得进来。"""
    side = u.side if act.get("side", "own") == "own" else 1 - u.side
    for seg in A.SEG_MODE.get(act.get("seg", "here"), u.segs):
        b.pins[side][seg] = max(b.pins[side][seg], b.t + act["ticks"])
        b.note("加", u, f"{side}/{seg + 1}", act["ticks"], how="按住")


def act_fall_as(b, u, act, ev, pct):
    """跟形落：自己这一段最重那堆是什么形状就落什么形状，空着落方。"""
    got = b.board.heaviest(u.side, u.segs, (SQ, RD, SF))
    A.act_fall(b, u, {**act, "shape": got[1] if got else SQ}, ev, pct)


def act_spend(b, u, act, ev, pct):
    """花一块钱落一块。钱真的没了。"""
    have = u.ctx.get("money", 0) - b.spent[u.side]
    if have < act.get("cost", 1):
        return b.miss(u, "没钱了")
    b.spent[u.side] += act.get("cost", 1)
    A.act_fall(b, u, act, ev, pct)


def act_mark(b, u, act, ev, pct):
    """只记一笔，量频率用。"""
    b.marks[act.get("key", "x")] += 1


def act_dump(b, u, act, ev, pct):
    before = u.stash
    A.act_dump(b, u, act, ev, pct)
    if before > 0 and u.stash == 0:
        b.out.append(Ev("dump", u.side, before, u, None, -1, u.side))


ACTIONS.update({
    "unnail": act_unnail, "untag": act_untag, "unlid": act_unlid, "level": act_level, "seat": act_seat,
    "shake": act_shake, "hurry": act_hurry, "pin": act_pin, "fall_as": act_fall_as, "spend": act_spend,
    "boost_pct": A._boost("pct", "百分比"), "mark": act_mark, "dump": act_dump,
})
F.WEIGHT_KEYS.update({"unnail": "unnail", "fall_as": "fall_sq", "spend": "spend"})
F.PRICES["weight"].setdefault("unnail", 40)
F.PRICES["weight"].setdefault("spend", 60)


# ---------- 引擎 ----------

class ExtBattle(Battle):
    def __init__(self, me, foe, line, catalog, rules=RULES, **kw):
        super().__init__(me, foe, line, catalog, rules, **kw)
        self.pins = [[0, 0, 0], [0, 0, 0]]
        self.spent = [0, 0]
        self.marks = Counter()
        self.owed = {}
        planks = [self._plank_unit(s, p) for s, side in enumerate((me, foe)) for p in side.get("planks", ())]
        if planks:
            for f in (0, 1):
                self.order[f] = sorted(self.order[f] + planks,
                                       key=lambda u: (u.cell, "板材" in u.tags, u.side != f))
            self.listen = [self._listeners(f) for f in (0, 1)]

    def _plank_unit(self, side, placed):
        """板材：不占格、不接雨，格号算它那段最里一格，同格排在物品后面（细则 §19）。"""
        comp = self.catalog.get(placed["id"], placed.get("tier", 0))
        unit = Unit(side, comp, {**placed, "cell": placed["seg"] * 3 + 1}, {"money": 0}, self.rules)
        unit.segs = (placed["seg"],)
        unit.tags = set(unit.tags) | {"板材"}
        return unit

    # ----- 响 -----

    def ring(self, u):
        c = u.ctx
        for name in c.get("cond_all", ()):
            if not CONDITIONS[name](self, u, None):
                u.water, u.last_ring = 0, self.t
                self.miss(u, "没成")
                return self.note_water(u)
        if c.get("rest4") and (u.rings + 1) % 4 == 0:
            u.rings += 1
            u.water, u.last_ring = 0, self.t
            self.miss(u, "歇一次")
            return self.note_water(u)
        self._scale(u)
        self._ringing = u
        super().ring(u)
        self._ringing = None
        self._after(u)

    def _scale(self, u):
        c = u.ctx
        if "fade" in c:
            base = c.setdefault("belly0", u.scale_w[0])
            u.scale_w = (base * max(40, 100 - c["fade"] * u.rings) // 100, u.scale_w[1])
        if "grow" in c:
            u.pct = c.get("pct0", 0) + min(c.get("grow_max", 20), c["grow"] * u.rings)

    def _after(self, u):
        c = u.ctx
        if c.get("goo_after"):
            keep, u.tags = u.tags, u.tags - {"盖"}
            self.begin_system()
            self.mouth(u, "糊", c["goo_after"], u)
            u.tags = keep
            self.flush()
        if c.get("lid_after"):
            self.begin_system()
            self.mouth(u, "盖", c["lid_after"], u)
            self.flush()
        if c.get("lose_own"):
            p = targets.pile(self, u, {"side": "own"})
            if p and u.last_fall:
                self.begin_system()
                self.sink(p, max(1, u.last_fall[1] * c["lose_own"] // 100), "敲", u)
                self.flush()

    def do_full_of(self, u, compiled, pct, copied=False):
        if getattr(self, "_ringing", None) is u and compiled is u.c and not u.ctx.get("quiet"):
            self._ringing = None
            self.out.append(Ev("ring", u.side, u.rings, u, None, -1, u.side))
        return super().do_full_of(u, compiled, pct, copied)

    # ----- 落 -----

    def land(self, u, shape, weight, segs):
        c = u.ctx
        if not c.get("ext"):                      # 没带凹痕、托付的，照原版落
            return super().land(u, shape, weight, segs)
        if c.get("skip_first", 0) >= u.rings and u.rings:
            self.owed[u] = self.owed.get(u, 0) + weight
            return self.miss(u, "先欠着")
        weight += self.owed.pop(u, 0)
        soft = weight * c.get("soft_pct", 0) // 100
        super().land(u, shape, weight - soft, segs)
        if soft:
            self.put(u, u.side, segs[0], SF, soft)
        if c.get("echo_in"):
            self.put(u, u.side, max(0, segs[0] - 1), shape, weight * c["echo_in"] // 100)
        if c.get("gas_pct"):
            self.put(u, 1 - u.side, segs[-1], GS, weight * c["gas_pct"] // 100)
        if c.get("shift_out", 0) >= u.rings and segs[-1] < 2:
            n = min(weight - soft, self.board.loose(u.side, segs[-1], shape))
            if n > 0:
                self.move((u.side, segs[-1], shape), (u.side, segs[-1] + 1, shape), n, "推", u)
        if c.get("quiet"):
            self.out = [e for e in self.out if not (e.kind == "fall" and e.unit is u)]

    # ----- 按住 -----

    def pinned(self, side, seg):
        return self.pins[side][seg] >= self.t

    def move(self, src, dst, n, how, u):
        if self.pinned(src[0], src[1]):
            return self.miss(u, "按着") if u else None
        return super().move(src, dst, n, how, u)

    def sink(self, p, n, how, u):
        if self.pinned(p[0], p[1]):
            return self.miss(u, "按着") if u else None
        return super().sink(p, n, how, u)

    def swallow(self, p, n, u):
        if self.pinned(p[0], p[1]):
            return self.miss(u, "按着")
        return super().swallow(p, n, u)

    # ----- 数断 -----

    def step_count(self):
        was, called = self.touching, self.called
        super().step_count()
        if called and was >= 0 and self.touching != was and self.winner is None:
            self.system_chain([Ev("break", was, called)])

    # ----- 水 -----

    def pour(self, u, target, n):
        """和原版一样，多认两个开关：不漏（从它身上往外走的那一步不漏）、倒流（溢出来的往里走）。"""
        side = self.units[target.side]
        if not any(x.ctx.get("no_leak") or x.ctx.get("backflow") for x in side):
            return super().pour(u, target, n)
        keep = 100 - self.rules.leak_pct
        steps = 0 if target is u else (target.cell - u.last_cell if target.cell > u.cell else u.cell - target.last_cell)
        x, w, came, seen, first = target, n, u, set(), True
        while True:
            for _ in range(0 if came.ctx.get("no_leak") and came is not u else steps):
                w = w * keep // 100
            if w <= 0:
                return
            room = 0 if (x.done or not x.c.cap) else x.c.cap - x.water
            take = min(w, room)
            x.water += take
            i = self.log.add(self.t, "灌" if first else "溢", u.ref, self.cause, x.ref, take,
                             self.chain, self.layer, come=w)
            if take:
                self.note_water(x)
            if x is not u:
                self.out.append(Ev("wet", x.side, w, x, None, i, u.side))
            w -= take
            seen.add(x)
            if w <= 0:
                return
            inward = bool(x.ctx.get("backflow"))
            pool = [y for y in side if y not in seen and ((y.cell < x.cell) if inward else (y.cell > x.last_cell))]
            if not pool:
                i = self.log.add(self.t, "白流", x.ref, self.cause, n=w, ch=self.chain, lv=self.layer)
                self.out.append(Ev("waste", x.side, w, x, None, i, u.side))
                return
            nxt = pool[-1] if inward else pool[0]
            self.out.append(Ev("spill", x.side, w, x, None, i, u.side))
            steps = (x.cell - nxt.last_cell) if inward else (nxt.cell - x.last_cell)
            came, first, x = x, False, nxt


def run_ext(me, foe, line, catalog, rules=RULES, **kw):
    return ExtBattle(me, foe, line, catalog, rules, **kw).run()
