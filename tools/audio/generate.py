"""离线合成。每个 id 使用独立随机序列，生成顺序不会改变结果。"""
import wave
import zlib
import numpy as np
from catalog import RATE, FADE, items, target

TAU = 2 * np.pi


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def sine(t, hz):
    return np.sin(TAU * hz * t)


def env(t, *points):
    return np.interp(t, points[::2], points[1::2], left=0, right=0)


def noise(t, low, high):
    # 在频域塑造平滑带通，单位均方根。补齐到二次幂避免大素数 FFT。
    size = 1 << len(t).bit_length()
    f = np.fft.rfftfreq(size, 1 / RATE)
    band = np.exp(-(f / high)**4) - np.exp(-(f / low)**4)
    spectrum = rng.standard_normal(len(f)) + 1j * rng.standard_normal(len(f))
    x = np.fft.irfft(spectrum * band)[:len(t)]
    return x / np.sqrt(np.mean(x*x))


def put(x, at, sound):
    start = round(at * RATE)
    region = x[start:start + len(sound)]
    region += sound[:len(region)]


def knock(t, modes, decay, grain=.2):
    hit = grain * noise(t, 250, 2350) * np.exp(-6*t/decay)
    for i, hz in enumerate(modes):
        hit += sine(t, hz) * np.exp(-(1 + .45*i)*t/decay) / (1 + i)
    return hit * (1 - np.exp(-t/.0007))


def fabric(t, knot):
    friction = noise(t, 360, 1750)
    tremor = .62 + .28*sine(t, 43 + 14*t) + .1*sine(t, 77)
    if knot:
        phase = 210*t + 135*t*t + .06*sine(t, 28)
        friction += 1.4*sine(phase, 1) + .54*sine(phase, 2)
        return friction * tremor * env(t, 0,0, .12,.45, .25,1, .3,.2, .34,.4, .4,0)
    return friction * tremor * env(t, 0,0, .04,.5, .23,1, .27,0, .34,0, .48,.56, .6,0)


def effect(name, t):
    if name == 'line':
        return noise(t, 650, 2050) * env(t, 0,0, .013,1, .036,.35, .06,0)
    if name == 'option_hover':
        return knock(t, [155, 355], .009, .045)
    if name == 'option_select':
        return knock(t, [180, 420, 900], .029)
    if name == 'coin':
        x = knock(t, [180, 420, 900], .025)
        x += .48 * knock(t, [1800, 3100, 4400], .012)
        put(x, .064, .23 * knock(time(.11), [420, 1800], .015))
        return x
    if name == 'block':
        return knock(t, [600, 1500, 2317], .056, .32) + .85*knock(t, [158, 340], .026)
    if name == 'scene_change':
        return (noise(t, 80, 315) + .22*noise(t, 300, 880)) * env(
            t, 0,0, .4,.42, .69,1, .75,.82, .9,0)
    if name == 'pact_trigger':
        breath = .38*noise(t, 90, 440) + sine(t, 55) + sine(t, 58)
        return breath * env(t, 0,0, 1,.52, 1.39,1, 1.414,0)**2
    if name in ('strike', 'fall'):
        fall = name == 'fall'
        slide = 46*t + 2.2*(1 - np.exp(-20*t))
        x = (sine(slide, 1) + .53*noise(t, 88, 370)) * np.exp(-t/(.118 if fall else .061))
        if fall:
            for at in [.24, .32, .45, .54]:
                u = time(.09)
                grit = noise(u, 530, 1620)*np.exp(-u/.012)*(1-np.exp(-u/.001))
                put(x, at+rng.uniform(-.03,.03), rng.uniform(.07,.17)*grit)
        else:
            x += .46*noise(t, 925, 1600)*env(t, .006,0, .01,1, .036,0)
        return x
    if name in ('heal', 'knot'):
        return fabric(t, name == 'knot')
    if name == 'pull':
        return noise(t, 140, 1290) * env(t, 0,0, .052,1, .101,.35, .14,.58, .3,0)
    if name == 'stab':
        return .65*noise(t, 220, 970)*np.exp(-35*t) + knock(t, [114, 237], .034, .04)
    if name == 'scar_stop':
        return (sine(t, 61) + .31*sine(t, 122.6)) * env(t, .4,0, 1,.13, 2.14,1, 2.5,0)
    if name == 'ending_sting':
        return (sine(t, 73.4) + .63*sine(t, 110.4) + .4*sine(t, 155.3)) * (
            1-np.exp(-20*t))*np.exp(-1.6*t)
    raise ValueError(name)


def ambience(name, t):
    if name == 'wind':
        gust = .5 + .31*sine(t, .094) + .19*sine(t, .174)
        return (.58*noise(t, 76, 290) + gust*noise(t, 210, 755)
                + .11*gust**2*noise(t, 690, 1560)) * (.59 + .62*gust)
    if name == 'fire':
        x = noise(t, 68, 248)*(.84 + .13*sine(t, .32)) + .18*noise(t, 370, 1700)
        at = 0
        while (at := at + rng.exponential(.19)) < t[-1]:
            u = time(rng.uniform(.016, .093))
            pop = noise(u, 550, rng.uniform(1300, 3750)) + .6*sine(u, rng.uniform(320,810))
            put(x, at, rng.uniform(.3, 2.1)*pop*np.exp(-6*u/u[-1])*(1-np.exp(-u/.00035)))
        return x
    if name == 'river':
        x = (.62*noise(t, 110, 650) + .33*noise(t, 490, 1900))*(1+.18*sine(t, .18))
        for at in np.arange(.6, t[-1]-1, 2.6):
            u = time(.94)
            lap = noise(u, 85, 280) + .3*noise(u, 580, 1410)
            lap *= env(u, 0,0, .12,1, .29,.24, .39,.54, .94,0)
            for _ in range(6):
                v = time(.085)
                bubble = sine(v, rng.uniform(260,710)+900*v)*np.sin(np.pi*v/.085)**3
                put(lap, rng.uniform(.1,.65), .32*bubble)
            put(x, at+rng.uniform(-.5,.5), lap)
        return x
    if name == 'inn':
        x = noise(t, 80, 330) + .17*noise(t, 300, 920)
        for at in (3.4, 16.3):
            u = time(.67)
            put(x, at, 1.15*fabric(u, True) + .48*knock(u, [139, 321], .11))
        for at in (9.2, 9.34, 12.6):
            put(x, at, 1.16*knock(time(.38), [850, 1693, 2340], .054))
        return x
    raise ValueError(name)


def music(name, t):
    ending = name == 'ending'
    if not ending and name != 'title':
        raise ValueError(name)
    # 空五度下方的拍频和偏高的泛音，结尾保留降二度。
    drift = .037*sine(t, .1) + .021*sine(t, .23)
    x = .16*noise(t, 78, 470)
    for i, (hz, level) in enumerate([(73.4,.73), (73.71,.37), (110.4,.52), (147.1,.28)]):
        x += level * sine(t*hz + drift*(i+1), 1) * (.78+.22*sine(t, .049+.022*i))
    if ending:
        x += (.26*sine(t, 155.3) + .15*sine(t, 220.7))*env(t, 0,0, 23,.28, 39,1, 45,1)
        x *= env(t, 0,0, 2,1, 32,.78, 40,1, 44,.52, 45,0)
    events = [(5.8,110.4), (17.1,147.1), (17.84,73.4), (31.2,110.4), (38.6,155.3)]
    if not ending:
        events += [(51.4,73.4), (52.7,110.4)]
    for at, hz in events:
        u = time(5)
        string = .25*noise(u, 400, 1620)*np.exp(-52*u)
        for k in range(1, 8):
            pitch = hz*k*(1 + .00042*k*k)
            string += sine(u, pitch)*np.exp(-u*(.94+.37*k))/k**(1 if ending else 1.55)
        put(x, at, string*(1-np.exp(-140*u))*rng.uniform(.65,1.2))
    return x


def render(path, seconds, loop):
    group, name = path.stem.split('_', 1)
    t = time(seconds + (2 if loop else 0))
    x = {'sfx': effect, 'amb': ambience, 'mus': music}[group](name, t)
    if loop:
        n = 2*RATE
        angle = np.linspace(0, np.pi/2, n)
        x[:n] = x[-n:]*np.cos(angle) + x[:n]*np.sin(angle)
        x = x[:-n]
    if group == "amb":
        # 仅平滑收窄超过四倍 RMS 的瞬态，保留底噪起伏。
        scale = np.sqrt(np.mean(x*x))
        excess = np.maximum(np.abs(x)/scale - 4, 0)
        x -= np.sign(x)*scale*(excess - 2*np.tanh(excess/2))
    fade = np.sin(np.linspace(0, np.pi/2, FADE))**2
    x[:FADE] *= fade
    x[-FADE:] *= fade[::-1]
    mode, db = target(path.stem)
    level = np.max(np.abs(x)) if mode == 'peak' else np.sqrt(np.mean(x*x))
    x *= 10**(db/20) / level
    if not np.max(np.abs(x)) < .9999:
        raise ValueError(f"{name} 超出动态范围")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', ''))
        out.writeframes(np.rint(x*32768).astype('<i2').tobytes())


if __name__ == '__main__':
    for path, seconds, loop, priority in items():
        rng = np.random.default_rng(20261224 + zlib.crc32(path.stem.encode()))
        render(path, seconds, loop)
        print(priority, path.name)
