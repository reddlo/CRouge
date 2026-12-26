"""动作：一件物品的「底」能做的事（§12）。

每个函数的参数都一样：b 战斗，u 做动作的物品，act 动作数据，ev 引起它的事（没有就是 None），
pct 力道（正常 100，套着的和照做的另算）。数据里的 n 已经按档次算好。
"""
from . import targets
from .rules import GS, RD, SQ


class Ev:
    """一件「发生了的事」，别的物品可能会响应它。"""
    __slots__ = ("kind", "side", "unit", "pile", "n", "id", "actor", "segs")

    def __init__(self, kind, side, n=0, unit=None, pile=None, id=-1, actor=-1, segs=()):
        self.kind, self.side, self.n = kind, side, n
        self.unit, self.pile, self.id, self.actor = unit, pile, id, actor
        self.segs = segs                       # 落块：落到了哪几段


def per_value(b, u, act, ev):
    """「每块没花的钱」「每捎一晚」这类数从哪来。"""
    name = act["per"]
    if name == "event":
        value = ev.n if ev else 0
    elif name == "cups":                       # 引起它的那股水，按百分之一杯算
        value = ev.n // 10 if ev else 0
    elif name == "pile_here":
        value = max(b.board.w[u.side][seg][SQ] for seg in u.segs)
    elif name == "stash":
        value = u.stash
    elif name == "flips":                      # 这一场姿态变过几回（开场那次不算）
        value = b.flips
    elif name == "rings":                      # 自己响过几次，这一次也算
        value = u.rings
    elif name == "gaps":                       # 己方架上空着几格
        value = b.gaps[u.side]
    elif name == "inners":                     # 己方几件肚里套着物品
        value = sum(1 for x in b.units[u.side] if x.inner is not None)
    elif name == "tower":                      # 己方最重一堆有多重
        got = b.board.heaviest(u.side, (0, 1, 2), targets.SOLID)
        value = b.board.w[u.side][got[0]][got[1]] if got else 0
    else:
        value = u.ctx.get(name, 0)
    top = act.get("per_max")
    return min(value, top) if top is not None else value


def amount(b, u, act, ev, pct):
    n = act["n"]
    if "per" in act:
        value = per_value(b, u, act, ev)
        if "k10" in act:                     # n + k × 某个数；k 存的是十倍
            n += act["k10"] * value // 10
        elif "top" in act:                   # n + 某个数的百分之几，后一半至多 top
            n += min(act["top"], value * act["take_pct"] // 100)
        else:                                # 某个数的百分之几，至多 n
            n = min(n, value * act["take_pct"] // 100)
    return n if pct == 100 else n * pct // 100


# ---------- 落块 ----------

SEG_MODE = {"near": (0,), "mid": (1,), "tip": (2,), "spread": (0, 1, 2)}


def tower_seg(b, side):
    """己方方圆软里最重一堆所在的段（平手靠外）；板上空着返回 None。"""
    got = b.board.heaviest(side, (0, 1, 2), targets.SOLID)
    return got[0] if got else None


def take_seat(u):
    """借座：下一块从别人的开口落，用一次就没。"""
    seat, u.seat = u.seat, None
    return seat


def land_segs(b, u, act):
    seat = take_seat(u)
    if seat:
        return seat
    seg = act.get("seg")
    if seg == "ends":                          # 两头各一半，余数给近段
        return (0, 2)
    if seg == "inward":                        # 开口那段往里一段（近段就是近段）
        return (max(0, u.segs[0] - 1),)
    if seg == "tower" or (u.tower and seg in (None, "here")):
        top = tower_seg(b, u.side)
        return (top,) if top is not None else u.segs
    segs = SEG_MODE.get(seg or "here", u.segs)
    if act.get("slip") and b.posture_of(u.side) > 0:       # 低着时落在外一段
        segs = tuple(min(2, s + 1) for s in segs)
    return segs


def act_fall(b, u, act, ev, pct):
    own = not b.borrowed                       # 套着的、照做的不吃加值，也不算「上一次自己落的」
    n = amount(b, u, act, ev, pct)
    if own and u.fixed and u.fixed_w:          # 照旧：头一块多重以后都这么重
        weight = u.fixed_w
    else:
        if own and u.fresh:                    # 加值一下只吃一回，给第一个落块动作（§4）
            n += u.flat_all + u.flat_next
            u.flat_next = 0
            u.fresh = False
        pct_sum = max(-60, u.pct - u.fade * u.falls) if own and u.fade else u.pct
        pct_sum += b.empty_bonus(u)            # 包袱皮：那一段肚子空着的多几成
        belly, plank = u.scale_w
        weight = n * (100 + pct_sum) * belly * plank // 1_000_000
        if own and u.fixed and weight > 0:
            u.fixed_w = weight
    if own:
        u.falls += 1
    shape = act.get("shape", SQ)
    if own and b.ringing is u:                 # 只管接满时自己的主效果
        if u.dry and u.rings <= u.dry:
            return b.miss(u, "第一次不生效")
        if u.owe_out or (u.owe and u.rings <= u.owe):
            u.owed += weight
            u.owe_shape = shape
            return b.miss(u, "先记着，下次补上")
        if u.owe and u.owed:
            weight, u.owed = weight + u.owed * (100 + u.owe_bonus) // 100, 0
    segs = land_segs(b, u, act)
    if own and u.shape_heavy:                  # 并进落点那段最重的一堆
        got = b.board.heaviest(u.side, (segs[0],), targets.SOLID)
        shape = got[1] if got else shape
    b.land(u, shape, weight, segs)
    if own and weight > 0:
        u.last_fall = (shape, weight)
    return None


def act_glue_fall(b, u, act, ev, pct):
    """粘落：和 fall 一样，对面此刻每有一件口上糊着或盖着，先加 k10 ÷ 10（两样都有算一件）。"""
    stuck = sum(1 for x in b.units[1 - u.side] if x.goo_until or x.lid_until)
    return act_fall(b, u, {**act, "n": act["n"] + act.get("k10", 0) * stuck // 10}, ev, pct)


def act_grow(b, u, act, ev, pct):
    """往引起这件事的那一堆上再加一层，形状跟着那一堆。"""
    if not ev or not ev.pile:
        return b.miss(u, "那一堆已经没了")
    side, seg, shape = ev.pile
    if b.board.w[side][seg][shape] <= 0:
        return b.miss(u, "那一堆已经没了")
    b.put(u, side, seg, shape, amount(b, u, act, ev, pct))


def act_gas(b, u, act, ev, pct):
    n = amount(b, u, act, ev, pct)
    side = u.side if act.get("side") == "own" else 1 - u.side
    seg = act.get("seg", "heavy")
    if seg == "heavy":
        p = targets.pile(b, u, {"side": act.get("side", "opp")})
        if not p:
            return b.miss(u, "那边没有块")
        segs = (p[1],)
    else:
        segs = SEG_MODE.get(seg, u.segs)
    for seg_i, part in b.parts(n, segs):
        b.put(u, side, seg_i, GS, part)


# ---------- 动已经落下的块 ----------

def act_knock(b, u, act, ev, pct):
    p = targets.pile(b, u, act["pile"], ev)
    if not p:
        return b.miss(u, "没有能削的块")
    b.sink(p, amount(b, u, act, ev, pct), "敲", u)


def act_push(b, u, act, ev, pct):
    p = targets.pile(b, u, act["pile"], ev, loose=True)
    if not p:
        return b.miss(u, "没有能推的块")
    side, seg, shape = p
    n = min(amount(b, u, act, ev, pct), b.board.loose(*p))
    if n <= 0:
        return b.miss(u, "块被固定，推不动")
    if act.get("dir", "in") == "in":
        if seg > 0:
            b.move(p, (side, seg - 1, shape), n, "推", u)
        elif act.get("over"):
            b.move(p, (1 - side, 0, shape), n, "推", u)
        else:
            b.miss(u, "推到中心，推不动了")
    elif seg < 2:
        b.move(p, (side, seg + 1, shape), n, "推", u)
    else:
        b.sink(p, n, "推", u)


def act_turn(b, u, act, ev, pct):
    p = targets.pile(b, u, act["pile"], ev, loose=True)
    if not p or p[2] == act["to"]:
        return None if act.get("quiet") else b.miss(u, "没有能变的块")      # 顺带的小动作没成，不上屏
    n = min(amount(b, u, act, ev, pct), b.board.loose(*p))
    b.turn(p, act["to"], n, u)


def act_nail(b, u, act, ev, pct):
    p = targets.pile(b, u, act["pile"], ev, loose=True)
    if not p:
        return b.miss(u, "没有能固定的块")
    b.nail(p, min(amount(b, u, act, ev, pct), b.board.loose(*p)), u)


def act_crack(b, u, act, ev, pct):
    """裂开：一半往里、一半往外，单数那一份往里。"""
    p = targets.pile(b, u, act["pile"], ev, loose=True)
    if not p:
        return b.miss(u, "没有能拆的块")
    side, seg, shape = p
    n = min(amount(b, u, act, ev, pct), b.board.loose(*p))
    inner, outer = (n + 1) // 2, n // 2
    b.move(p, (side, seg - 1, shape) if seg else (1 - side, 0, shape), inner, "裂", u)
    if not outer:
        return
    if seg < 2:
        b.move(p, (side, seg + 1, shape), outer, "裂", u)
    else:
        b.sink(p, outer, "裂", u)


def act_gather(b, u, act, ev, pct):
    """把同一形状、散在别段的块归到最重的那一堆，先搬靠里的。"""
    p = targets.pile(b, u, {"side": "own", **act.get("pile", {})}, ev)
    if not p:
        return b.miss(u, "没有能合并的块")
    side, seg, shape = p
    left = amount(b, u, act, ev, pct)
    moved = False
    for other in range(3):
        n = min(left, b.board.loose(side, other, shape)) if other != seg else 0
        if n > 0:
            b.move((side, other, shape), p, n, "并", u)
            left -= n
            moved = True
    if not moved:
        b.miss(u, "别处没有同样的块")


def act_swap(b, u, act, ev, pct):
    """两家同一段最重的各一堆，各搬至多 n 到对面。对面那段空着就扑空。"""
    top = amount(b, u, act, ev, pct)
    for seg in reversed(u.segs):
        theirs = b.board.heaviest(1 - u.side, (seg,), targets.SOLID, loose=True)
        if not theirs:
            continue
        if b.pins[1 - u.side][seg] >= b.t:     # 对面那段按着：两边都不动
            return b.miss(u, "被按住，动不了")
        ours = b.board.heaviest(u.side, (seg,), targets.SOLID, loose=True)
        n_theirs = min(top, b.board.loose(1 - u.side, *theirs))
        n_ours = min(top, b.board.loose(u.side, *ours)) if ours and b.pins[u.side][seg] < b.t else 0   # 我这段按着：只拿不给
        b.move((1 - u.side, *theirs), (u.side, *theirs), n_theirs, "换", u)
        if n_ours:
            b.move((u.side, *ours), (1 - u.side, *ours), n_ours, "换", u)
        return None
    return b.miss(u, "没有能交换的块")


def act_prick(b, u, act, ev, pct):
    """戳气：把指定那一边的气全戳破，或至多 n。"""
    side = u.side if act.get("side", "own") == "own" else 1 - u.side
    left = amount(b, u, act, ev, pct) if act["n"] else None
    total = 0
    for seg in range(3):
        have = b.board.w[side][seg][GS]
        n = have if left is None else min(have, left - total)
        if n > 0:
            total += b.prick(side, seg, n, u)
    if not total:
        b.miss(u, "没有气泡")


def act_rollall(b, u, act, ev, pct):
    """震一下：指定那一边的圆块马上往低处滚一段。板子平着就没用。"""
    side = u.side if act.get("side", "opp") == "own" else 1 - u.side
    if not b.posture:
        return b.miss(u, "跷跷板是平的")
    b.roll((side,), u)


# ---------- 肚子 ----------

def act_stash(b, u, act, ev, pct):
    if u.inner:
        return b.miss(u, "装着物品，存不了")
    n = amount(b, u, act, ev, pct)
    u.stash += n
    b.note("攒", u, u.ref, n, total=u.stash)
    b.stashed(u, n, u)


def act_swallow(b, u, act, ev, pct):
    """吞进肚子：从板上拿走，暂时不算分量。肚里最多装 times 口。"""
    if u.inner:
        return b.miss(u, "装着物品，存不了")
    p = targets.pile(b, u, act["pile"], ev, loose=True)
    if not p:
        return b.miss(u, "没有能吃的块")
    bite = amount(b, u, act, ev, pct)
    n = min(bite, b.board.loose(*p), bite * act.get("times", 1) - u.stash)
    if n <= 0:
        return b.miss(u, "已经吃饱了")
    b.swallow(p, n, u)


def act_dump(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "self"))
    if not who:
        return b.miss(u, "没有可选的物品")
    for x in who:
        if x.stash <= 0:
            b.miss(x, "没有存的东西")
            continue
        n, x.stash = x.stash, 0
        x.dumped += 1
        b.note("倒", x, x.ref, n)
        shape, segs = act.get("shape", SQ), land_segs(b, x, act)
        b.land(x, shape, n, segs)
        b.out.append(Ev("dump", x.side, n, x, (x.side, segs[0], shape), -1, u.side))


# ---------- 动别的物品 ----------

def act_again(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "没有可选的物品")
    cap = amount(b, u, act, ev, pct)
    for x in who:
        if not x.last_fall:
            b.miss(u, "它还没放过块")
            continue
        shape, weight = x.last_fall
        b.land(x, shape, min(cap, weight), take_seat(x) or x.segs)


def _boost(field, how):
    def run(b, u, act, ev, pct):
        who = targets.items(b, u, act.get("who", "self"))
        if not who:
            return b.miss(u, "没有可选的物品")
        full = amount(b, u, act, ev, pct)
        for x in who:
            n = max(1, full // x.c.cells) if field == "speed" else full      # 加快按格分（§9）
            setattr(x, field, getattr(x, field) + n)
            b.note("加", u, x.ref, n, how=how)
            if field == "speed":
                b.note_water(x)
    return run


def act_tag(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "sides"))
    if not who:
        return b.miss(u, "没有可选的物品")
    for x in who:
        x.tags |= set(act["tag"])
        b.note("加", u, x.ref, 0, how="标签", tag=act["tag"])


def nested(kind):
    """照做、抖、催引出来的动作里，再遇到这三样一律不做，写「到头：套娃」，免得互相套个没完。"""
    def wrap(fn):
        def run(b, u, act, ev, pct):
            if b.nest:
                b.log.add(b.t, "到头", u.ref, b.cause, ch=b.chain, lv=b.layer, why="套娃")
                return None
            b.nest += 1
            try:
                return fn(b, u, act, ev, pct)
            finally:
                b.nest -= 1
        run.__name__ = kind
        return run
    return wrap


@nested("copy")
def act_copy(b, u, act, ev, pct):
    """照做：把那件接满时做的事，由自己在自己的位置做一遍。照做不能照做。

    用的是自己的料：数字按自己的档次算；它的肚子比自己大，就按两个肚量的比例打折。
    """
    who = targets.items(b, u, act.get("who", "in"))
    if not who:
        return b.miss(u, "没有可选的物品")
    for x in who:
        if not x.c.cap:
            b.miss(u, "它不能被复制")
            continue
        power = min(act["n"], 100 * u.c.cap // x.c.cap)
        was, b.borrowed = b.borrowed, True
        b.do_full_of(u, b.catalog.recompile(x.c, u.c.tier), power * pct // 100, copied=True)
        b.borrowed = was


# ---------- 动水 ----------

def act_pour(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "没有可选的物品")
    if act.get("use") == "own":            # 把自己攒的雨全倒出去
        n, u.water = u.water, 0
        b.note_water(u)
        if n <= 0:
            return b.miss(u, "自己的计时是空的")
    else:
        n = amount(b, u, act, ev, pct)
    for x in who:
        b.pour(u, x, n)


def act_drain(b, u, act, ev, pct):
    """从对面一件里抽水，再灌给自己这边的某一件。"""
    src = targets.items(b, u, act.get("from", "front"))
    src = [x for x in src if x.water > 0]
    if not src:
        return b.miss(u, "对方计时是空的")
    x = src[0]
    n = min(amount(b, u, act, ev, pct), x.water)
    x.water -= n
    b.note("抽", u, x.ref, n)
    b.note_water(x)
    for y in targets.items(b, u, act.get("who", "out")):
        b.pour(u, y, n)
        break


def _mouth(kind):
    def run(b, u, act, ev, pct):
        if act.get("who") == "actor":          # 动了我的块的那件（hit_own 引出来的）
            x = ev.unit if ev is not None else None
            if x is None or x.side == u.side:
                return b.miss(u, "找不到动手的物品")
            who = [x]
        else:
            who = targets.items(b, u, act.get("who", "out"))
        if not who:
            return b.miss(u, "正对面没有物品" if act.get("who", "").startswith("front") else ("对方没有物品" if act.get("who", "").startswith("opp") else "没有可选的物品"))
        n = amount(b, u, act, ev, pct)
        for x in who:
            b.mouth(x, kind, max(1, n // x.c.cells) if kind == "敞" else n, u, keep=bool(act.get("keep")))   # 敞开按格分（§9）
    return run


def act_wipe(b, u, act, ev, pct):
    done = False
    for x in targets.items(b, u, act.get("who", "sides")):
        if x.goo_until:
            b.unmouth(x, "糊", "抹", u)
            done = True
    if not done and not act.get("quiet"):
        b.miss(u, "没有被减速")


# ---------- 动数数和板 ----------

def act_cut(b, u, act, ev, pct):
    b.cut(1 - u.side, act["n"], u)


def act_rush(b, u, act, ev, pct):
    """抢声；写 side: opp 就是替对面抢。"""
    b.rush(1 - u.side if act.get("side") == "opp" else u.side, act["n"], u)


def _lever_segs(b, u, name, side):
    """臂动在哪一段：自己开口那段、指定段，或那一边最重一堆所在的段。"""
    if name == "here":
        return u.segs
    if name == "heavy":                        # 整段总重最重的那一段（第三轮审查 23）；平手取靠里
        best, top = None, 0
        for seg in range(3):
            total = sum(b.board.w[side][seg][sh] for sh in targets.SOLID)
            if total > top:
                best, top = seg, total
        return (best,) if best is not None else ()
    return SEG_MODE[name]


def _arm(up):
    def run(b, u, act, ev, pct):
        side = u.side if up else 1 - u.side
        segs = _lever_segs(b, u, act.get("seg", "tip"), side)
        if not segs:
            return b.miss(u, "那边没有块")
        for seg in segs:
            b.lever(side, seg, amount(b, u, act, ev, pct), act["ticks"], up, u)
    return run


def act_roll_out(b, u, act, ev, pct):
    """己方圆块往外挪一段（梢段的不动）；side=opp 时对面的往里挪一段（近段的不动，不过垫子）。合计至多 N。"""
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
        b.miss(u, "没有圆球")


def act_roll_clock(b, u, act, ev, pct):
    """拨圆块的滚动计时：reset 清零，ripe 到点（下一拍就滚）。"""
    if not b.posture:
        return b.miss(u, "跷跷板是平的")
    b.tilt_run = b.rules.roll_ticks if act.get("set") == "ripe" else 0
    b.note("加", u, "板", b.tilt_run, how="滚的计时")
    return None


def act_stack_on(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "sides"))
    if not who:
        return b.miss(u, "没有可选的物品")
    for x in who:
        x.tower = True
        b.note("加", u, x.ref, 0, how="往高处摞")
    return None


def act_mortar(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "没有可选的物品")
    for x in who:
        x.nailed = True
        b.note("加", u, x.ref, 0, how="抹灰")
    return None


# ---------- 物品二 ----------

def act_fish(b, u, act, ev, pct):
    """捞：从己方这一场掉进水里的总数里捞回至多 N，原数落在开口；定了 fish_any 的不够再捞对面的。"""
    want = amount(b, u, act, ev, pct)
    own = min(want, b.drowned[u.side])
    b.drowned[u.side] -= own
    other = 0
    if "fish_any" in b.flags[u.side] and own < want:
        other = min(want - own, b.drowned[1 - u.side])
        b.drowned[1 - u.side] -= other
    if own + other <= 0:
        return b.miss(u, "水里没有块")
    b.note("加", u, u.ref, own + other, how="捞")
    b.land(u, act.get("shape", SQ), own + other, land_segs(b, u, act))
    return None


SIDE_TRAITS = ("gas_keep", "fish_any")


def act_trait(b, u, act, ev, pct):
    k = act["k"]
    if k in SIDE_TRAITS:
        b.flags[u.side].add(k)
    else:
        setattr(u, k, True)                    # no_leak、backflow、sieve、lid_rain（只管自己，第三轮审查 19）
    b.note("加", u, u.ref, 0, how="性子", tag=k)


def act_gas_drift(b, u, act, ev, pct):
    """吹：板底的气往外挪一段，先中段再近段，合计至多 N。"""
    side = 1 - u.side if act.get("side", "opp") == "opp" else u.side
    left, moved = amount(b, u, act, ev, pct), False
    for seg in (1, 0):
        n = min(left, b.board.w[side][seg][GS])
        if n > 0:
            b.move((side, seg, GS), (side, seg + 1, GS), n, "吹", u)
            left -= n
            moved = True
    if not moved:
        b.miss(u, "没有气泡")


@nested("hurry")
def act_hurry(b, u, act, ev, pct):
    """催：它现在就响，肚里几成水出几成力（满的按 99），水清零，算响过一次。在当前链里做。"""
    who = targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "没有可选的物品")
    for x in who:
        gap = (x.c.base_ticks * 100 + b.rules.rate_cap - 1) // b.rules.rate_cap
        if not x.c.cap or x.lid_until or x.done or x.water <= 0 or x.c.mode != "ring":
            b.miss(u, "它现在触发不了")
            continue
        if b.t - x.last_ring < gap:
            b.miss(u, "它刚触发过")
            continue
        power = min(99, 100 * x.water // x.c.cap)
        x.water, x.last_ring = 0, b.t
        x.rings += 1
        b.note_water(x)
        x.fresh = True                         # 催出来的是它自己的一下：吃加值
        was, b.borrowed = b.borrowed, False
        b.do_full_of(x, x.c, power)
        b.borrowed = was
    return None


DEEPEN_TOP = 5                                 # 数满几声，加深最多加到这么多


def act_deepen(b, u, act, ev, pct):
    """两边的斗都要多舀 N 格（写 side: opp 只加对面的）。一场最多加到 5 声，再加写「到头：加到头」。"""
    capped = False
    for s in ((1 - u.side,) if act.get("side") == "opp" else (0, 1)):
        want = b.need[s] + act["n"]
        b.need[s] = min(DEEPEN_TOP, want) if want > b.need[s] else b.need[s]
        capped |= want > DEEPEN_TOP
    b.note("加", u, "垫子", act["n"], how="加深", need0=b.need[0], need1=b.need[1])
    if capped:
        b.log.add(b.t, "到头", u.ref, b.cause, ch=b.chain, lv=b.layer, why="加到头")


def act_prop(b, u, act, ev, pct):
    b.lift[1 - u.side] = max(b.lift[1 - u.side], act["n"])
    b.note("加", u, "垫子", act["n"], how="撑着")


def act_seat(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "in"))
    if not who:
        return b.miss(u, "没有可选的物品")
    for x in who:
        x.seat = u.segs
        b.note("加", u, x.ref, 0, how="借座")
    return None


def act_pin(b, u, act, ev, pct):
    side = u.side if act.get("side", "own") == "own" else 1 - u.side
    for seg in SEG_MODE.get(act.get("seg", "here"), u.segs):
        b.pins[side][seg] = max(b.pins[side][seg], b.t + act["ticks"])
        b.note("加", u, f"{side}/{seg + 1}", act["ticks"], how="按住")


def act_fall_as(b, u, act, ev, pct):
    """跟形落：自己开口那段己方最重一堆是什么形状就落什么，空着落方。"""
    got = b.board.heaviest(u.side, u.segs, targets.SOLID)
    act_fall(b, u, {**act, "shape": got[1] if got else SQ}, ev, pct)


def act_weaken(b, u, act, ev, pct):
    who = targets.items(b, u, act.get("who", "front"))
    if not who:
        return b.miss(u, "正对面没有物品")
    for x in who:
        n = min(act["n"], 50 + x.pct)
        if n <= 0:
            b.miss(u, "已经轻到底了")
            continue
        x.pct -= n
        b.note("加", u, x.ref, -n, how="百分比")
    return None


# ---------- 物品三 ----------

def act_carry(b, u, act, ev, pct):
    """捎：己方某堆没钉的至多 N，原形状直接搬到自己开口最外那段，隔几段都一下到。不算落块。"""
    spec = act.get("pile", {})
    p = targets.pile(b, u, "ev" if spec == "ev" else {**spec, "side": "own"}, ev, loose=True)
    dst = u.segs[-1]
    if not p or p[0] != u.side or p[1] == dst:
        return b.miss(u, "没有能搬的块")
    n = min(amount(b, u, act, ev, pct), b.board.loose(*p))
    if n <= 0:
        return b.miss(u, "没有能搬的块")
    b.move(p, (p[0], dst, p[2]), n, "推", u)
    return None


def act_hand(b, u, act, ev, pct):
    """递：肚里攒的至多 N 递进别人肚里；写 pull 就从别人肚里收过来。肚里套着东西的一方收不了。"""
    who = targets.items(b, u, act.get("who", "out"))
    if not who:
        return b.miss(u, "没有可选的物品")
    cap, moved = amount(b, u, act, ev, pct), 0
    for x in who:
        src, dst = (x, u) if act.get("pull") else (u, x)
        if dst.inner is not None:
            b.miss(u, "装着物品，存不了")
            continue
        n = min(src.stash, cap)
        if n <= 0:
            continue
        src.stash -= n
        dst.stash += n
        moved += n
        b.note("攒", u, dst.ref, n, total=dst.stash, how="递", left=src.stash, **{"from": src.ref})
        b.stashed(dst, n, u)
    if not moved:
        b.miss(u, "没有存的东西")
    return None


def _puff_segs(b, u, act):
    seg = act.get("seg", "heavy")
    if seg == "heavy":
        p = targets.pile(b, u, {"side": "opp"})
        return (p[1],) if p else u.segs
    if seg in ("here", "front"):
        return u.segs
    return SEG_MODE[seg]


def act_puff(b, u, act, ev, pct):
    """吐气：肚里攒的全吐成气，顶在对面那段板底。算倒过。"""
    if u.stash <= 0:
        return b.miss(u, "没有存的东西")
    n, u.stash = u.stash, 0
    b.note("倒", u, u.ref, n, how="吐气")
    for seg, part in b.parts(n, _puff_segs(b, u, act)):
        b.put(u, 1 - u.side, seg, GS, part)
    u.dumped += 1
    b.out.append(Ev("dump", u.side, n, u, None, -1, u.side))
    return None


def act_lend(b, u, act, ev, pct):
    """放债：先往对面近段落一块方（不算落块），再往自己肚里攒 N。"""
    if u.inner is not None:
        return b.miss(u, "装着物品，存不了")
    n = amount(b, u, act, ev, pct)
    give = n * act.get("give", 50) // 100
    if give > 0:
        b.put(u, 1 - u.side, 0, SQ, give)
    u.stash += n
    b.note("攒", u, u.ref, n, total=u.stash, how="放债")
    b.stashed(u, n, u)
    return None


@nested("shake")
def act_shake(b, u, act, ev, pct):
    """抖：肚里套着东西的，让套着的那件现在做一遍接满时的动作，力道取写明的和平时套娃力道的小的。"""
    did = False
    for x in targets.items(b, u, act.get("who", "self")):
        if x.inner:
            power = min(amount(b, u, act, ev, 100), b.inner_power(x))
            was, b.borrowed = b.borrowed, True
            did |= b.do_full_of(x, x.inner, power * pct // 100)
            b.borrowed = was
    if not did:
        b.miss(u, "里面没有物品")


def act_tide(b, u, act, ev, pct):
    b.tide(act["n"], u)


ACTIONS = {
    "fall": act_fall, "glue_fall": act_glue_fall, "grow": act_grow, "gas": act_gas,
    "knock": act_knock, "push": act_push, "turn": act_turn, "nail": act_nail,
    "crack": act_crack, "gather": act_gather, "swap": act_swap, "prick": act_prick,
    "rollall": act_rollall,
    "stash": act_stash, "swallow": act_swallow, "dump": act_dump,
    "again": act_again, "boost_next": _boost("flat_next", "下一块"),
    "boost_all": _boost("flat_all", "每一块"), "speed": _boost("speed", "加快"),
    "tag": act_tag, "copy": act_copy,
    "pour": act_pour, "drain": act_drain,
    "goo": _mouth("糊"), "lid": _mouth("盖"), "open": _mouth("敞"), "wipe": act_wipe,
    "cut": act_cut, "rush": act_rush, "arm_up": _arm(True), "arm_down": _arm(False),
    "tide": act_tide,
    "roll_out": act_roll_out, "roll_clock": act_roll_clock, "stack_on": act_stack_on, "mortar": act_mortar,
    "fish": act_fish, "trait": act_trait, "gas_drift": act_gas_drift, "hurry": act_hurry, "deepen": act_deepen,
    "prop": act_prop, "seat": act_seat, "pin": act_pin, "fall_as": act_fall_as, "weaken": act_weaken,
    "carry": act_carry, "hand": act_hand, "puff": act_puff, "lend": act_lend, "shake": act_shake,
}
