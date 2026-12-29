"""读 stutter_probe.gd --wav 存下的总线录音，找听得出的断档和咔哒。

    py -3 tools/audio/stutter_wav.py F:/tmp/x.wav

- 断档：5 毫秒一格算电平，背景（雨、板、音乐）在 10 毫秒内掉 12 dB 以上、或 10 毫秒内回来 12 dB 以上，
  且不是新声音起头的地方，记一次「硬切」。
- 断：战斗区间里（整局录音按 json 的 battles，单场按首末两个声音），总线整段掉到 -80 dBFS 以下连着 10 毫秒以上。
- 木敲：见 knock_checks。
- 咔哒：二阶差分超过前后 20 毫秒中位数的 12 倍、绝对值也够大的单点。
只用 numpy。
"""
import json
import sys
import wave

import numpy as np
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SFX = ROOT / "assets" / "audio" / "sfx"
sys.path.insert(0, str(ROOT / "tools" / "audio" / ".scratch" / "deps"))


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


KNOCKS = {"one", "two", "three", "four"}
DUCK = 0.35  # src/audio/mixer.gd COUNT_DUCK


def power(mono, a, b):
    seg = mono[max(0, a):max(0, b)]
    return float((seg ** 2).mean()) if len(seg) else 0.0


def knock_clip(name, pitch, rate, cache={}):
    """把木敲成品按播放时的变调读成单声道（左右平均；声像只挪左右，不改两边之和）。"""
    if name not in cache:
        import soundfile as sf
        x, sr = sf.read(str(SFX / (name + ".ogg")), dtype="float32", always_2d=True)
        cache[name] = (x.mean(axis=1), sr)
    x, sr = cache[name]
    step = pitch * sr / rate  # 引擎按混音采样率重采样
    if abs(step - 1.0) > 1e-6:
        x = np.interp(np.arange(0, len(x) - 1, step), np.arange(len(x)), x).astype(np.float32)
    return x


def knock_checks(mono, rate, meta, knock=None):
    """每次木敲：
    - 断不断：木敲后 0.6 秒内每格 30 毫秒的响度，不低于木敲前 0.6 秒各格中位数 - 12 dB。
      木敲前后 0.6 秒内有暂停开关的、一晚最后一声（后面跟胜负、战斗已停）的单独归类。
    - 听不听得清：按时间线上的成品和音量把木敲本身还原出来（在 ±40 毫秒里对齐），从总线录音里减掉，
      剩下的就是同时的背景；木敲起头 60 毫秒里最响的一格比同一格背景高多少 dB，要 >= 8。
    """
    w = int(rate * 0.03)
    dips, margins = [], []
    fires = meta["fires"]
    pauses = meta.get("pauses", [])
    results = [f["s"] for f in fires if f["key"] in ("win", "lose", "draw") and f["ok"]]
    for f in fires:
        if f["key"] not in KNOCKS or not f["ok"]:
            continue
        s = int(f["s"])
        pre = [power(mono, a, a + w) for a in range(s - int(rate * 0.6), s - w, w)]
        pre = [10 * np.log10(p + 1e-12) for p in pre if p > 0]
        post = [10 * np.log10(power(mono, a, a + w) + 1e-12) for a in range(s, s + int(rate * 0.6) - w + 1, w)]
        if pre and post:
            floor = float(np.median(pre)) - 12
            if min(post) < floor:
                kind = "末声" if any(0 < r - s < rate * 0.8 for r in results) else \
                    ("暂停" if any(abs(p - s) < rate * 0.6 for p in pauses) else "战斗中")
                dips.append((round(s / rate, 3), round(min(post) - floor, 1), kind))
        if knock is not None:
            # 探针把木敲单独录了一份：背景 = 总线录音 - 木敲，逐采样精确
            bg = mono - knock
            head, back = 0.0, 1e-12
            for a in range(s - int(rate * 0.02), s + int(rate * 0.08), int(rate * 0.005)):
                k = power(knock, a, a + w)
                if k > head:
                    head, back = k, max(power(bg, a, a + w), 1e-12)
            if head > 0:
                margins.append(10 * np.log10(head / back))
            continue
        if not f.get("file"):
            continue
        n = int(rate * 0.12)
        best, at, clip = -1.0, s, None
        # 时间线记的变体偶尔对不上，三个变体都试，取和录音最像的那个
        for name in [f["file"]] + ["%s-%d" % (f["key"], i) for i in (1, 2, 3)]:
            if not (SFX / (name + ".ogg")).exists():
                continue
            c0 = knock_clip(name, float(f.get("pitch", 1.0)), rate) * float(f.get("vol", 0.0))
            ref = c0[:n]
            norm = float(np.sqrt(np.dot(ref, ref))) + 1e-12
            for off in range(-int(rate * 0.04), int(rate * 0.04), 8):
                a = s + off
                if a < 0 or a + n > len(mono):
                    continue
                seg = mono[a:a + n]
                c = float(np.dot(seg, ref)) / (norm * (float(np.sqrt(np.dot(seg, seg))) + 1e-12))
                if c > best:
                    best, at, clip = c, a, c0
        if clip is None:
            continue
        end = min(len(mono), at + len(clip))
        # 声像器和限幅器会让木敲在总线上略小一点，按起头 120 毫秒最小二乘配一个增益再减
        g = float(np.dot(mono[at:at + n], clip[:n]) / max(float(np.dot(clip[:n], clip[:n])), 1e-12))
        clip = clip * min(max(g, 0.5), 1.1)
        bg = mono[at:end] - clip[:end - at]
        head, back = 0.0, 1e-12
        for a in range(0, int(rate * 0.06), int(rate * 0.005)):
            k = float((clip[a:a + w] ** 2).mean()) if a + w <= len(clip) else 0.0
            if k > head:
                head = k
                back = max(float((bg[a:a + w] ** 2).mean()), 1e-12)
        if head > 0:
            margins.append(10 * np.log10(head / back))
    return dips, margins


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
    # 胜负响起以后战斗已经结束，按设计收声，不算断。
    ends = sorted(f["s"] for f in meta["fires"] if f["key"] in ("win", "lose", "draw") and f["ok"])

    def cut(a, b):
        inside = [e for e in ends if a <= e <= b]
        return min(b, inside[0]) if inside else b

    def first(a, b):
        inside = [f["s"] for f in meta["fires"] if f["ok"] and a <= f["s"] <= b]
        return min(inside) if inside else a

    # 开战头一个声音之前雨还在淡入，也不算
    spans = [(int(first(a, b) // n), int(cut(a, b) // n)) for a, b in meta.get("battles", [])]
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
    knock_path = Path(path[:-4] + ".knock.wav")
    knock = read(str(knock_path))[1].mean(axis=1) if knock_path.exists() else None
    if knock is not None and len(knock) != len(mono):
        k = np.zeros_like(mono)
        k[:min(len(k), len(knock))] = knock[:len(k)]
        knock = k
    dips, margins = knock_checks(mono, rate, meta, knock)
    report = {
        "seconds": round(len(mono) / rate, 2),
        "holes": len(holes), "hole_ms_max": max([h[1] for h in holes], default=0),
        "holes_at": [(sec(h[0]), h[1]) for h in holes[:12]],
        "knocks": len(margins), "knock_dips": len(dips),
        "knock_dips_at": dips[:12],
        "knock_margin_min_db": round(min(margins), 1) if margins else None,
        "knock_margin_under_8": sum(1 for m in margins if m < 8),
        "knock_dips_by_kind": {k: sum(1 for d in dips if d[2] == k) for k in ("战斗中", "末声", "暂停")},
        "hard_drops": len(drops), "hard_rises": len(rises), "clicks": len(clicks),
        "drops_at": [sec(b) for b in drops[:12]], "rises_at": [sec(b) for b in rises[:12]],
        "clicks_at": [sec(b) for b in clicks[:12]],
        "peak_dbfs": round(float(20 * np.log10(np.abs(pcm).max() + 1e-9)), 2),
    }
    print("STUTTER_WAV", json.dumps(report, ensure_ascii=False))


if __name__ == "__main__":
    main(sys.argv[1])
