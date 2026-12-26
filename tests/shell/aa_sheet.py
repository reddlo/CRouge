"""渲染器对比图：同一帧、同一块斜边，Mobile（2D MSAA 4×）对兼容渲染器的几种抗锯齿，放大四倍并排。
    py -3 tests/shell/aa_sheet.py F:/Git/LiWork/build/aa  [输出目录]
输入是 tests/shell/aa_compare.json 用 capture.py 跑出来的 mobile/ 和 compat/ 两个目录。
同时算两样数：斜边和 Mobile 差多少（只看那块），平的地方颜色差多少（核对着色器颜色）。
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RES = [(1280, 720), (1920, 1080), (2560, 1440), (3840, 2160)]
SCENES = ["battle", "map", "rack"]
CROP = (150, 96)  # 设计坐标（1920×1080）里的一块


def img(root, renderer, name, w, h):
    p = root / renderer / "1920x1080" / f"{name}-{w}x{h}.png"
    return Image.open(p).convert("RGB") if p.exists() else None


def pick_box(a, b):
    """在 1080p 的两张图里找差得最多的那块（就是抗锯齿差别最大的斜边）。"""
    d = np.abs(np.asarray(a, float) - np.asarray(b, float)).sum(2)
    cw, ch = CROP
    best, at = -1, (0, 0)
    for y in range(0, 1080 - ch, 12):
        for x in range(0, 1920 - cw, 12):
            s = d[y:y + ch, x:x + cw].sum()
            if s > best:
                best, at = s, (x, y)
    return at


def crop(im, at, w):
    k = w / 1920
    x, y = at
    box = (round(x * k), round(y * k), round((x + CROP[0]) * k), round((y + CROP[1]) * k))
    c = im.crop(box)
    return c.resize((c.width * 4, c.height * 4), Image.NEAREST)


def ssaa(root, name, w, h):
    big = img(root, "compat", name, w * 2, h * 2)
    return big.resize((w, h), Image.BOX) if big is not None else None


def flat_diff(a, b):
    """平的地方（3×3 内一个颜色）两张图的颜色差：着色器和配色有没有走样。"""
    fa = np.asarray(a.filter(ImageFilter.MaxFilter(3)), int) - np.asarray(a.filter(ImageFilter.MinFilter(3)), int)
    fb = np.asarray(b.filter(ImageFilter.MaxFilter(3)), int) - np.asarray(b.filter(ImageFilter.MinFilter(3)), int)
    flat = (fa.max(2) == 0) & (fb.max(2) == 0)
    diff = np.abs(np.asarray(a, int) - np.asarray(b, int)).max(2)[flat]
    return {"flat_px": int(flat.sum()), "max": int(diff.max()) if diff.size else 0,
            "over_2": int((diff > 2).sum())}


def edge_err(a, ref, at, w):
    ca, cr = np.asarray(crop(a, at, w), float), np.asarray(crop(ref, at, w), float)
    return round(float(np.abs(ca - cr).mean()), 2)


def main():
    root = Path(sys.argv[1])
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else root / "sheets"
    out.mkdir(parents=True, exist_ok=True)
    stats = {}
    for scene in SCENES:
        at = pick_box(img(root, "mobile", scene, 1920, 1080), img(root, "compat", scene, 1920, 1080))
        rows = []
        for w, h in RES:
            ref = img(root, "mobile", scene, w, h)
            cols = [("Mobile MSAA4×", ref), ("兼容", img(root, "compat", scene, w, h)),
                    ("兼容+FXAA", img(root, "compat", scene + "-fxaa", w, h)), ("兼容 超采样2×", ssaa(root, scene, w, h))]
            cols = [(n, c) for n, c in cols if c is not None]
            rows.append((f"{w}×{h}", [(n, crop(c, at, w)) for n, c in cols]))
            stats[f"{scene} {w}x{h}"] = {"edge_err_vs_mobile": {n: edge_err(c, ref, at, w) for n, c in cols[1:]},
                                         "flat_color_vs_mobile": flat_diff(ref, cols[1][1])}
        cw = max(sum(c.width + 12 for _, c in cols) for _, cols in rows) + 160
        chh = sum(cols[0][1].height + 40 for _, cols in rows) + 40
        sheet = Image.new("RGB", (cw, chh), "#191717")
        d = ImageDraw.Draw(sheet)
        y = 20
        for label, cols in rows:
            d.text((10, y + 20), label, fill="#f1d59a")
            x = 150
            for n, c in cols:
                d.text((x, y), n, fill="#f1d59a")
                sheet.paste(c, (x, y + 16))
                x += c.width + 12
            y += cols[0][1].height + 40
        sheet.save(out / f"aa-{scene}.png")
        stats[f"{scene} 裁块（1080p 设计坐标）"] = list(at) + list(CROP)
    (out / "aa-stats.json").write_text(json.dumps(stats, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps(stats, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
