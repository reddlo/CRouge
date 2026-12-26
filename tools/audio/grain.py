"""CC0 实录只存用到的截段，和共振模型一起塑形。逐段出处在 LICENSES/audio.md。"""
from functools import lru_cache
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

from foley import RATE, band, edges, fold, put, rng_for, scaled

# 键为 Freesound 编号。起止点指向作者公开的高质量预览，秒。
SOURCES = {
    213919: ("LordMelchior", "Simple Clap", .10, .313),
    456814: ("Breviceps", "Creaking Wood", 0, 2.16),
    506662: ("Rudmer_Rotteveel", "Wood Creak Single V7", 0, 1.04),
    577648: ("launemax", "Creaking Wooden Floor", 2.85, 4.4),
    596484: ("EugeneEverett", "Planks Dropped.wav", .5, 2.45),
    547446: ("tiddles451", "squelching.mp3", .55, 4.1),
    508178: ("Breviceps", "Water Pouring Out of Bucket", .7, 4.1),
    198473: ("miguelstar2", "wasser_03_238_08_13.wav", .24, 4.24),
    269347: ("PhilllChabbb", "Dry Beans In Glass Bowl", 9.54, 11.5),
    559079: ("Nox_Sound", "Foley_Leather_Stress_Mono.wav", 0, 1.93),
    245839: ("PhilllChabbb", "Cloth Flapping in Wind", 5.04, 6.88),
    248036: ("sophiehall3535", "Keys Jangling.wav", .73, 3.08),
    344433: ("GrayJoy", "Wrapping Paper Rustle", 0, 2.08),
}
MATERIAL = {
    596484: "square round pin block lid roll plank join lever one two three four win draw",
    547446: "soft stick smear peel gulp drain",
    508178: "spill cut overflow waste sink tide win",
    198473: "pour dip rise steal one two three four",
    506662: "timber stress lose snap push",
    456814: "timber stress",
    577648: "timber stress split snap",
}

# 这些由 people.py 按句式逐个切入。登记和混合分开，避免叠加两遍。
FOLEY = {
    269347: "talk-yidui talk-chengzhe buy sell",
    559079: "talk-daodao talk-louwang talk-nazhene lift",
    245839: "talk-shailiangtian",
    248036: "talk-aigeer swap-part",
    344433: "talk-meichai page",
    596484: "talk-dianzi talk-fengkou talk-gedai talk-liangpian talk-diandian place merge nest",
    547446: "talk-zhanguang talk-biehuang",
    508178: "talk-qianqian",
    198473: "talk-biehuang",
    577648: "talk-nazhene",
}


def sources_for(key: str) -> list[int]:
    return [n for table in (MATERIAL, FOLEY) for n, keys in table.items() if key in keys.split()]


@lru_cache
def sample(n: int | str) -> np.ndarray:
    path = Path(__file__).with_name("samples") / f"{n}.flac"
    x, sr = sf.read(path)
    assert x.ndim == 1 and sr == RATE, path
    return x


def slice_at(n: int, start: float, length: float, speed: float, fade: float = .005) -> np.ndarray:
    i = round(start * RATE)
    wave = sample(n)[i:i + round(length * RATE * speed)]
    assert len(wave) > 0, (n, start)
    data = resample_poly(wave, 100, round(100 * speed))
    return scaled(edges(data, fade, min(fade * 4., length * .28)))


def knock(index: int, speed: float) -> np.ndarray:
    return slice_at(596484, (.224, .555, .842, 1.641)[index % 4], .155, speed, .002)


def creaks(key: str, y: np.ndarray) -> np.ndarray:
    # 低层是长纹理，高层是短促的榫头开合。两层长度互质，运行时同步变调。
    u = rng_for(key + "_grain").uniform
    out = np.zeros(len(y) + RATE)
    t = -.59 if key == "stress" else -.33
    while t < len(y) / RATE + .64:
        v = u(.64, 1.18) if key == "stress" else u(.55, .84)
        length = u(.58, 1.38)
        v0 = slice_at(456814, u(.02, .36), length, v, .12)
        put(out, v0, t + .7, u(.27, .61))
        put(out, slice_at(506662, u(0, .13), .73, v * .86, .073), t + .77, u(.37, .79))
        put(out, slice_at(577648, u(.62, .84), .57, v, .021), t + .75, u(.22, .55))
        t += length * u(.52, .93)
    voice = fold(band(out, 85, 5400), len(y) / RATE)
    return scaled(y, .14) + scaled(voice, .93)


def blend(key: str, y: np.ndarray, take: int) -> np.ndarray:
    if key in {"timber", "stress"}:
        return creaks(key, y)
    u = rng_for(key + "_grain", take).uniform
    x = scaled(y)
    holes = ("one", "two", "three", "four")
    for n in sources_for(key):
        if n == 596484:
            if key in holes:
                i = holes.index(key)
                for k in range(i + 1):
                    at = .006 + k * (0., .087, .069, .061)[i]
                    put(x, knock(take + k, .68 + .129 * i), at, .53)
            else:
                v = .63 if key in {"square", "plank", "lever", "win"} else .89
                put(x, knock(take, v * u(.89, 1.08)), .917 if key == "win" else .004, .68)
        elif n == 547446:
            start = (.070, .639, 1.184, 1.764, 2.322, 2.98)[take - 1]
            put(x, slice_at(n, start, .27, u(.80, 1.15)), .003, 1.1)
        elif n in {198473, 508178}:
            start = u(.15, 2.05) if n == 198473 or u() < .45 else u(2., 2.28)
            at = len(y) / RATE - .2 if key in holes else .004
            length = min(1.17, len(y) / RATE - at)
            v = u(.71, .97) if key != "overflow" else 1.16
            put(x, slice_at(n, start, length, v, .024), at, .39 if key in holes else 1.41)
        else:
            at = .007 if n == 506662 else .012
            start = .697 if n == 577648 else .013
            put(x, slice_at(n, start, min(len(y) / RATE, .62), u(.69, .96)), at, .64)
    return x
