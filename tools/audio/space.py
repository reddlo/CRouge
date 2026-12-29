"""木框下的反射和水边的空气。使用同一组自制材料，让休止处听得见余韵。"""
import numpy as np
from scipy.signal import oaconvolve

from foley import RATE, Foley, band, fold, rng_for, time


def rms(x):
    return float(np.sqrt(np.mean(x*x)))


def room_tail(x, loop=False):
    """两条不同的扩散尾音。循环曲在卷积前接上自己的末拍。"""
    t = time(1.1)
    for side in range(2):
        rng = rng_for("wooden-room", side)
        h = rng.normal(size=t.size)
        h = band(h, 155, 4900) * np.exp(-t/.124) + band(h, 110, 1100) * .48 * np.exp(-t/.19)
        h *= 1 - np.exp(-t/.032)
        h[:round(.016*RATE)] = 0
        h *= .092 / np.linalg.norm(h)
        source = x[:, side]
        if loop:
            source = np.concatenate([source[-len(h):], source])
        tail = oaconvolve(source, h.astype('float32'))
        start = len(h) if loop else 0
        x[:, side] += tail[start:start+len(x)]
    return x


def shoreline(seconds=36):
    """水边一圈。很慢的风、浪沿和远处木榫。留三秒给最后一团浪越过接缝。"""
    result = []
    for side in range(2):
        a = Foley(seconds+3, rng_for("jetty", side))
        t = time(seconds+3)
        air = a.noise(seconds+3, 118, 890) + .38*a.noise(seconds+3, 730, 3700)
        a.y += air * (.47 + .12*np.sin(.71*t+side) + .07*np.cos(1.74*t))
        at = .1
        while at < seconds+1.6:
            a.water(at, a.u(1.5,2.8), a.u(.11,.23), a.u(218,350), -.55, 34)
            at += a.u(1.07,2.4)
        for at in np.arange(1.3+3*side, seconds, 8.7):
            a.strain(at, a.u(.27,.46), a.u(68,98), .065, .14)
            a.hit(at+.18, a.u(135,208), .048, .068, hard=.1)
        result.append(fold(a.y, seconds))
    left, right = result
    return np.column_stack((left+.40*right,right+.40*left)).astype("float32")


def breath(key, roots, bar_sec):
    """从真实低音管气柱中取音。每半小节换气，音尾在下一口气下面。"""
    from instruments import pitched

    rng = rng_for("breath/"+key)
    length = round(RATE * len(roots)*bar_sec)
    y = np.zeros((length,2), dtype="float32")
    half = round(bar_sec * RATE / 2)
    overlap = round(.33*RATE)
    for i in range(len(roots)*2):
        note = roots[i//2]
        # 手拍层只留刷过木面的底。其他层有各自声部，避免合层时同相叠响。
        if note is None:
            src = band(rng.normal(size=half+overlap), 120, 710)
        else:
            a = pitched("air",note)
            j = int(rng.uniform(.12*RATE, len(a)-half-overlap))
            src = band(a[j:j+half+overlap], 64, 570)
        src *= rng.uniform(.84,1.08)/rms(src)
        ramp = np.linspace(0,np.pi/2,overlap)
        src[:overlap] *= np.sin(ramp)
        src[-overlap:] *= np.cos(ramp)
        pan = rng.uniform(-.22,.22)
        voice = src[:,None]*np.array([1-pan,1+pan])
        start = half*i
        n = min(len(voice),length-start)
        y[start:start+n] += voice[:n]
        if n<len(voice):
            y[:len(voice)-n] += voice[n:]
    return y

