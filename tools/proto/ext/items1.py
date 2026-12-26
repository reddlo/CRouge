"""物品一（滚、摞、粘、晃）要的新零件。说明在 data/parts/req-items1.json，编号和那边一一对应。

heavy/ 一行不改，import 这个文件就挂到登记表上；写法照 experiments/ext.py。
全部整数，不碰随机数；新加的状态都放在物品的 ctx 或战斗对象上，日志只用已有的种类。

  per   flips   这一场板子姿态变过几回（变低、变高、放平都算，开场那次不算）
  per   rings   自己这一场响过几次（这一次也算）
  per   tower   己方最重一堆有多重（只看方圆软）
  seg   tower   落在己方最重一堆所在的段（只看方圆软；板上空着就落正下方）
  seg   ends    近段和梢段各一半，单数给近段
  act   roll_out    己方没钉的圆块往外挪一段，合计至多 N，先挪中段再挪近段，梢段的不动
  act   roll_clock  板子的滚动计时：set=0 清零（圆块再等两秒）；set=ripe 到点（下一拍就滚）
  act   stack_on    给目标物品记一笔：它以后落块都落在己方最重一堆那段
  act   mortar      目标物品以后落的块全钉住（同开关 nailed）
  act   goo  who=actor  糊住「动了我的块」的那件（hit_own 引出来的）
  act   goo  keep=1     这团糊到点掉下来，落在糊它的那件自己的开口底下
  if    front_stuck 正对面那件被糊着或盖着
  if    tall        己方最重一堆至少有当天离水值的一半
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from heavy import actions as A                       # noqa: E402
from heavy import targets                            # noqa: E402
from heavy.actions import ACTIONS, amount            # noqa: E402
from heavy.engine import Battle                      # noqa: E402
from heavy.log import pile_ref                       # noqa: E402
from heavy.rules import RD, SF                       # noqa: E402
from heavy.triggers import CONDITIONS                # noqa: E402

SOLID = targets.SOLID


# ---------- 落在哪 ----------

def _tower(b, u):
    got = b.board.heaviest(u.side, (0, 1, 2), SOLID)
    return (got[0],) if got else None


_land_segs = A.land_segs


def land_segs(b, u, act):
    seg = act.get("seg")
    if seg == "ends":
        return (0, 2)
    if seg == "tower" or (u.ctx.get("tower") and seg in (None, "here")):
        return _tower(b, u) or u.segs
    return _land_segs(b, u, act)


A.land_segs = land_segs

# ---------- 按什么算 ----------

_per_value = A.per_value


def per_value(b, u, act, ev):
    name = act["per"]
    if name == "flips":
        value = getattr(b, "flips", 0)
    elif name == "rings":
        value = u.rings
    elif name == "tower":
        got = b.board.heaviest(u.side, (0, 1, 2), SOLID)
        value = b.board.w[u.side][got[0]][got[1]] if got else 0
    else:
        return _per_value(b, u, act, ev)
    top = act.get("per_max")
    return min(value, top) if top is not None else value


A.per_value = per_value

_system_chain = Battle.system_chain


def system_chain(self, events):
    if any(e.kind == "tilt" for e in events) and self.t > 0:
        self.flips = getattr(self, "flips", 0) + 1
    return _system_chain(self, events)


Battle.system_chain = system_chain


# ---------- 条件 ----------

def _tall(b, u):
    got = b.board.heaviest(u.side, (0, 1, 2), SOLID)
    return bool(got) and b.board.w[u.side][got[0]][got[1]] * 2 >= b.line


CONDITIONS.update({
    "front_stuck": lambda b, u, e: u.front is not None and bool(u.front.goo_until or u.front.lid_until),
    "tall": lambda b, u, e: _tall(b, u),
})


# ---------- 动作 ----------

def act_roll_out(b, u, act, ev, pct):
    """己方的往外挪（梢段的不动）；side=opp 时对面的往里挪（近段的不动，不过垫子）。合计至多 N。"""
    left = amount(b, u, act, ev, pct)
    side = 1 - u.side if act.get("side") == "opp" else u.side
    steps = ((1, 0), (2, 1)) if side != u.side else ((1, 2), (0, 1))
    moved = False
    for seg, to in steps:
        n = min(left, b.board.loose(side, seg, RD))
        if n > 0:
            b.move((side, seg, RD), (side, to, RD), n, "推", u)
            left -= n
            moved = True
    if not moved:
        b.miss(u, "没球")


def act_roll_clock(b, u, act, ev, pct):
    if not b.posture:
        return b.miss(u, "板平着")
    ripe = act.get("set") == "ripe"
    b.tilt_run = b.rules.roll_ticks if ripe else 0
    b.note("加", u, "板", b.tilt_run, how="滚的计时")
    return None


def act_stack_on(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "sides"))
    if not who:
        return b.miss(u, "扑空")
    for x in who:
        x.ctx["tower"] = True
        b.note("加", u, x.ref, 0, how="往高处摞")
    return None


def act_mortar(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "扑空")
    for x in who:
        x.nailed = True
        b.note("加", u, x.ref, 0, how="抹灰")
    return None


_goo = ACTIONS["goo"]


def act_goo(b, u, act, ev, pct):
    """糊：多认 who=actor 和 keep 两个写法，其余照原样。"""
    if act.get("who") == "actor":
        x = ev.unit if ev is not None else None
        if x is None or x.side == u.side:
            return b.miss(u, "扑空")
        who = [x]
    else:
        who = None
    if who is None and not act.get("keep"):
        return _goo(b, u, act, ev, pct)
    who = who if who is not None else targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "扑空")
    n = amount(b, u, act, ev, pct)
    for x in who:
        before = x.goo_until
        b.mouth(x, "糊", n, u)
        if act.get("keep") and x.goo_until != before:
            x.ctx["goo_keeper"] = u
        elif x.goo_until != before:
            x.ctx.pop("goo_keeper", None)
    return None


ACTIONS.update({
    "roll_out": act_roll_out, "roll_clock": act_roll_clock, "stack_on": act_stack_on,
    "mortar": act_mortar, "goo": act_goo,
})

_unmouth = Battle.unmouth


def unmouth(self, x, kind, how, u=None):
    """被 keep 的糊到点：那团软块落到糊它的那件自己的开口底下，记在它名下。"""
    keeper = x.ctx.pop("goo_keeper", None) if kind == "糊" else None
    if keeper is None or how != "到点" or x.goo_w <= 0:
        return _unmouth(self, x, kind, how, u)
    n, x.goo_w = x.goo_w, 0
    _unmouth(self, x, kind, how, u)
    for seg, part in self.parts(n, keeper.segs):
        if part:
            self.board.add(keeper.side, seg, SF, part)
            self._log_board("落", keeper.ref, pile_ref(keeper.side, seg, "软"), part, how="糊掉下来")
    return None


Battle.unmouth = unmouth
