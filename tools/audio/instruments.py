"""单音采样器和木桶打击乐。所有旋律、节奏与力度在 score.py 编排。"""
from functools import lru_cache

import numpy as np
from scipy.signal import resample_poly

from foley import RATE, Foley, band, edges, rng_for, scaled
from grain import knock, sample, slice_at
from space import room_tail

VSCO = "https://github.com/sgossner/VSCO-2-CE/blob/52ceb8232052f43e60090dbdccc6eff7d0252ac2/"
PREFIX = {
    "reed": "Woodwinds/Bassoon/stac/PSBassoon_",
    "air": "Woodwinds/Bassoon/sus/PSBassoon_",
    "bass": "Strings/Solo Contrabass/Pizz/BKCtbss_Pizz_",
    "pluck": "Strings/Viola Section/pizz/ViolaEns_pizz_",
}
# 库里的 C3 为中央 C。记录实测音高，保留发音初期的偏移。
BANK = {
    "reed": [(38, "D1_v2_rr1"), (41, "F1_v1_rr2"), (45, "A1_v1_rr1"),
             (48, "C2_v2_rr2"), (52, "E2_v1_rr1"), (55, "G2_v2_rr2"),
             (57, "A2_v1_rr1"), (60, "C3_v2_rr1")],
    "air": [(41, "F1_v1_1"), (45, "A1_v1_1"), (48, "C2_v1_1"), (55, "G2_v1_1")],
    "bass": [(30.85, "G0_v1_rr1"), (38.08, "D1_v1_rr1"),
             (45.27, "A1_v1_rr2"), (52, "E2_v1_rr1")],
    "pluck": [(48, "C2_v1_rr1"), (55, "G2_v1_rr2"), (62.10, "D3_v1_rr1"), (65, "F3_v1_rr2")],
}
POS = {"bass": -.09, "reed": -.18, "air": -.18, "pluck": .33,
       "bucket": -.31, "rim": .36, "clap": .18, "heel": -.03, "bean": .42,
       "brush": -.24, "hinge": .19, "cloth": -.4}
TRIM = {"bass": 1.32, "reed": .81, "air": .67, "pluck": .98,
        "bucket": .83, "rim": .67, "clap": .59, "heel": .94, "bean": .46,
        "brush": .52, "hinge": .61, "cloth": .65}


def local(kind: str, name: str) -> str:
    return kind + "-" + name.split("_")[0]


@lru_cache
def pitched(kind: str, pitch: int) -> np.ndarray:
    root, name = min(BANK[kind], key=lambda v: abs(v[0] - pitch))
    x = sample(local(kind, name))
    speed = 2 ** ((pitch - root) / 12)
    y = resample_poly(x, 1000, int(round(1000 * speed)))
    # 低音提琴最底音有房间隆隆声，保留基频，削掉它下面一截。
    low = 34 if kind == "bass" else 58
    return scaled(band(y, low, 11100)).astype(np.float32)


@lru_cache
def drum(kind: str, take: int) -> np.ndarray:
    a = Foley(.48, rng_for(kind + "-music", take))
    if kind == "clap":
        clap = slice_at(213919, .005, .20, a.u(.66, .96), .001)
        return band(clap, 136, a.u(3650, 6780))
    if kind == "hinge":
        return slice_at(506662, .01, .48, a.u(.7, .93), .021)
    if kind == "rim":
        return knock(take, a.u(.7, 1.03))
    if kind == "bucket":
        a.hit(.004, a.u(147, 154), .94, .069, "pot", .3, .18)
        a.hit(.005, 89, .44, .045, "skin", .12, .17)
        a.bubble(.033, 277, .12)
    elif kind == "heel":
        a.hit(.004, 83, 1., .067, "oak", .18, .12)
        a.rub(.011, .052, 137, 911, .21)
    elif kind == "bean":
        a.rip(.004, a.u(.033, .065), 1303, .73, 6)
    elif kind == "brush":
        a.rub(.003, a.u(.112, .173), 490, 3900, .62, .4, .56, .85)
    elif kind == "cloth":
        a.hit(.005, 166, 1., .019, "skin", .17)
        a.rub(.004, .058, 160, 839, .51)
    else:
        raise KeyError(kind)
    return scaled(a.y)


class Band:
    """一份分轨演奏。每小节 16 格，换气、松拍、空间反射都在这里做。"""
    def __init__(self, key: str, bars: int, bar_time: float, swing: float, *, loop: bool = False):
        self.loop = loop
        self.bar_time = bar_time
        self.swing = swing
        self.grid = bar_time / 16
        self.rng = rng_for("play/" + key)
        self.u = self.rng.uniform
        self.y = np.zeros((round(RATE * bar_time * bars), 2), dtype="float32")
        self.last = {}
        self.count = 0

    def add(self, bar: int, step: float, kind: str, pitch: int, vel: float, span: float) -> None:
        if vel <= 0:
            return
        if kind in BANK:
            src = pitched(kind, pitch)
        else:
            take = (self.last.get(kind, 0) + int(self.rng.integers(1, 4))) % 4
            self.last[kind] = take
            src = drum(kind, take)
        swing = self.swing if int(step) % 2 else 0
        air = kind in {"reed", "air"}
        lead = -.022 if air else 0
        pos = bar * self.bar_time + (step + swing) * self.grid + .065 + self.u(-.016, .017) + lead
        start = round(RATE * pos)
        # 谱面标的是松手时刻。弦松开后还在振，木头直接用完整采样。
        held = round(span*self.grid*RATE)
        decay = {"air":.124, "reed":.072, "pluck":.23, "bass":.16}.get(kind)
        x = src.copy()
        if decay is not None and held < len(x):
            x[held:] *= np.exp(-np.arange(len(x)-held)/(RATE*decay))
        x = edges(x, .006 if air else .0013, min(.08,len(x)/RATE*.22))
        # 即使缩成短句，簧片起音也留出气口。不同乐器的近距离感靠声像小幅错开。
        level = vel * self.u(.93, 1.05) * TRIM[kind]
        pan = POS[kind] + self.u(-.042, .042)
        gains = np.sqrt(np.array([1 - pan, 1 + pan]) / 2)
        stereo = x[:,None] * (level*gains)
        n = min(len(x), len(self.y)-start)
        self.y[start:start+n] += stereo[:n]
        if self.loop and n < len(x):
            self.y[:len(x)-n] += stereo[n:]
        self.count += 1

    def line(self, bar: int, kind: str, root: int, notes: list, gain: float = 1.) -> None:
        for step, delta, span, vel in notes:
            self.add(bar, step, kind, root + delta, gain * vel, span)

    def beat(self, bar: int, kind: str, pattern: str, gain: float = 1.) -> None:
        # 句点留空，数字 1 至 9 指力度。允许同小节各乐器错位。
        assert len(pattern) == 16, (kind, pattern)
        for i, symbol in enumerate(pattern):
            if symbol != ".":
                self.add(bar, i, kind, 0, gain * int(symbol) / 9, 4)

    def mix(self) -> np.ndarray:
        # 近处是桶壁，稍远处是木框。两处都把最后一拍的余响接回下一圈。
        y = self.y
        for ms, level in [(9, .087), (21, -.061), (38, .052), (69, .039), (98, -.027), (136, .017)]:
            lag = 48 * ms
            if self.loop:
                y += level * np.roll(y[:,::-1], lag, axis=0)
            else:
                y[lag:] += level * y[:-lag, ::-1]
        room_tail(y, self.loop)
        return y if self.loop else edges(y, .015, .095)
