"""重建选定一批的 Ogg。资源表和逐条来源随本次所含的完整曲目重建。"""
import argparse
from pathlib import Path

import numpy as np
import soundfile as sf

import battle
import people
from cues import BATTLE, PEOPLE, RESIDENTS, UI, Cue
from foley import RATE, band, edges, rng_for, room, scaled
from grain import blend

ROOT = Path(__file__).resolve().parents[2]
AUDIO = ROOT / "assets/audio"
SFX = AUDIO / "sfx"
CODE = ROOT / "src/audio"
ALL = BATTLE + UI + RESIDENTS


def print_text(path: Path, content: list[str]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(content) + "\n", encoding="utf-8", newline="\n")


def make_sfx(cue: Cue, take: int) -> None:
    if cue.group in {"ui", "resident"}:
        y = people.synth(cue, take)
    else:
        y = blend(cue.key, battle.synth(cue, take), take)
    if cue.group == "beam":
        # Vorbis 首尾的分析窗不共享邻帧。将接缝放在摩擦最弱的 20 ms 内。
        windows = np.mean(y.reshape(-1, RATE // 50) ** 2, axis=1)
        center = int(np.argmin(windows)) * (RATE // 50) + RATE // 100
        y = np.roll(y, -center)
        y = edges(y, .003, .003)
    elif cue.group != "air":
        y = room(y, .091 if cue.group != "count" else .057, rng_for("room/" + cue.key, take))
        y = band(y, 43, 15900)
        y = edges(y, .004, min(.045, cue.seconds * .12))
    assert np.isfinite(y).all() and np.max(np.abs(y)) > 1e-6, cue.key
    y = scaled(y, 10 ** (cue.peak / 20))
    path = SFX / (cue.stem(take) + ".ogg")
    write_ogg(path, y)


def write_ogg(path: Path, y: np.ndarray) -> None:
    # Windows 的 libsndfile/Vorbis 编码器在栈上转换输入，分帧写长音。
    channels = y.shape[1] if y.ndim == 2 else 1
    with sf.SoundFile(path, "w", RATE, channels, "VORBIS", format="OGG", compression_level=.47) as out:
        for i in range(0, len(y), 4096):
            out.write(y[i:i + 4096])
    assert sf.info(path).frames == len(y), path


def bank() -> None:
    rows = ["## 由 tools/audio/render.py 生成。变体数、同名上限、混音组、毫秒。",
            "extends RefCounted", "", "const CUES: Dictionary = {"]
    for c in ALL:
        rows.append(f'\t"{c.key}": [{c.takes}, {c.limit}, "{c.group}", {round(1000*c.seconds)}],')
    rows.extend(["}", "", "const PEOPLE: Dictionary = {"])
    for who, key, *_ in PEOPLE:
        rows.append(f'\t"{who}": "talk-{key}",')
    rows.append("}")
    print_text(CODE / "bank.gd", rows)


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("keys", nargs="*", help="默认重建全部，可指定 rain、square 等")
    p.add_argument("--group", choices=["battle", "ui", "resident"])
    args = p.parse_args()
    missing = set(args.keys) - {c.key for c in ALL}
    if missing:
        p.error(f"清单没有 {missing}")
    SFX.mkdir(parents=True, exist_ok=True)
    n = 0
    for c in {"battle": BATTLE, "ui": UI, "resident": RESIDENTS}.get(args.group, ALL):
        if not args.keys or c.key in args.keys:
            for take in range(1, c.takes + 1):
                make_sfx(c, take)
                n += 1
    bank()
    print(f"写出 {n} 个 48 kHz Ogg Vorbis")


if __name__ == "__main__":
    main()
