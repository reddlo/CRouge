"""只读 WAV，检查波形与频谱，无需音频设备。"""
import wave
import numpy as np
from catalog import RATE, FADE, items, target


def db(value):
    return 20*np.log10(max(value, 1e-12))


def rms(x):
    return np.sqrt(np.mean(x*x))


def inspect(path, seconds, loop):
    with wave.open(str(path), "rb") as src:
        if src.getparams()[:3] != (1, 2, RATE) or src.getcomptype() != "NONE":
            raise ValueError("需要 44.1 kHz、16 位、单声道 PCM")
        count = src.getnframes()
        x = np.frombuffer(src.readframes(count), dtype="<i2").astype(float)/32768
    if len(x) != count or abs(count/RATE-seconds) > .2*seconds:
        raise ValueError("文件截断或时长超差")
    errors = []
    peak = np.max(np.abs(x))
    levels = {"peak": db(peak), "rms": db(rms(x))}
    key, goal = target(path.stem)
    if abs(levels[key]-goal) > (.1 if key == 'peak' else 1):
        errors.append(f"{key} 偏离 {goal} dBFS")
    if path.stem.startswith('amb_') and levels['peak'] > -14:
        errors.append("环境声峰值超限")
    if peak >= 32767/32768:
        errors.append("削波")
    # 检查淡化段的端点、最外 1 ms 相对能量和相邻采样跳变。
    for edge in (x[:FADE], x[:-FADE-1:-1]):
        if (edge[0] != 0 or rms(edge[:FADE//5]) > .35*rms(edge) + 1/32768
                or np.max(np.abs(np.diff(edge))) > .45*peak):
            errors.append("头尾淡化异常")
    if loop:
        # 拼接处的波形、斜率、前后 250 ms 的能量差。
        seam = np.r_[x[-2:], x[:2]]
        window = RATE//4
        delta = abs(db(rms(x[:window]))-db(rms(x[-window:])))
        if np.max(np.abs(np.diff(seam))) > 1/32768 or delta > 6:
            errors.append(f"接缝异常，电平差 {delta:.2f} dB")
    if path.stem == "sfx_scar_stop" and x[:round(.4*RATE)].any():
        errors.append("开头不足 0.4 秒静音")
    power = abs(np.fft.rfft(x))**2
    freq = np.fft.rfftfreq(count, 1/RATE)
    high = power[freq > 5000].sum()/max(power.sum(), 1e-12)
    if high > .01:
        errors.append("5 kHz 以上能量超过 1%")
    print(f"{path.stem:20} {count/RATE:5.2f}s  {levels['peak']:6.2f}  "
          f"{levels['rms']:6.2f}  {high:8.4%}  {'、'.join(errors) or '通过'}")
    return not errors


if __name__ == '__main__':
    print("文件                    时长    峰值     RMS    >5kHz")
    rows = list(items())
    passed = 0
    for path, seconds, loop, _ in rows:
        try:
            passed += int(inspect(path, seconds, loop))
        except (OSError, EOFError, ValueError, wave.Error) as error:
            print(path.name, "读取失败", error)
    print(f"{passed}/{len(rows)} 通过")
    raise SystemExit(int(passed != len(rows)))
