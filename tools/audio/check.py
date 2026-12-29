"""验收交付 Ogg，直接量解码后的声音。失败时按资源路径列出，不改成品。"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

# 本地可用 pip --target 安装，避免给游戏或系统 Python 加制作依赖。
local_deps = Path(__file__).with_name(".scratch") / "deps"
if local_deps.is_dir():
    sys.path.insert(0, str(local_deps))
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
os.environ.setdefault("OMP_NUM_THREADS", "1")

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

from catalog import DOC, LICENSE, license_page, score_table, table
from cues import BATTLE, UI, RESIDENTS
from foley import RATE
from music import MUSIC, TRACKS, blend_stems, metadata, meter
from render import ALL, ROOT, SFX, AUDIO

GODOT = "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"


def require(ok: bool, reason: str) -> None:
    if not ok:
        raise ValueError(reason)


def db(amp: float) -> float:
    return 20 * np.log10(max(amp, 1.e-12))


def peak_db(x: np.ndarray) -> float:
    # 每个 48 kHz 采样间补三点。分块重叠，长文件内存也有上限。
    peak = 0.
    for start in range(0, len(x), RATE * 4):
        left = max(0, start - 32)
        end = min(start + RATE * 4, len(x))
        block = x[left:end + 32]
        up = resample_poly(block, 4, 1, axis=0, window=("kaiser", 8.0))
        peak = max(peak, np.max(abs(up[4 * (start - left):4 * (end - left)])))
    return db(peak)


def seam(y: np.ndarray) -> None:
    # 连续环境底允许非零过零点。边界的跳变和斜率突变不能高过自然纹理。
    edge = np.concatenate([y[-RATE//4:], y[:RATE//4]])
    for order, k in [(1, "跳变"), (2, "斜率")]:
        steps = abs(np.diff(edge, n=order, axis=0))
        center = len(edge) // 2
        cut = np.max(steps[center-order:center], axis=0)
        limit = np.maximum(.002, np.quantile(steps, .999, axis=0) * 1.25)
        require(np.all(cut <= limit), f"接缝{k} {cut} 超出 {limit}")


def read(path: Path, seconds: float, channels: int, loop: bool) -> np.ndarray:
    info = sf.info(path)
    require((info.format, info.subtype) == ("OGG", "VORBIS"), "应为 Ogg Vorbis")
    require(info.samplerate == RATE and info.channels == channels,
            f"应为 48 kHz {channels} 声道，实际 {info.samplerate}/{info.channels}")
    frames = round(seconds * RATE)
    require(info.frames == frames, f"应有 {frames} 帧，实际 {info.frames}")
    y, _ = sf.read(path, dtype="float32", always_2d=True)
    require(len(y) == frames and np.isfinite(y).all(), "解码不完整或有非有限值")
    require(np.max(abs(y)) < .999, "数字削波")
    require(np.max(abs(y)) > .008, "静音文件")
    if loop:
        seam(y)
    else:
        boundary = np.max(abs(y[[0, -1]]))
        require(boundary < .002, f"首尾突跳 {db(boundary):.2f} dBFS")
    return y


def effects() -> list[str]:
    expected, errors, peaks = set(), [], {}
    rendered = {}
    for cue in ALL:
        for i in range(1, cue.takes + 1):
            path = SFX / (cue.stem(i) + ".ogg")
            expected.add(path)
            try:
                loop = cue.group in {"beam", "air"}
                y = read(path, cue.seconds, 2 if cue.key == "rain" else 1, loop)
                peak = peak_db(y)
                require(peak <= -1., f"真峰值 {peak:.2f} dBTP 超过 -1")
                require(abs(db(np.max(abs(y))) - cue.peak) <= 2, "电平与清单差距超过 2 dB")
                digest = hashlib.sha256(y).digest()
                require(digest not in rendered, f"内容与 {rendered.get(digest)} 完全相同")
                rendered[digest] = path.name
                peaks[path.name] = peak
            except (ValueError, RuntimeError, OSError) as exc:
                errors.append(f"{path.relative_to(ROOT)} {exc}")
    errors.extend(f"未登记 {p}" for p in SFX.glob("*.ogg") if p not in expected)
    if peaks:
        highest = max(peaks, key=peaks.get)
        print(f"音效 {len(ALL)} 类，{len(peaks)}/{len(expected)} 文件合格，"
              f"最高 {peaks[highest]:.2f} dBTP ({highest})")
    return errors


def continuity(y: np.ndarray, loop: bool, threshold: float = -45.) -> tuple[int, float, float]:
    """20 ms stereo RMS. Count each gap once, including one across the join."""
    frames = y.reshape(-1, RATE//50, 2)
    power = np.mean(frames**2, axis=(1, 2))
    quiet = power < 10**(threshold/10)
    if loop and quiet[0] and quiet[-1] and not quiet.all():
        quiet = np.roll(quiet, -np.argmax(~quiet))
    spans = np.diff(np.flatnonzero(np.diff(np.r_[False, quiet, False])).reshape(-1,2),axis=1).ravel()
    return int((spans>=3).sum()), .02*int(spans.max(initial=0)), db(float(power.min())**.5)


def inspect_gaps(y: np.ndarray, name: str, errors: list[str]) -> None:
    count, longest, lowest = continuity(y, name!="ending")
    print(f"{name} 最低 {lowest:.1f} dBFS，低于 −45 dBFS 连续 60 ms 共 {count} 段")
    if count:
        errors.append(f"{name} 断口 {count} 段，最长 {longest:.2f} 秒")


def music() -> list[str]:
    expected, errors, stems = set(), [], []
    path = MUSIC / "loops.json"
    try:
        require(json.loads(path.read_text(encoding="utf8")) == metadata(), "循环点与谱面不符")
    except (OSError, ValueError) as exc:
        errors.append(f"{path} {exc}")
    try:
        shore = read(AUDIO/"ambient"/"shore.ogg", 36., 2, True)
        inspect_gaps(shore,"shore",errors)
        require(abs(db(np.sqrt(np.mean(shore**2))) + 24.) <= .5, "环境底与清单电平不符")
        require(peak_db(shore) <= -1., "环境底峰值越界")
    except (OSError, ValueError, RuntimeError) as exc:
        errors.append(f"shore {exc}")
    for track in TRACKS:
        path = MUSIC / (track.key + ".ogg")
        expected.add(path)
        try:
            y = read(path, track.seconds, 2, track.key != "ending")
            inspect_gaps(y,track.key,errors)
            level, peak = meter(path)
            print(f"{track.key:<11} {track.seconds:5.1f}s  {level:.1f} LUFS  {peak:.1f} dBTP")
            require(-20.0 <= level <= -18.0, f"响度越界 {level:.1f} LUFS")
            require(peak <= -1.0, f"峰值越界 {peak:.1f} dBTP")
            if track.key.startswith("battle-"):
                stems.append(y)
        except (ValueError, RuntimeError, OSError) as exc:
            errors.append(f"{path.relative_to(ROOT)} {exc}")
    errors.extend(f"未登记 {p}" for p in MUSIC.glob("*.ogg") if p not in expected)
    if len(stems) == 3:
        for w in [[1, .28, 0], [1, .56, 0], [1, .56, .25], [1, .56, .50]]:
            mixed = blend_stems(stems, w)
            inspect_gaps(mixed, f"战斗合层 {w}", errors)
            level, peak = meter(mixed)
            print(f"战斗合层 {w}  {level:.1f} LUFS  {peak:.1f} dBTP")
            if not (-20 <= level <= -18 and peak <= -1.):
                errors.append(f"合层电平不合格 {w}")
    return errors


def catalog() -> list[str]:
    try:
        require(LICENSE.read_text(encoding="utf8") == "\n".join(license_page()) + "\n",
                f"{LICENSE} 源录音或逐个成品的许可有变化，请重建")
        page = DOC.read_text(encoding="utf8")
        for section in [score_table(), table(BATTLE), table(UI), table(RESIDENTS)]:
            require("\n".join(section) in page, f"{DOC} 声音清单过期，请重建")
        require(len(RESIDENTS) == 20 and all(c.takes in [3, 4] for c in RESIDENTS), "居民变体数量")
        require(len(ALL) == len({c.key for c in ALL}), "清单中的声音名重复")
        print("声音清单和逐文件许可一致")
    except (OSError, ValueError) as exc:
        return [str(exc)]
    return []


def engine(godot: str) -> list[str]:
    # 同一份清单和判定，见 engine_check.py（那边可以单独跑，不要制作依赖）。
    cmd = [sys.executable, "-X", "utf8", str(Path(__file__).with_name("engine_check.py")), "--godot", godot]
    result = subprocess.run(cmd, capture_output=True, text=True, encoding="utf8", errors="replace")
    print(result.stdout.strip())
    return [] if result.returncode == 0 else [result.stderr.strip() or "声音引擎检查没过"]


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--files-only", action="store_true", help="只验收资产")
    p.add_argument("--godot", default=os.environ.get("GODOT") or shutil.which("godot") or GODOT)
    args = p.parse_args()
    errors = catalog()
    errors.extend(effects())
    errors.extend(music())
    if not args.files_only:
        errors.extend(engine(args.godot))
    for line in errors:
        print(line, file=sys.stderr)
    print("声音验收", f"失败 {len(errors)}" if errors else "通过")
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
