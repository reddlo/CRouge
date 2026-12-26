"""物品一第二轮要的新零件（说明在 data/parts/req-items1.json）。

  glue_fall  落块，对面此刻每有一件被糊着或盖着，这块再加 k（k_share 算出来的 k10 ÷ 10）。
             其余和 fall 一样：吃加值、按 shape 计价、算一次「落块」。
"""
from heavy import actions as A


def _stuck(b, u):
    return sum(1 for x in b.units[1 - u.side] if x.goo_until or x.lid_until)


def act_glue_fall(b, u, act, ev, pct):
    n = act["n"] + act.get("k10", 0) * _stuck(b, u) // 10
    A.act_fall(b, u, {**act, "n": n}, ev, pct)


ACTIONS = {"glue_fall": act_glue_fall}
WEIGHT_KEYS = {"glue_fall": "fall_sf"}
