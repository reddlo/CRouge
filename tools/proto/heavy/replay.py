"""只读事件日志，把一场重新摆出来。

两个用处：证明日志够用（画面和战后页不需要偷看引擎）；给战后页的「竖着切一刀」提供每堆的分层。
"""
from collections import defaultdict

from .rules import RULES, SHAPE_NAMES


class Replay:
    """按顺序喂事件。piles 的键是「边/段/形状」，值是从下到上的层：[[谁落的, 分量], …]。"""

    def __init__(self, arms=None, rules=RULES):
        self.rules = rules
        self.arms = arms or [list(rules.arms), list(rules.arms)]
        self.piles = defaultdict(list)
        self.nail = defaultdict(int)
        self.water = {}                 # 物品 -> (水位, 雨已算到第几拍, 每格每拍几滴, 肚量)
        self.cells = {}
        self.lever = {}
        self.mouth = defaultdict(dict)  # 物品 -> {状态: 到第几拍}
        self.t = 0
        self.posture = 0
        self.line = None
        self.count = (-1, 0)
        self.winner = None

    # ---------- 分层 ----------

    def _take(self, pile, n):
        """从最上面拿走 n，返回拿走的那几层（从下到上）。"""
        layers, out = self.piles[pile], []
        while n > 0:
            who, have = layers[-1]
            got = min(have, n)
            out.append([who, got])
            n -= got
            if got == have:
                layers.pop()
            else:
                layers[-1][1] -= got
        self.nail[pile] = min(self.nail[pile], self.weight(pile))
        return out[::-1]

    def _put(self, pile, layers):
        for who, n in layers:
            top = self.piles[pile]
            if top and top[-1][0] == who:
                top[-1][1] += n
            else:
                top.append([who, n])

    def weight(self, pile):
        return sum(n for _, n in self.piles[pile])

    # ---------- 事件 ----------

    def feed(self, ev):
        self.t = ev["t"]
        k, x = ev["k"], ev.get("x", {})
        if k == "开场":
            self.cells[ev["s"]] = x["cells"]
        elif k == "水":
            self.water[ev["s"]] = (ev["n"], x["since"], x["rate"], x["cap"])
        elif k in ("灌", "溢"):
            pass                                       # 水位由紧跟着的「水」给出
        elif k == "落":
            self._put(ev["o"], [[ev["s"], ev["n"]]])
            self.nail[ev["o"]] += x.get("nail", 0)
        elif k == "移":
            self._put(x["to"], self._take(ev["o"], ev["n"]))
        elif k == "减":
            self._take(ev["o"], ev["n"])
        elif k == "变":
            side, seg, _ = ev["o"].split("/")
            self._put(f"{side}/{seg}/{x['to']}", self._take(ev["o"], ev["n"]))
        elif k == "钉":
            self.nail[ev["o"]] += ev["n"]
        elif k == "臂":
            self.lever[(ev["o"], x["up"])] = ev["n"]
        elif k == "口":
            self.mouth[ev["o"]][x["how"]] = x["until"]
        elif k == "揭":
            self.mouth[ev["o"]].pop(x["was"], None)
        elif k == "姿态":
            self.posture = ev["n"]
        elif k == "涨":
            self.line = x["line"]
        elif k == "声":
            self.count = (int(ev["o"]), ev["n"])
        elif k == "离":
            self.count = (-1, 0)
        elif k == "完":
            self.winner = ev["n"]

    def net(self, side, seg):
        a, b, c, gas = (self.weight(f"{side}/{seg}/{s}") for s in SHAPE_NAMES)
        return max(0, a + b + c - gas)

    def pressure(self, side):
        total = 0
        for seg in (1, 2, 3):
            net = self.net(side, seg)
            total += net * self.arms[side][seg - 1]
            total += min(net, self.lever.get((f"{side}/{seg}", 1), 0))
            total -= min(net, self.lever.get((f"{side}/{seg}", 0), 0))
        return total

    def water_at(self, ref, t):
        """第 t 拍末的水位。两笔「水」之间按匀速推。"""
        n, since, rate, cap = self.water[ref]
        return min(cap, n + self.cells[ref] * rate * max(0, t - since))


def check(events, arms=None):
    """边放边核对：每条带 d 的事件、每条「压」都要和重新摆出来的板子对得上。返回错误清单。"""
    rp, bad = Replay(arms), []
    for ev in events:
        rp.feed(ev)
        if "d" in ev and ev["d"] != rp.pressure(0) - rp.pressure(1):
            bad.append((ev["i"], "压力差", ev["d"], rp.pressure(0) - rp.pressure(1)))
        if ev["k"] == "压":
            got = (rp.pressure(0), rp.pressure(1))
            if got != (ev["x"]["me"], ev["x"]["foe"]):
                bad.append((ev["i"], "压", (ev["x"]["me"], ev["x"]["foe"]), got))
        if ev["k"] == "响" and rp.water_at(ev["s"], ev["t"]) != rp.water[ev["s"]][3]:
            bad.append((ev["i"], "没满就响", rp.water_at(ev["s"], ev["t"]), rp.water[ev["s"]][3]))
    return bad
