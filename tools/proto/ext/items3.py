"""物品三（套、捎、攒）要的新零件，说明在 data/parts/req-items3.json。

heavy/ 一行不改。import 这个文件就把零件挂上登记表；打一场用 run_items3。
它站在 experiments/ext.py 的 ExtBattle 上（那里已有的 shake、hurry、dump_own、break_me、
break_opp、out_ring、belly_item、rich、counting_opp 照原样借用），这里只补自己的：

  触发  stash_side  两侧邻居往肚里攒了、吞了、或被递进了东西
  动作  hand   递：把自己肚里攒的至多 N 递进某件的肚里
        puff   吐气：肚里攒的全吐成气，顶到对面某段板底
        lend   放债：往对面近段落一块方，自己肚里攒更多
        carry  捎：己方某堆没钉的至多 N，直接搬到自己开口那一段
  数    gaps   己方架上空着几格     rings  自己响过几次     inners  己方几件肚里套着东西

自测：py -3 tools/proto/ext/items3.py     （入库检查 + 400 场随机对局重放，带上新零件）
"""
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from experiments import ext as X                     # noqa: E402  先挂上前人留下的那批
from heavy import actions as A                       # noqa: E402
from heavy import formula as F                       # noqa: E402
from heavy import targets                            # noqa: E402
from heavy.actions import ACTIONS, Ev, amount        # noqa: E402
from heavy.rules import GS, RULES, SQ                 # noqa: E402
from heavy.triggers import TRIGGERS                  # noqa: E402

# ---------- 触发 ----------

TRIGGERS.update({
    "stash_side": ("stash", lambda u, e: e.unit is not None and (e.unit is u.nb_in or e.unit is u.nb_out)),
})


def _stashed(b, x, n, actor):
    if n > 0:
        b.out.append(Ev("stash", x.side, n, x, None, -1, actor.side))


_stash = ACTIONS["stash"]


def act_stash(b, u, act, ev, pct):
    before = u.stash
    _stash(b, u, act, ev, pct)
    _stashed(b, u, u.stash - before, u)


# ---------- 数 ----------

_per_value = A.per_value


def per_value(b, u, act, ev):
    name = act["per"]
    if name == "gaps":
        value = b.gaps[u.side]
    elif name == "rings":
        value = u.rings
    elif name == "inners":
        value = sum(1 for x in b.units[u.side] if x.inner is not None)
    else:
        return _per_value(b, u, act, ev)
    top = act.get("per_max")
    return min(value, top) if top is not None else value


A.per_value = per_value


# ---------- 动作 ----------

def act_hand(b, u, act, ev, pct):
    """递：肚里攒的至多 N 递进别人的肚里；写 pull 就反过来，从别人肚里收到自己这儿。
    肚里套着东西的一方递不进也收不了。who 可以是几件，挨个来，N 是每件的上限。"""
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
        _stashed(b, dst, n, u)
    if not moved:
        b.miss(u, "肚里空的")


def _opp_segs(b, u, act):
    seg = act.get("seg", "heavy")
    if seg == "heavy":
        p = targets.pile(b, u, {"side": "opp"})
        return (p[1],) if p else u.segs
    if seg == "front":
        return u.segs
    return A.SEG_MODE[seg]


def act_puff(b, u, act, ev, pct):
    """吐气：肚里攒的全吐成气，顶在对面那一段板底下。算倒出来过。"""
    if u.stash <= 0:
        return b.miss(u, "肚里空的")
    n, u.stash = u.stash, 0
    b.note("倒", u, u.ref, n, how="吐气")
    for seg, part in b.parts(n, _opp_segs(b, u, act)):
        b.put(u, 1 - u.side, seg, GS, part)
    u.counts["dumped"] = u.counts.get("dumped", 0) + 1
    b.out.append(Ev("dump", u.side, n, u, None, -1, u.side))


def act_lend(b, u, act, ev, pct):
    """放债：先往对面近段落一块方（给出去的），自己肚里攒进更多（要回来的）。不算落块。"""
    if u.inner is not None:
        return b.miss(u, "肚里占着")
    n = amount(b, u, act, ev, pct)
    give = n * act.get("give", 50) // 100
    if give > 0:
        b.put(u, 1 - u.side, 0, SQ, give)
    u.stash += n
    b.note("攒", u, u.ref, n, total=u.stash, how="放债")
    _stashed(b, u, n, u)


def act_carry(b, u, act, ev, pct):
    """捎：己方某堆没钉的至多 N，直接搬到自己开口最外的那一段，隔几段都一下到。
    只往外捎：那堆必须在自己开口里侧的段上，不然写「扑空」。
    pile 写 ev 就是引起这件事的那一堆；没写段，就挑里侧各段里最重的一堆。"""
    spec = act.get("pile", {})
    dst = u.segs[-1]
    if spec == "ev":
        p = targets.pile(b, u, "ev", ev, loose=True)
    elif "seg" in spec:
        p = targets.pile(b, u, {**spec, "side": "own"}, ev, loose=True)
    else:                                   # 没写哪段：挑别段里最重的一堆，本段的不算
        shapes = targets.SOLID if spec.get("shape", "any") == "any" else (targets.SHAPE_NAMES.index(spec["shape"]),)
        inner = tuple(g for g in range(dst))
        got = b.board.heaviest(u.side, inner, shapes, False, True) if inner else None
        p = (u.side, *got) if got else None
    if not p or p[0] != u.side or p[1] >= dst:
        return b.miss(u, "扑空")
    n = min(amount(b, u, act, ev, pct), b.board.loose(*p))
    if n <= 0:
        return b.miss(u, "扑空")
    b.move(p, (p[0], dst, p[2]), n, "推", u)


_dump = ACTIONS["dump"]


def act_dump(b, u, act, ev, pct):
    """原版的倒从没记过「这一场倒过」，条件 dumped 永远不成立；这里补上。"""
    who = targets.items(b, u, act.get("who", "self"))
    had = [x.stash for x in who]
    _dump(b, u, act, ev, pct)
    for x, before in zip(who, had):
        if before > 0 and x.stash == 0:
            x.counts["dumped"] = x.counts.get("dumped", 0) + 1


def act_rush(b, u, act, ev, pct):
    """抢声，写 side: opp 就是替对面抢。"""
    b.rush(1 - u.side if act.get("side") == "opp" else u.side, act["n"], u)


def _once(kind):
    """照做、抖、催引出来的动作里，再遇到照做、抖、催，一律不做，写「到头：套娃」。不然几件互相抖能抖到天亮。"""
    inner = ACTIONS[kind]

    def run(b, u, act, ev, pct):
        depth = getattr(b, "nest_depth", 0)
        if depth:
            return b.log.add(b.t, "到头", u.ref, b.cause, ch=b.chain, lv=b.layer, why="套娃")
        b.nest_depth = depth + 1
        try:
            return inner(b, u, act, ev, pct)
        finally:
            b.nest_depth = depth
    return run


ACTIONS.update({k: _once(k) for k in ("copy", "shake", "hurry")})

ACTIONS.update({"stash": act_stash, "hand": act_hand, "puff": act_puff, "lend": act_lend, "carry": act_carry,
                "dump": act_dump, "rush": act_rush})
F.WEIGHT_KEYS.update({"hand": "hand", "lend": "lend", "carry": "carry"})
F.PRICES["weight"].setdefault("hand", 40)
F.PRICES["weight"].setdefault("lend", 80)
F.PRICES["weight"].setdefault("carry", 70)


# ---------- 引擎 ----------

class Items3Battle(X.ExtBattle):
    def __init__(self, me, foe, line, catalog, rules=RULES, **kw):
        super().__init__(me, foe, line, catalog, rules, **kw)
        self.gaps = [self._gaps(d) for d in (me, foe)]

    def _gaps(self, data):
        used = sum(self.catalog.get(p["id"], p.get("tier", 0)).cells for p in data["items"])
        return max(0, data["cells"] - used)

    def swallow(self, p, n, u):
        before = u.stash
        super().swallow(p, n, u)
        _stashed(self, u, u.stash - before, u)


def run_items3(me, foe, line, catalog, rules=RULES, **kw):
    return Items3Battle(me, foe, line, catalog, rules, **kw).run()


def install():
    """让实验台和自测都用这一份引擎。"""
    from heavy import lab, selftest
    lab.run_battle = run_items3
    selftest.run_battle = run_items3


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
    install()
    from heavy import selftest
    ok = True
    for name, fn in (("对局（带新零件）", selftest.test_battles), ("物品三自己的 108 件", check_mine),
                     ("全表（别的线交货前，配额会被样品拖着）", selftest.test_items)):
        print(f"【{name}】")
        passed = fn()
        print("  通过" if passed else "  没过")
        if "全表" not in name:
            ok &= passed
    return 0 if ok else 1


if __name__ == "__main__":
    random.seed(0)
    raise SystemExit(main())
