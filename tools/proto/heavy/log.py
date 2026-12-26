"""事件日志（§18）。画面、战后页、另一份实现的核对，都只读它。

一条事件是一个字典，字段固定：
  i  序号，从 0 起，连续
  t  第几拍
  k  种类（KINDS 里的一个）
  s  谁做的：物品写「边:最里一格」，例如 0:4；不是物品就写 板 / 水面 / 垫子 / 钱
  c  因为哪一条事件（序号），没有就是 -1
  o  对谁：物品同上；块堆写「边/段/形状」，例如 1/3/圆；没有就是空串
  n  多少（整数），没有就是 0
  ch 第几条连锁，lv 第几层；不在连锁里都是 0
  d  做完这一下以后的压力差（我减对面）；只有动了板子的事件才有
  x  其他字段，字典，按种类不同，见细则的表
"""

KINDS = (
    "开场", "水", "响", "应", "落", "移", "减", "变", "钉", "挡", "粘",
    "灌", "溢", "白流", "抽", "口", "揭", "加", "攒", "吞", "倒", "臂", "潮", "涨",
    "姿态", "沾", "离", "声", "断", "抢", "崩", "没成", "到头", "压", "完",
)


class NoLog:
    """跑大量对局时用的空日志，什么都不记。"""
    on = False
    events = ()

    def add(self, *_args, **_kw):
        return -1


class EventLog:
    on = True

    def __init__(self):
        self.events = []

    def add(self, t, k, s="板", c=-1, o="", n=0, ch=0, lv=0, d=None, **x):
        i = len(self.events)
        ev = {"i": i, "t": t, "k": k, "s": s, "c": c, "o": o, "n": n, "ch": ch, "lv": lv}
        if d is not None:
            ev["d"] = d
        if x:
            ev["x"] = x
        self.events.append(ev)
        return i


def item_ref(side, cell):
    return f"{side}:{cell}"


def pile_ref(side, seg, shape_name):
    """段对外一律写 1、2、3。"""
    return f"{side}/{seg + 1}/{shape_name}"


def canon_line(ev):
    """一条事件的规范文本。两份实现逐行比较这个。"""
    x = ev.get("x") or {}
    extra = " ".join(f"{key}={x[key]}" for key in sorted(x))
    d = ev.get("d")
    return (f"{ev['i']}|{ev['t']}|{ev['k']}|{ev['s']}|{ev['c']}|{ev['o']}|{ev['n']}"
            f"|{ev['ch']}|{ev['lv']}|{'' if d is None else d}|{extra}")


def canon_text(events):
    return "\n".join(canon_line(ev) for ev in events) + "\n"
