"""量出图的色彩和明度，对照 style-guide 第 3.1 节的数值范围。

用法：py -3 tools/art/measure_art.py <图或目录> [...]
  文件名以 portrait_ 开头按立绘查，scene_ / title_ 按场景查，icon_ 只量不判。
  只做数值初筛，过了还要人看（review-checklist.md）。超出范围的项标「超」，有任一项超出时退出码为 1。
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

# 范围依据：主人选定的四张标准图（v3-pilot B 组两张立绘、v4-scene 的 scene_ferry_2 和 scene_inn）实测值，各留一点余量。
LIMITS = {
    'portrait': {'chroma_med': (15, 45), 'hot_area': (0, 5.0), 'lum_med': (0.10, 0.30), 'lum_p95': (0, 0.62)},
    'scene': {'chroma_med': (15, 45), 'hot_area': (0, 4.0), 'lum_med': (0.09, 0.26), 'lum_p95': (0, 0.70),
              'right_lum_p95': (0, 0.36), 'right_hot_area': (0, 1.0)},
}
NAMES = {'chroma_med': '彩度中位数', 'hot_area': '高彩面积%', 'lum_med': '亮度中位数', 'lum_p95': '亮度 p95',
         'right_lum_p95': '右 42% 亮度 p95', 'right_hot_area': '右 42% 高彩面积%'}


def measure(path):
    im = Image.open(path).convert('RGB')
    w = 480
    im = im.resize((w, max(1, round(im.height * w / im.width))))
    a = np.asarray(im).astype(float)
    chroma = a.max(2) - a.min(2)
    lum = (0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]) / 255
    right = slice(int(w * 0.58), None)
    return {
        'chroma_med': float(np.median(chroma)),
        'hot_area': float((chroma > 140).mean() * 100),
        'lum_med': float(np.median(lum)),
        'lum_p95': float(np.percentile(lum, 95)),
        'right_lum_p95': float(np.percentile(lum[:, right], 95)),
        'right_hot_area': float((chroma[:, right] > 140).mean() * 100),
    }


def kind(path):
    n = path.name
    if n.startswith('portrait_'):
        return 'portrait'
    if n.startswith(('scene_', 'title_')):
        return 'scene'
    return None


def main():
    files = []
    for arg in sys.argv[1:]:
        p = Path(arg)
        files += sorted(p.glob('*.png')) if p.is_dir() else [p]
    bad = False
    for f in files:
        m, k = measure(f), kind(f)
        cells = []
        for key, v in m.items():
            if k and key in LIMITS[k]:
                lo, hi = LIMITS[k][key]
                flag = '' if lo <= v <= hi else '超'
                bad |= bool(flag)
                cells.append(f'{NAMES[key]} {v:.2f}{flag}')
        print(f'{f.name}: ' + ('，'.join(cells) if cells else '只量不判'))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
