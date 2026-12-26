"""物品二（溢、憋、顶、捞）要的新零件，挂到原型的登记表上。说明见 data/parts/req-items2.json。

heavy/ 一行不改：heavy 一加载就自动读这个文件（heavy/ext.py），零件就挂上了；别的地方不要再 import 它，
否则会挂两遍。直接跑它 = 带上这些零件跑一遍原型自测（和 run.py 一样）：
    py -3 -X utf8 tools/proto/ext/items2.py

零件一览（编号 → 干什么）：
  动作 fish        捞：从水里捞回这一场掉下去的块，至多 N，落在开口
  动作 trait       性子：开场给自己（或己方）定一条规矩，k 是下面六种之一
         no_leak   水从它身上往外走，这一步不漏
         backflow  溢到它这儿装不下的水，改往里走
         sieve     流到它这儿的水一滴不留，全算白流
         gas_keep  己方顶到对面板底的气不漏
         lid_rain  己方被盖住的物品照样接雨，只是不响，揭开再响
         fish_any  己方的「捞」也捞对面掉下去的
  动作 gas_drift   吹：对面板底的气各往外挪一段，至多 N
  动作 hurry       催：让某件现在就响，肚里有几成水出几成力
  动作 deepen      两边的斗都要多舀 N 格才满
  动作 prop        对面要多压出离水线的 N% 才沾得上水
  动作 seat        借座：某件下一块从自己的开口底下落
  动作 pin         按住一段：若干拍里这段的块推不走、敲不掉、滚不动
  动作 fall_as     跟形落：自己这段最重那堆什么形状就落什么，空着落方
  动作 weaken      提一下：某件这一场落的块轻 N%（至多轻一半）
  触发 dump_own    己方有物品把肚里攒的倒了出来（带着落在哪一堆）
  条件 front_light 正对面那件肚里的水不到一半
  条件 counting_me 垫子正在数我
  条件 counting_opp 垫子正在数对面
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

if __name__ == "__main__":            # 直接跑：heavy 加载时会自己把这个文件挂上，这里只跑自测
    from heavy.selftest import main
    raise SystemExit(main())

from heavy import actions as A                      # noqa: E402
from heavy import engine as E                        # noqa: E402
from heavy import formula as F                       # noqa: E402
from heavy import units as U                         # noqa: E402
from heavy.actions import ACTIONS, Ev, amount        # noqa: E402
from heavy.log import pile_ref                       # noqa: E402
from heavy.rules import GS, RD, SF, SQ               # noqa: E402
from heavy.triggers import CONDITIONS, TRIGGERS      # noqa: E402

SIDE_TRAITS = {"gas_keep", "lid_rain", "fish_any"}
ITEM_TRAITS = {"no_leak", "backflow", "sieve"}
Battle = E.Battle


# ---------- 战斗多记几样东西 ----------

_init = Battle.__init__


def _battle_init(self, *args, **kw):
    self.drowned = [0, 0]                 # 这一场每边掉进水里的总分量，捞就从这里扣
    self.flags = [set(), set()]           # 每边定下的性子
    self.lift = [0, 0]                    # 这一边要沾水，得多压出离水线的百分之几
    self.pins = [[0, 0, 0], [0, 0, 0]]
    _init(self, *args, **kw)


Battle.__init__ = _battle_init


# ---------- 掉水记账，按住 ----------

_sink, _move, _swallow = Battle.sink, Battle.move, Battle.swallow


def _pinned(b, side, seg):
    return b.pins[side][seg] >= b.t


def _sink_tracked(self, p, n, how, u):
    if _pinned(self, p[0], p[1]):
        return self.miss(u, "按着") if u else None
    before = self.board.w[p[0]][p[1]][p[2]]
    _sink(self, p, n, how, u)
    self.drowned[p[0]] += before - self.board.w[p[0]][p[1]][p[2]]
    return None


def _move_pinned(self, src, dst, n, how, u):
    if _pinned(self, src[0], src[1]):
        return self.miss(u, "按着") if u else None
    return _move(self, src, dst, n, how, u)


def _swallow_pinned(self, p, n, u):
    if _pinned(self, p[0], p[1]):
        return self.miss(u, "按着")
    return _swallow(self, p, n, u)


Battle.sink, Battle.move, Battle.swallow = _sink_tracked, _move_pinned, _swallow_pinned


# ---------- 水：不漏、倒流、筛子 ----------

_pour = Battle.pour


def _pour_traits(self, u, target, n):
    side = self.units[target.side]
    if not any(x.ctx.get("_tr") for x in side):
        return _pour(self, u, target, n)
    keep = 100 - self.rules.leak_pct
    steps = 0 if target is u else (target.cell - u.last_cell if target.cell > u.cell else u.cell - target.last_cell)
    x, w, came, seen, first = target, n, u, set(), True
    while True:
        free = came is not u and "no_leak" in came.ctx.get("_tr", ())
        for _ in range(0 if free else steps):
            w = w * keep // 100
        if w <= 0:
            return
        traits = x.ctx.get("_tr", ())
        room = 0 if (x.done or not x.c.cap or "sieve" in traits) else x.c.cap - x.water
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
        inward = "backflow" in traits
        pool = [y for y in side if y not in seen and ((y.cell < x.cell) if inward else (y.cell > x.last_cell))]
        if "sieve" in traits or not pool:
            i = self.log.add(self.t, "白流", x.ref, self.cause, n=w, ch=self.chain, lv=self.layer)
            self.out.append(Ev("waste", x.side, w, x, None, i, u.side))
            return
        nxt = pool[-1] if inward else pool[0]
        self.out.append(Ev("spill", x.side, w, x, None, i, u.side))
        steps = (x.cell - nxt.last_cell) if inward else (nxt.cell - x.last_cell)
        came, first, x = x, False, nxt


Battle.pour = _pour_traits


# ---------- 气：不漏 ----------

def _gas_leak(self):
    w = self.board.w
    for side in (self.first, 1 - self.first):
        if "gas_keep" in self.flags[1 - side]:          # 对面定了「不漏」，这一边板底的气就不漏
            continue
        for seg in range(3):
            have = w[side][seg][GS]
            if have:
                n = max(1, have * self.rules.gas_leak_pct // 100)
                self.board.remove(side, seg, GS, n)
                self._log_board("减", "板", pile_ref(side, seg, "气"), n, how="漏")
    if self.t % 20 == 0 and "tick2" in self.listen[0]:
        self.system_chain([Ev("tick2", -1)])


Battle.step_gas_leak = _gas_leak


# ---------- 盖着照接雨 ----------

_rate = U.Unit.rate


def _rate_lid(self, cap):
    if self.lid_until and self.ctx.get("_lid_rain"):
        r = 100 + self.speed
        if self.open_until:
            r *= 2
        if self.goo_until:
            r //= 2
        return r if r < cap else cap
    return _rate(self, cap)


U.Unit.rate = _rate_lid


# ---------- 沾水的门槛按边算 ----------

def _count(self):
    diff = self.board.diff()
    if E.LEAD_FROM <= self.t <= E.LEAD_TO:
        self.lead += diff
    lines = [self.water_line * (100 + self.lift[s]) // 100 for s in (0, 1)]
    if self.nails:
        side = -1
    elif diff >= lines[0]:
        side = 0
    elif -diff >= lines[1]:
        side = 1
    else:
        side = -1
    if side != self.touching:
        if self.touching >= 0:
            self.log.add(self.t, "离", "板", o=str(self.touching), n=self.called, diff=diff)
            if self.called:
                self.breaks.append(self.called)
        if side >= 0:
            self.log.add(self.t, "沾", "板", o=str(side), diff=diff, line=lines[side])
        self.touching, self.streak, self.called = side, 0, 0
    if side < 0 or self.t <= self.rules.count_from:
        return
    self.streak += 1
    if self.streak // self.call_ticks > self.called:
        self.called += 1
        self.calls_log.append((self.t, side, self.called))
        i = self.log.add(self.t, "声", "垫子", o=str(side), n=self.called)
        if self.called >= self.need[side]:
            self.finish(side, "数满")
            return
        self.system_chain([Ev("call", side, self.called, id=i)])


Battle.step_count = _count


# ---------- 借座 ----------

_land_segs = A.land_segs


def _land_segs_seat(b, u, act):
    seat = u.ctx.pop("_seat", None)
    return seat if seat else _land_segs(b, u, act)


A.land_segs = _land_segs_seat


# ---------- 动作 ----------

def act_fish(b, u, act, ev, pct):
    want = amount(b, u, act, ev, pct)
    own = min(want, b.drowned[u.side])
    b.drowned[u.side] -= own
    other = 0
    if "fish_any" in b.flags[u.side] and own < want:
        other = min(want - own, b.drowned[1 - u.side])
        b.drowned[1 - u.side] -= other
    if own + other <= 0:
        return b.miss(u, "水里没有")
    b.note("加", u, u.ref, own + other, how="捞")
    return b.land(u, act.get("shape", SQ), own + other, A.land_segs(b, u, act))


def act_trait(b, u, act, ev, pct):
    k = act["k"]
    if k in SIDE_TRAITS:
        b.flags[u.side].add(k)
        if k == "lid_rain":
            for x in b.units[u.side]:
                x.ctx["_lid_rain"] = 1
    else:
        u.ctx["_tr"] = tuple(sorted(set(u.ctx.get("_tr", ())) | {k}))
    b.note("加", u, u.ref, 0, how="性子", tag=k)


def act_gas_drift(b, u, act, ev, pct):
    side = 1 - u.side if act.get("side", "opp") == "opp" else u.side
    left, moved = amount(b, u, act, ev, pct), False
    for seg in (1, 0):
        n = min(left, b.board.w[side][seg][GS])
        if n > 0:
            b.move((side, seg, GS), (side, seg + 1, GS), n, "吹", u)
            left -= n
            moved = True
    if not moved:
        b.miss(u, "没气")


def act_hurry(b, u, act, ev, pct):
    who = A.targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "扑空")
    for x in who:
        gap = (x.c.base_ticks * 100 + b.rules.rate_cap - 1) // b.rules.rate_cap
        if not x.c.cap or x.lid_until or x.done or x.water <= 0 or x.c.mode != "ring":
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
    return None


def act_deepen(b, u, act, ev, pct):
    for side in ((1 - u.side,) if act.get("side") == "opp" else (0, 1)):
        b.need[side] += act["n"]
    b.note("加", u, "垫子", act["n"], how="加深")


def act_prop(b, u, act, ev, pct):
    b.lift[1 - u.side] = max(b.lift[1 - u.side], act["n"])
    b.note("加", u, "垫子", act["n"], how="撑着")


def act_seat(b, u, act, ev, pct):
    who = A.targets.items(b, u, act.get("who", "in"))
    if not who:
        return b.miss(u, "扑空")
    for x in who:
        x.ctx["_seat"] = u.segs
        b.note("加", u, x.ref, 0, how="借座")
    return None


def act_pin(b, u, act, ev, pct):
    side = u.side if act.get("side", "own") == "own" else 1 - u.side
    for seg in A.SEG_MODE.get(act.get("seg", "here"), u.segs):
        b.pins[side][seg] = max(b.pins[side][seg], b.t + act["ticks"])
        b.note("加", u, f"{side}/{seg + 1}", act["ticks"], how="按住")


def act_fall_as(b, u, act, ev, pct):
    got = b.board.heaviest(u.side, u.segs, (SQ, RD, SF))
    A.act_fall(b, u, {**act, "shape": got[1] if got else SQ}, ev, pct)


def act_weaken(b, u, act, ev, pct):
    who = A.targets.items(b, u, act.get("who", "front"))
    if not who:
        return b.miss(u, "对面空着")
    for x in who:
        n = min(act["n"], 50 + x.pct)
        if n <= 0:
            b.miss(u, "轻到头了")
            continue
        x.pct -= n
        b.note("加", u, x.ref, -n, how="百分比")
    return None


_dump = A.act_dump


def act_dump(b, u, act, ev, pct):
    """和原版一样倒，倒成了就发一件「己方倒了」，带着落在哪一堆。"""
    who = A.targets.items(b, u, act.get("who", "self"))
    before = {id(x): x.stash for x in who}
    _dump(b, u, act, ev, pct)
    shape = act.get("shape", SQ)
    for x in who:
        if before[id(x)] > 0 and x.stash == 0:
            seg = A.land_segs(b, x, {k: v for k, v in act.items() if k != "slip"})[0]
            b.out.append(Ev("dump", x.side, before[id(x)], x, (x.side, seg, shape), -1, u.side))


ACTIONS.update({
    "fish": act_fish, "trait": act_trait, "gas_drift": act_gas_drift, "hurry": act_hurry,
    "deepen": act_deepen, "prop": act_prop, "seat": act_seat, "pin": act_pin,
    "fall_as": act_fall_as, "weaken": act_weaken, "dump": act_dump,
})
F.WEIGHT_KEYS.update({"fish": "fish", "gas_drift": "drift", "fall_as": "fall_sq"})
F.PRICES["weight"].setdefault("fish", 90)
F.PRICES["weight"].setdefault("drift", 35)

TRIGGERS.update({
    "dump_own": ("dump", lambda u, e: e.side == u.side),
})

CONDITIONS.update({
    "front_light": lambda b, u, e: u.front is not None and u.front.c.cap > 0 and u.front.water * 2 < u.front.c.cap,
    "counting_me": lambda b, u, e: b.touching == u.side and b.called > 0,
    "counting_opp": lambda b, u, e: b.touching == 1 - u.side and b.called > 0,
})
