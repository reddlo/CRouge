"""读 stutter_probe.gd --wav 存下的总线录音，找听得出的断档和咔哒。

    py -3 tools/audio/stutter_wav.py F:/tmp/x.wav

- 断档：5 毫秒一格算电平，背景（雨、板、音乐）在 10 毫秒内掉 12 dB 以上、或 10 毫秒内回来 12 dB 以上，
  且不是新声音起头的地方，记一次「硬切」。
- 断：战斗区间里（整局录音按 json 的 battles，单场按首末两个声音），总线整段掉到 -80 dBFS 以下连着 10 毫秒以上。
- 咔哒：二阶差分超过前后 20 毫秒中位数的 12 倍、绝对值也够大的单点。
只用 numpy。
"""
import json
import sys
import wave

import numpy as np


def read(path):
    with wave.open(path, "rb") as w:
        rate = w.getframerate()
        raw = w.readframes(w.getnframes())
    pcm = np.frombuffer(raw, dtype=np.int16).astype(np.float32).reshape(-1, 2) / 32768.0
    return rate, pcm


def envelope(mono, rate, ms=5):
    n = int(rate * ms / 1000)
    usable = len(mono) // n * n
    blocks = mono[:usable].reshape(-1, n)
    return 20 * np.log10(np.sqrt((blocks ** 2).mean(axis=1)) + 1e-6), n


def main(path):
    rate, pcm = read(path)
    meta = json.load(open(path[:-4] + ".json", encoding="utf-8"))
    mono = pcm.mean(axis=1)
    env, n = envelope(mono, rate)
    starts = np.array([f["s"] for f in meta["fires"] if f["ok"]], dtype=np.int64)
    near_start = np.zeros(len(env), dtype=bool)
    for s in starts:
        b = int(s // n)
        near_start[max(0, b - 3): b + 6] = True
    # 10 毫秒（两格）内的变化
    step = env[2:] - env[:-2]
    loud = np.maximum(env[2:], env[:-2]) > -45
    drops = np.where((step < -12) & loud)[0]
    rises = np.where((step > 12) & loud & ~near_start[2:])[0]

    def merge(idx):
        out = []
        for i in idx:
            if not out or i - out[-1] > 4:
                out.append(int(i))
        return out

    drops, rises = merge(drops), merge(rises)
    d2 = np.abs(np.diff(mono, 2))
    win = int(rate * 0.02)
    clicks = []
    if len(d2) > win * 2:
        k = np.convolve(d2, np.ones(win) / win, mode="same")
        cand = np.where((d2 > 12 * k + 1e-4) & (d2 > 0.02))[0]
        clicks = merge(cand // n)
    # 战斗当中整段掉到数字静音（-80 dBFS 以下连着 10 毫秒以上），像声卡断了一下
    # 整局录音只看战斗画面挂着的区间（json 的 battles），单场就看首末两个声音之间。
    spans = [(int(a // n), int(b // n)) for a, b in meta.get("battles", [])]
    if not spans:
        spans = [(int(starts.min() // n), int(starts.max() // n))] if len(starts) else [(0, len(env))]
    holes = []
    for first, last in spans:
        run = 0
        for b in range(first, min(last, len(env))):
            if env[b] < -80:
                run += 1
            else:
                if run * 5 >= 10:
                    holes.append((b - run, run * 5))
                run = 0
    sec = lambda b: round(b * n / rate, 3)
    report = {
        "seconds": round(len(mono) / rate, 2),
        "holes": len(holes), "hole_ms_max": max([h[1] for h in holes], default=0),
        "holes_at": [(sec(h[0]), h[1]) for h in holes[:12]],
        "hard_drops": len(drops), "hard_rises": len(rises), "clicks": len(clicks),
        "drops_at": [sec(b) for b in drops[:12]], "rises_at": [sec(b) for b in rises[:12]],
        "clicks_at": [sec(b) for b in clicks[:12]],
        "peak_dbfs": round(float(20 * np.log10(np.abs(pcm).max() + 1e-9)), 2),
    }
    print("STUTTER_WAV", json.dumps(report, ensure_ascii=False))


if __name__ == "__main__":
    main(sys.argv[1])
