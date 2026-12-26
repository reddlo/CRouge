"""物品三（套、捎、攒）试做的新零件，说明在 data/parts/req-items3.json。

heavy 一加载就读这个文件（见 heavy/ext.py）。新名字全走模块里的 ACTIONS、TRIGGERS、CONDITIONS 等字典，
不和现有的重名。另有五处得在引擎里补一点，这里先用「只加不改」的包装顶着（原有物品的日志一字不变，
新加的事件种类只有物品三的物品在听）：

  1 Battle.ring          响的时候放出 Ev ring（给 in_ring）
  2 ACTIONS["dump"]      倒完放出 Ev dump（给 dump_own）
  3 Battle.step_count    数断了放出 Ev break（给 break_me、break_opp）
  4 actions.land_segs    借座：下一块从别人的开口落（给 seat）
  5 actions.per_value    多认两个数：gaps、inners

自测（入库检查 + 400 场随机对局重放，带上新零件）：py -3 -X utf8 tools/proto/ext/items3.py
"""
import sys
from pathlib import Path

if __name__ == "__main__":                       # 直接跑就是自测；零件由 heavy 自己加载
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from heavy import actions as A                   # noqa: E402
from heavy import targets                        # noqa: E402
from heavy.actions import Ev, amount             # noqa: E402
from heavy.engine import Battle                  # noqa: E402
from heavy.rules import GS, SQ                   # noqa: E402

# ---------- 触发、条件 ----------

TRIGGERS = {
    "in_ring": ("ring", lambda u, e: e.unit is u.nb_in and e.unit is not None),
    "dump_own": ("dump", lambda u, e: e.side == u.side),
    "break_me": ("break", lambda u, e: e.side == u.side),
    "break_opp": ("break", lambda u, e: e.side != u.side),
}

CONDITIONS = {
    "belly_item": lambda b, u, e: u.inner is not None,
}


# ---------- 动作 ----------

def _nested(b, u):
    """照做、抖、催引出来的动作里，再遇到抖、催，一律不做，写「到头：套娃」。不然几件互相抖能抖到天亮。"""
    if b.borrowed or getattr(b, "hurrying", 0):
        b.log.add(b.t, "到头", u.ref, b.cause, ch=b.chain, lv=b.layer, why="套娃")
        return True
    return False


def act_shake(b, u, act, ev, pct):
    """抖：who 里每件肚里套着物品的，让套着的那件现在就做一遍，力道 = min(写的数, 它平时套着的力道)。"""
    if _nested(b, u):
        return None
    did = False
    for x in targets.items(b, u, act.get("who", "self")):
        if x.inner is not None:
            power = min(amount(b, u, act, ev, 100), b.inner_power(x))
            b.borrowed = True
            did |= b.do_full_of(x, x.inner, power * pct // 100)
            b.borrowed = False
    if not did:
        b.miss(u, "肚里没东西")
    return None


def act_hurry(b, u, act, ev, pct):
    """催：让那件现在就响。没盖、没用完、肚里有水、离上次响够了间隔才催得动；肚里有几成水出几成力，水清零。"""
    if _nested(b, u):
        return None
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
        power = min(99, 100 * x.water // x.c.cap)
        x.water, x.last_ring = 0, b.t
        x.rings += 1
        b.note_water(x)
        b.out.append(Ev("ring", x.side, x.rings, x, None, -1, u.side))
        b.hurrying = getattr(b, "hurrying", 0) + 1
        b.do_full_of(x, x.c, power)
        b.hurrying -= 1
    return None


def act_seat(b, u, act, ev, pct):
    """借座：who 每件的下一块改从我的开口落下，用一次就没。"""
    who = targets.items(b, u, act.get("who", "in"))
    if not who:
        return b.miss(u, "扑空")
    for x in who:
        x.ctx["seat"] = u.segs
        b.note("加", u, x.ref, 0, how="借座")
    return None


def act_carry(b, u, act, ev, pct):
    """捎：己方某堆没钉的至多 N，直接搬到自己开口最外那一段，隔几段都一下到。只往外捎。
    pile 写 ev 是引起这件事的那一堆；写了 seg 按 seg 挑；都没写，挑里侧各段里最重的一堆。"""
    spec = act.get("pile", {})
    dst = u.segs[-1]
    if spec == "ev":
        p = targets.pile(b, u, "ev", ev, loose=True)
    elif "seg" in spec:
        p = targets.pile(b, u, {**spec, "side": "own"}, ev, loose=True)
    else:
        shape = spec.get("shape", "any")
        shapes = targets.SOLID if shape == "any" else (targets.SHAPE_NAMES.index(shape),)
        inner = tuple(range(dst))
        got = b.board.heaviest(u.side, inner, shapes, False, True) if inner else None
        p = (u.side, *got) if got else None
    if not p or p[0] != u.side or p[1] >= dst:
        return b.miss(u, "扑空")
    n = min(amount(b, u, act, ev, pct), b.board.loose(*p))
    if n <= 0:
        return b.miss(u, "扑空")
    b.move(p, (p[0], dst, p[2]), n, "推", u)
    return None


def act_hand(b, u, act, ev, pct):
    """递：肚里攒的至多 N 递进 who 的肚里；写 pull 反过来，从 who 肚里收到自己这儿。肚里套着物品的一方递不进。"""
    who = targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "没人接")
    cap, moved = amount(b, u, act, ev, pct), 0
    for x in who:
        src, dst = (x, u) if act.get("pull") else (u, x)
        if dst.inner is not None:
            b.miss(u, "肚里占着")
            continue
        n = min(src.stash, cap)
        if n <= 0:
            continue
        src.stash -= n
        dst.stash += n
        moved += n
        b.note("攒", u, dst.ref, n, total=dst.stash, how="递", left=src.stash)
    if not moved:
        b.miss(u, "肚里空的")
    return None


def _opp_segs(b, u, act):
    seg = act.get("seg", "heavy")
    if seg == "heavy":
        p = targets.pile(b, u, {"side": "opp"})
        return (p[1],) if p else u.segs
    return A.SEG_MODE.get(seg, u.segs)


def act_puff(b, u, act, ev, pct):
    """吐气：肚里攒的全吐成气，顶在对面那一段板底。算倒过一次。"""
    if u.stash <= 0:
        return b.miss(u, "肚里空的")
    n, u.stash = u.stash, 0
    u.dumped += 1
    b.note("倒", u, u.ref, n, how="吐气")
    for seg, part in b.parts(n, _opp_segs(b, u, act)):
        b.put(u, 1 - u.side, seg, GS, part)
    b.out.append(Ev("dump", u.side, n, u, None, -1, u.side))
    return None


def act_lend(b, u, act, ev, pct):
    """放债：先往对面近段落一块方（N × give%，不算落块），再往自己肚里攒 N。"""
    if u.inner is not None:
        return b.miss(u, "肚里占着")
    n = amount(b, u, act, ev, pct)
    give = n * act.get("give", 50) // 100
    if give > 0:
        b.put(u, 1 - u.side, 0, SQ, give)
    u.stash += n
    b.note("攒", u, u.ref, n, total=u.stash, how="放债")
    return None


def act_rush_opp(b, u, act, ev, pct):
    """替对面抢声：对面正在数，计数加 N 拍。"""
    b.rush(1 - u.side, act["n"], u)


ACTIONS = {"shake": act_shake, "hurry": act_hurry, "seat": act_seat, "carry": act_carry, "hand": act_hand,
           "puff": act_puff, "lend": act_lend, "rush_opp": act_rush_opp}
WEIGHT_KEYS = {"carry": "carry", "hand": "hand", "lend": "lend"}
PRICE_WEIGHT = {"carry": 70, "hand": 40, "lend": 80}


# ---------- 引擎里补的五处（只加不改） ----------

def _install():
    if getattr(Battle, "_items3", False):
        return
    Battle._items3 = True

    ring = Battle.ring
    do_full_of = Battle.do_full_of

    def ring_hooked(self, u):
        self._ringing = u
        ring(self, u)
        self._ringing = None

    def do_full_hooked(self, u, compiled, pct, copied=False):
        if getattr(self, "_ringing", None) is u and compiled is u.c:
            self._ringing = None
            self.out.append(Ev("ring", u.side, u.rings, u, None, -1, u.side))
        return do_full_of(self, u, compiled, pct, copied)

    Battle.ring, Battle.do_full_of = ring_hooked, do_full_hooked

    step_count = Battle.step_count

    def count_hooked(self):
        was, called = self.touching, self.called
        step_count(self)
        if called and was >= 0 and self.touching != was and self.winner is None:
            self.system_chain([Ev("break", was, called)])

    Battle.step_count = count_hooked

    dump = A.ACTIONS["dump"]

    def dump_hooked(b, u, act, ev, pct):
        who = targets.items(b, u, act.get("who", "self"))
        had = [(x, x.stash) for x in who]
        dump(b, u, act, ev, pct)
        for x, before in had:
            if before > 0 and x.stash == 0:
                b.out.append(Ev("dump", x.side, before, x, None, -1, u.side))

    A.ACTIONS["dump"] = dump_hooked

    land_segs = A.land_segs

    def land_hooked(b, u, act):
        seat = u.ctx.pop("seat", None)
        return seat if seat else land_segs(b, u, act)

    A.land_segs = land_hooked

    per_value = A.per_value

    def per_hooked(b, u, act, ev):
        name = act["per"]
        if name == "gaps":
            used = sum(x.c.cells for x in b.units[u.side])
            value = max(0, b.setups[u.side]["cells"] - used)
        elif name == "inners":
            value = sum(1 for x in b.units[u.side] if x.inner is not None)
        else:
            return per_value(b, u, act, ev)
        top = act.get("per_max")
        return min(value, top) if top is not None else value

    A.per_value = per_hooked


_install()

MINE = ("items/tao.json", "items/shao.json", "items/zan.json", "items/bridge-items3.json")


def check_mine():
    """只拿物品三自己的 108 件过一遍入库检查（配额按这 108 件数）。"""
    from heavy.formula import load_catalog, load_items
    from heavy.lint import check
    bad, quota, n = check(load_catalog(items=load_items(*MINE, "blanks.json")))
    print(f"  物品三 {n} 件，主动作占比 {quota}")
    for line in bad:
        print("  ", line)
    return not bad


def main():
    from heavy import selftest
    ok = True
    for name, fn in (("对局（带新零件）", selftest.test_battles), ("物品三自己的 108 件", check_mine),
                     ("全表", selftest.test_items)):
        print(f"【{name}】")
        passed = fn()
        print("  通过" if passed else "  没过")
        ok &= passed
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
