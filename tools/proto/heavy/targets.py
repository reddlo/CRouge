"""挑目标：挑哪几件物品、挑哪一堆块（§11）。平手一律取靠外的。"""
from .rules import RD, SF, SHAPE_NAMES, SQ

SOLID = (SQ, RD, SF)
ITEM_EXT = {}                       # ext/ 里加的物品目标：名字 → fn(battle, u)


# ---------- 挑物品 ----------

def _alive_mouth(u):
    """有口、还在接雨的物品，才谈得上快慢和满不满。"""
    return u.c.cap > 0 and not u.done


def _by_full(units, cap):
    """马上要触发的：照现在的速度剩下时间最短的（第三轮审查 22）；平手取靠外。盖住、接不了雨的排最后，彼此比剩多少。"""
    pool = [u for u in units if _alive_mouth(u) and u.water < u.c.cap]
    if not pool:
        return []
    best = pool[0]
    for u in pool[1:]:
        if _not_later(u, best, cap):
            best = u
    return [best]


def _not_later(a, b, cap):
    ra, rb = a.c.cells * a.rate(cap), b.c.cells * b.rate(cap)
    la, lb = a.c.cap - a.water, b.c.cap - b.water
    if ra == 0 or rb == 0:
        return la <= lb if ra == rb else rb == 0
    return la * rb <= lb * ra


def _by_secs(units, count, slow=False):
    pool = [u for u in units if _alive_mouth(u)]
    pool.sort(key=lambda u: (-u.c.base_ticks if slow else u.c.base_ticks, -u.cell))
    return pool[:count]


def _lured(units, count):
    """带「招」的物品替同伴挨：对面点名挑物品的时候先点它，挑块堆不归它管（§11）。"""
    return [u for u in reversed(units) if "招" in u.tags and _alive_mouth(u)][:count]


def items(battle, u, name):
    """按名字挑物品，返回列表，可能是空的。"""
    mine, theirs = battle.units[u.side], battle.units[1 - u.side]
    if name.startswith("opp_"):                # 小声的：对面挑最快、最满、最靠外的时跳过
        theirs = [x for x in theirs if not x.quiet]
    if name == "self":
        return [u]
    if name == "out":
        return ([u.nb_out] if u.nb_out else []) + u.nb_out_x
    if name == "in":
        return ([u.nb_in] if u.nb_in else []) + u.nb_in_x
    if name == "sides":
        return [x for x in (u.nb_in, u.nb_out) if x] + u.nb_in_x + u.nb_out_x
    if name == "outs":
        return [x for x in mine if x.cell > u.cell]
    if name == "outs3":
        return [x for x in mine if x.cell > u.cell and _alive_mouth(x)][:3]
    if name == "ins":
        return [x for x in mine if x.cell < u.cell]
    if name == "fullest":
        return _by_full([x for x in mine if x is not u], battle.rules.rate_cap)
    if name == "slowest":
        return _by_secs([x for x in mine if x is not u], 1, slow=True)
    if name == "front":
        lure = _lured(theirs, 1)
        return lure or ([u.front] if u.front else [])
    if name.startswith("opp_fast"):
        count = int(name[8:])
        lure = _lured(theirs, count)
        rest = [x for x in _by_secs(theirs, count + len(lure)) if x not in lure]
        return (lure + rest)[:count]
    if name == "opp_full":
        return _lured(theirs, 1) or _by_full(theirs, battle.rules.rate_cap)
    if name == "opp_outer":
        return _lured(theirs, 1) or theirs[-1:]
    if name in ITEM_EXT:
        return ITEM_EXT[name](battle, u)
    raise ValueError(f"不认识的物品目标：{name}")


# ---------- 挑块堆 ----------

SEG_SETS = {"near": (0,), "mid": (1,), "tip": (2,), "away": (1, 2), "any": (0, 1, 2)}


def pile(battle, u, spec, ev=None, loose=False):
    """按描述挑一堆，返回 (边, 段, 形状) 或 None。

    spec: side 为 own / opp / ev；seg 为 here / near / mid / tip / away（中段和梢段）/ any；
          shape 为 any 或某个形状；pick 为 heavy / light。
    """
    if spec == "ev":
        return ev.pile if ev else None
    own = spec.get("side", "opp") == "own"
    side = u.side if own else 1 - u.side
    seg_name = spec.get("seg", "any")
    segs = u.segs if seg_name == "here" else SEG_SETS[seg_name]
    shape = spec.get("shape", "any")
    shapes = SOLID if shape == "any" else (SHAPE_NAMES.index(shape),)
    light = spec.get("pick") == "light"
    got = battle.board.heaviest(side, segs, shapes, light, loose)
    return (side, *got) if got else None

