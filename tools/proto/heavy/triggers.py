"""触发和条件：一件物品的「口」（§12）。

TRIGGERS：名字 → (听哪一类事, 是不是说我)。
CONDITIONS：名字 → 现在满不满足。
"""

def _is_in(u, x):
    return x is not None and (x is u.nb_in or x in u.nb_in_x)


def _is_out(u, x):
    return x is not None and (x is u.nb_out or x in u.nb_out_x)


TRIGGERS = {
    "start": ("start", lambda u, e: True),
    "tick2": ("tick2", lambda u, e: True),
    "in_fall": ("fall", lambda u, e: not e.unit.mute and _is_in(u, e.unit)),
    "out_fall": ("fall", lambda u, e: not e.unit.mute and _is_out(u, e.unit)),
    "side_fall": ("fall", lambda u, e: not e.unit.mute and (_is_in(u, e.unit) or _is_out(u, e.unit))),
    "front_fall": ("fall", lambda u, e: e.unit is u.front and not e.unit.mute),
    "wet": ("wet", lambda u, e: e.unit is u),
    "spill": ("spill", lambda u, e: e.unit is u),
    "spill_own": ("spill", lambda u, e: e.side == u.side),
    "waste_own": ("waste", lambda u, e: e.side == u.side),
    "roll_own": ("roll", lambda u, e: e.side == u.side),
    "roll_opp": ("roll", lambda u, e: e.side != u.side),
    "cross_in": ("cross", lambda u, e: e.side == u.side),
    "cross_out": ("cross", lambda u, e: e.side != u.side),
    "sink_own": ("sink", lambda u, e: e.side == u.side),
    "sink_opp": ("sink", lambda u, e: e.side != u.side),
    "sink_any": ("sink", lambda u, e: True),
    "hit_own": ("hit", lambda u, e: e.side == u.side),
    "turn_own": ("turn", lambda u, e: e.side == u.side),
    "low": ("tilt", lambda u, e: e.n == (1 if u.side == 0 else -1)),
    "high": ("tilt", lambda u, e: e.n == (-1 if u.side == 0 else 1)),
    "flat": ("tilt", lambda u, e: e.n == 0),
    "call_me": ("call", lambda u, e: e.side == u.side),
    "call_opp": ("call", lambda u, e: e.side != u.side),
    "gooed": ("goo", lambda u, e: e.unit is u),
    "unlid": ("unlid", lambda u, e: e.unit is u),
    "unlid_out": ("unlid", lambda u, e: _is_out(u, e.unit)),
    "unlid_side": ("unlid", lambda u, e: _is_in(u, e.unit) or _is_out(u, e.unit)),
    "pop_own": ("pop", lambda u, e: e.side == u.side),
    "pop_opp": ("pop", lambda u, e: e.side != u.side),
    "rise": ("rise", lambda u, e: True),
    "block": ("block", lambda u, e: e.unit is u),
    "dump_own": ("dump", lambda u, e: e.side == u.side),
    "stash_side": ("stash", lambda u, e: _is_in(u, e.unit) or _is_out(u, e.unit)),
    "in_ring": ("ring", lambda u, e: _is_in(u, e.unit)),
    "goo_any": ("goo", lambda u, e: True),
    "unlid_own": ("unlid", lambda u, e: e.side == u.side),
    "seg_fall": ("fall", lambda u, e: e.side == u.side and any(s in u.segs for s in e.segs)),
    "break_me": ("break", lambda u, e: e.side == u.side),
    "break_opp": ("break", lambda u, e: e.side != u.side),
}

CONDITIONS = {
    "low": lambda b, u, e: b.posture_of(u.side) > 0,
    "high": lambda b, u, e: b.posture_of(u.side) < 0,
    "flat": lambda b, u, e: b.posture == 0,
    "not_low": lambda b, u, e: b.posture_of(u.side) <= 0,
    "out_empty": lambda b, u, e: u.out_empty,
    "belly_empty": lambda b, u, e: not u.inner and not u.stash,
    "has_stash": lambda b, u, e: u.stash > 0,
    "dumped": lambda b, u, e: u.dumped > 0,
    "water_half": lambda b, u, e: b.rise * 2 >= b.rules.rise_n,
    "before_rise": lambda b, u, e: b.rise == 0,
    "ev_opp": lambda b, u, e: bool(e) and e.pile is not None and e.pile[0] != u.side,
    "ev_own": lambda b, u, e: bool(e) and e.pile is not None and e.pile[0] == u.side,
    "ev_round": lambda b, u, e: bool(e) and e.pile is not None and e.pile[2] == 1,
    "seg_tip": lambda b, u, e: u.segs[-1] == 2,
    "opp_heavier": lambda b, u, e: b.board.pressures()[1 - u.side] > b.board.pressures()[u.side],   # 看实时压力
    "front_stuck": lambda b, u, e: u.front is not None and bool(u.front.goo_until or u.front.lid_until),
    "tall": lambda b, u, e: _tall(b, u),
    "front_light": lambda b, u, e: u.front is not None and u.front.c.cap > 0 and u.front.water * 2 < u.front.c.cap,
    "counting_me": lambda b, u, e: b.touching == u.side and b.called > 0,
    "counting_opp": lambda b, u, e: b.touching == 1 - u.side and b.called > 0,
    "belly_item": lambda b, u, e: u.inner is not None,
    "water_full": lambda b, u, e: u.c.cap > 0 and u.water >= u.c.cap,
    "front_empty": lambda b, u, e: u.front is None,
}


def _tall(b, u):
    """己方方圆软里最重一堆至少是当天离水值的一半。"""
    got = b.board.heaviest(u.side, (0, 1, 2), (0, 1, 2))
    return bool(got) and b.board.w[u.side][got[0]][got[1]] * 2 >= b.line
