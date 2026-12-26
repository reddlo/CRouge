"""用受激振动、粘滑摩擦和水泡群造拟音。时间单位秒，振幅为线性值。"""
import zlib

import numpy as np
from scipy import signal

RATE = 48000
TAU = 2 * np.pi


def rng_for(key: str, take: int = 1) -> np.random.Generator:
    return np.random.default_rng(zlib.crc32(f"heavy-end/{key}/{take}".encode()))


def time(seconds: float) -> np.ndarray:
    return np.arange(round(seconds * RATE)) / RATE


def scaled(x: np.ndarray, target: float = 1.0) -> np.ndarray:
    return x * (target / max(np.max(np.abs(x)), 1e-10))


def band(x: np.ndarray, low: float, high: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, [low, high], "bandpass", fs=RATE, output="sos")
    return signal.sosfilt(sos, x, axis=0)


def env(t: np.ndarray, attack: float, decay: float) -> np.ndarray:
    return -np.expm1(-t / attack) * np.exp(-t / decay)


def put(dst: np.ndarray, src: np.ndarray, at: float, level: float = 1.0) -> None:
    i = round(RATE * at)
    n = min(len(dst) - i, len(src))
    if n > 0:
        dst[i:i + n] += level * src[:n]


def edges(x: np.ndarray, attack: float, release: float) -> np.ndarray:
    for frames, y in [(round(attack * RATE), x), (round(release * RATE), x[::-1])]:
        ramp = np.sin(np.linspace(0, np.pi / 2, min(frames, len(y)))) ** 2
        y[:len(ramp)] *= ramp if x.ndim == 1 else ramp[:, None]
    return x


def fold(x: np.ndarray, seconds: float) -> np.ndarray:
    """将多造的一截叠回开头，接缝处保留同一条连续的波形。"""
    n = round(RATE * seconds)
    m = len(x) - n
    a = np.linspace(0, np.pi / 2, m)
    if x.ndim == 2:
        a = a[:, None]
    x[:m] = np.cos(a) * x[n:] + np.sin(a) * x[:m]
    return x[:n]


def room(x: np.ndarray, amount: float, rng: np.random.Generator) -> np.ndarray:
    """板底和水面各回一次近声，剩下的反射落在一尺以内的木框里。"""
    t = time(.127)
    h = band(rng.normal(size=len(t)), 240, 4200) * env(t, .018, .018)
    h = h / np.linalg.norm(h)
    h[[173, 291, 517, 692, 1029]] += [.76, -.59, .41, -.33, .16]
    return x + signal.oaconvolve(x, h)[:len(x)] * amount


# 各种空腔和板条的非等比分音，频率比、激励强度、衰减时间比。
MODES = {
    "oak": [(1, 1, .82), (2.31, .72, 1), (3.77, .45, .58), (6.14, .31, .34),
            (8.83, .15, .25), (12.4, .19, .14), (17.3, .12, .10)],
    "pot": [(1, 1, .82), (1.46, .64, .94), (2.73, .48, .71), (4.14, .50, .69),
            (5.76, .38, .27), (7.83, .16, .44), (11.3, .18, .31)],
    "iron": [(1, .70, .82), (1.07, .39, .91), (2.84, 1, 1), (4.97, .44, .53),
             (5.22, .18, .32), (7.67, .31, .41), (10.83, .22, .22)],
    "skin": [(1, 1, 1), (1.59, .46, .60), (2.14, .34, .41), (2.32, .21, .37),
             (3.57, .18, .32), (4.61, .12, .28)],
}


def modes(rng: np.random.Generator, freq: float, decay: float,
          kind: str = "oak", bend: float = 0.) -> np.ndarray:
    t = time(min(1.6, decay * 6.5))
    y = np.zeros_like(t)
    for ratio, amp, damp in MODES[kind]:
        f = freq * ratio * rng.uniform(.984, 1.017)
        if f > 17000:
            continue
        phase = TAU * f * (t + bend * .016 * (1 - np.exp(-t / .016)))
        phase += rng.uniform(-.45, .45)
        y += amp * rng.uniform(.72, 1.18) * np.sin(phase) * np.exp(-t / (decay * damp))
    return scaled(y)


class Foley:
    def __init__(self, seconds: float, rng: np.random.Generator):
        self.y = np.zeros(round(seconds * RATE))
        self.rng = rng
        self.u = rng.uniform
        self.detune = self.u(.963, 1.037)

    def noise(self, seconds: float, low: float, high: float) -> np.ndarray:
        x = self.rng.normal(size=round(RATE * seconds))
        return scaled(band(x, low, high))

    def hit(self, at: float, f: float, level: float = 1., decay: float = .046,
            kind: str = "oak", hard: float = .6, bend: float = .035) -> None:
        resonator = modes(self.rng, f * self.detune, decay, kind, bend)
        length = .011 + (1 - hard) * .016
        t = time(length)
        contact = self.noise(length, 110, 950 + 9400 * hard)
        contact *= env(t, .00018, .0015 + (1 - hard) * .0035)
        contact[7] += .35 + hard
        # 两块接触面各有小毛刺，撞击激起同一块木头的一组模态。
        v = scaled(signal.fftconvolve(contact, resonator))
        v[:len(contact)] += scaled(contact, .18 + hard * .44)
        v[:len(t)] += .32 * np.sin(TAU * f * .49 * t) * env(t, .001, .005)
        put(self.y, v, at, level)

    def rub(self, at: float, duration: float, low: float, high: float, level: float,
            attack: float = .05, decay: float = .45, grit: float = .55) -> None:
        t = time(duration)
        z = self.noise(duration, low, high)
        knots = np.linspace(0, duration, max(5, int(duration * 145)))
        grain = np.interp(t, knots, self.u(.04, 1., len(knots)) ** 1.8)
        z *= (1. - grit + grit * grain) * env(t, duration * attack, duration * decay)
        put(self.y, scaled(edges(z, .001, duration * .13)), at, level)

    def rip(self, at: float, duration: float, f: float, level: float,
            cuts: int = 19, toward: float = 1.) -> None:
        """由越来越密或越来越疏的断丝组成，绳、木刺、胶用不同的腔。"""
        for i in range(cuts):
            p = (i + self.u(0, .75)) / cuts
            offset = duration * p ** toward
            self.hit(at + offset, f * self.u(.74, 1.58), level * self.u(.22, 1.) * (1.1 - p / 2),
                     self.u(.002, .009), hard=self.u(.5, .96))

    def bubble(self, at: float, f: float, level: float, slant: float = .22) -> None:
        d = min(.032, self.u(3.8, 10.) / f)
        t = time(d * 5)
        phase = TAU * f * (t + slant * t * t / (4 * d))
        chirp = np.sin(phase) * env(t, min(.00068, d * .25), d)
        put(self.y, scaled(chirp), at, level)

    def water(self, at: float, duration: float, level: float, f: float = 500.,
              direction: float = 0., density: int = 180) -> None:
        """湍流、浪沿和大小水泡。每团有自己的密度和共振频率。"""
        n = max(6, int(duration * density))
        self.rub(at, duration, 110, min(9900, f * 6), level * .69, .12, .72, .8)
        self.rub(at + .007, duration * .88, 1250, 11800, level * .32, .17, .37, .72)
        for i in range(n):
            p = self.u(.002, .98)
            base = f * 2 ** (direction * (p - .5))
            freq = np.clip(base * np.exp(self.rng.normal(.5, .85)), 115, 7850)
            amp = level * self.u(.09, .50) * (1 - p ** 2) * min(1., (850 / freq) ** .5)
            self.bubble(at + p * duration, freq, amp, self.u(-.09, .47))

    def slurp(self, at: float, duration: float, level: float, f: float = 320.) -> None:
        self.water(at, duration, level * .72, f, 1.25)
        for p, ratio in [(.08, 1.), (.27, .74), (.48, 1.31), (.63, 1.69)]:
            self.bubble(at + p * duration, f * ratio * self.u(.85, 1.13), level * .53, .50)

    def wheel(self, at: float, length: float, level: float, f: float, slowing: bool) -> None:
        self.rub(at, length, 80, 1250, level * .30, .12, .84, .86)
        for i in range(16):
            p = (i + self.u(0., .39)) / 16
            x = p ** 1.45 if slowing else 1 - (1 - p) ** 1.6
            amp = .26 + .5 * np.cos(2.7 * np.pi * p) ** 2
            amp *= 1. - .7 * x if slowing else .3 + .75 * x
            self.hit(at + x * length, f * self.u(.89, 1.14), level * amp, .017, hard=.28)

    def strain(self, at: float, length: float, f: float, level: float, tension: float) -> None:
        """滑动时榫头一粘一放，过木节会顿住。让每个齿冲击同一块板。"""
        t = time(length)
        knots = np.linspace(0., length, max(6, int(length * 37)))
        rate = np.interp(t, knots, self.u(.80, 1.19, len(knots))) * f
        rate *= .58 + .68 * np.sin(np.pi * t / length) + .14 * t / length
        phase = np.cumsum(rate / RATE)
        clicks = np.flatnonzero(np.diff(np.floor(phase)) > 0)
        d = np.zeros_like(t)
        d[clicks] = self.u(.23, 1., len(clicks))
        d += self.rng.normal(0, .019 + .009 * tension, len(t))
        impulse = modes(self.rng, f * 1.54, .026, "oak")
        r = signal.oaconvolve(d, impulse)[:len(t)]
        grain = np.interp(t, knots, self.u(.05, .91, len(knots)))
        v = scaled(r) * .81 + scaled(band(d, 350, 2600 + tension * 3000)) * .36
        v *= grain * (np.sin(np.pi * t / length) ** .48)
        put(self.y, scaled(v), at, level)

    def air(self, at: float, length: float, level: float, inhale: bool) -> None:
        t = time(length)
        knot = t / length if inhale else 1 - t / length
        wind = self.noise(length, 290, 900) * (1 - knot)
        wind += self.noise(length, 820, 2100) * np.sin(np.pi * knot)
        wind += self.noise(length, 2100, 7100) * knot ** 2 * .76
        wind *= np.sin(np.pi * knot ** 2.8) ** .56
        put(self.y, scaled(wind), at, level)
