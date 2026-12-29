"""渲染分轨，使用 FFmpeg EBU R128 计量，再读成品复测。"""
import argparse
import json
from pathlib import Path
import re
import subprocess

import numpy as np

from foley import RATE, edges
from render import AUDIO, CODE, print_text, write_ogg
from score import TRACKS, Track, compose, pedal
from space import breath, rms, shoreline

MUSIC = AUDIO / "music"
TARGET = -19.1


def meter(source: Path | np.ndarray) -> tuple[float, float]:
    cmd = ["ffmpeg", "-hide_banner", "-nostats", "-threads", "1", "-filter_threads", "1"]
    payload = None
    if isinstance(source, Path):
        cmd += ["-i", str(source)]
    else:
        cmd += ["-f", "f32le", "-ar", str(RATE), "-ac", str(source.shape[1]), "-i", "pipe:0"]
        payload = np.ascontiguousarray(source, dtype="<f4").tobytes()
    cmd += ["-af", "ebur128=peak=true:framelog=verbose", "-f", "null", "-"]
    result = subprocess.run(cmd, input=payload, capture_output=True, timeout=45)
    log = result.stderr.decode("utf-8", errors="replace")
    integrated = re.search(r"\bI:\s+([-\d.]+) LUFS", log)
    peak = re.search(r"Peak:\s+([-\d.]+) dBFS", log)
    if result.returncode or not (integrated and peak):
        raise RuntimeError(f"无法读取 EBU R128 计量结果 {log[-900:]}")
    return float(integrated[1]), float(peak[1])


def blend_stems(stems, w=(1., .56, .50)):
    """和 src/audio/music.gd 中的三个等功率推子、响度补偿一致。"""
    weights = np.asarray(w, dtype="float32") / np.float32(np.linalg.norm(w))
    trim_db = 1.1 * w[1] / .56 + .2 * w[2] / .50
    weights *= 10 ** (trim_db / 20)
    return sum(g * stem for g, stem in zip(weights, stems))


def master(track: Track) -> None:
    x = compose(track)
    lufs, _ = meter(x)
    x *= 10 ** ((TARGET - lufs) / 20)
    backing = breath(track.key, pedal(track), track.bar_sec)
    if track.key == "ending":
        edges(backing, .025, .055)
    x += backing * (10**(-33/20) / rms(backing))
    del backing
    if track.key != "ending":
        # Vorbis encodes the last and first packets separately. A short,
        # non-silent bridge gives both analysis windows the same boundary.
        n = round(.003 * RATE)
        bridge = np.cos(np.linspace(0., np.pi/2, n))[:,None]**2
        middle = .5*(x[0]+x[-1])
        for edge in (x[:n], x[:-n-1:-1]):
            edge += (middle-edge)*bridge
    # 只给最高的打击瞬态留软肩，保留弱音和开头的木头气口。
    knee = .51
    mask = np.abs(x) > knee
    x[mask] = np.sign(x[mask]) * (knee + .24 * np.tanh((abs(x[mask]) - knee) / .24))
    path = MUSIC / f"{track.key}.ogg"
    for i in range(3):
        write_ogg(path, x)
        level, peak = meter(path)
        print(f"{track.key} {level:.1f} LUFS  {peak:.1f} dBTP  {path.stat().st_size:,} 字节", flush=True)
        if abs(level - TARGET) <= .4 and peak <= -1.:
            return
        x *= 10 ** ((TARGET - level) / 20)
        if peak > -1.:
            x = .72 * np.tanh(x / .72)
    raise ValueError(f"{path} 电平不合格")


def metadata() -> dict:
    result = {}
    for track in TRACKS:
        length = round(RATE * track.seconds)
        loop = track.key != "ending"
        result[track.key] = {
            "sample_rate": RATE, "frames": length, "loop": loop, "start": 0,
            "end_exclusive": length, "bar_frames": round(track.bar_sec * RATE),
        }
    return result


def write_metadata() -> None:
    print_text(MUSIC / "loops.json", [json.dumps(metadata(), ensure_ascii=False, indent=2)])
    rows = ["## 整曲循环，单位秒。由 tools/audio/music.py 生成。",
            "extends RefCounted", "", "const TRACKS: Dictionary = {"]
    for track in TRACKS:
        key = track.key
        if key in ("battle-2", "battle-3"):
            continue
        files = ["battle-1", "battle-2", "battle-3"] if key == "battle-1" else [key]
        label = "battle" if len(files) == 3 else key
        rows.append(f'\t"{label}": [{json.dumps(files)}, {track.seconds}, {track.bar_sec}],')
    rows.append("}")
    print_text(CODE / "music_bank.gd", rows)


def render_shore() -> None:
    path = AUDIO/"ambient"/"shore.ogg"
    path.parent.mkdir(exist_ok=True)
    wave = shoreline()
    write_ogg(path, wave * (10**(-24/20)/rms(wave)))


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("keys", nargs="*", help="默认全部。可选 title day dusk battle-1 battle-2 battle-3 seal ending")
    args = p.parse_args()
    tracks = {t.key: t for t in TRACKS}
    if set(args.keys) - set(tracks):
        p.error("未知曲目")
    MUSIC.mkdir(parents=True, exist_ok=True)
    for key in args.keys or tracks.keys():
        master(tracks[key])
    if not args.keys:
        render_shore()
    write_metadata()


if __name__ == "__main__":
    main()
