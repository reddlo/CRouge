"""场景大图 BC7 对比：把导入后解压回来的图（bc_dump.gd 存的）和原稿逐像素比。
    py -3 tools/export/bc_compare.py <解压图目录> <输出目录>
每张：最大差、平均差、差超过 8 的像素占比；纸色、水蓝、橙色、墨色四类大平面各自的平均偏差；
最难看的一块（差的和最大的 160×90 区域）按原尺寸和放大两倍，跟原稿并排存图。结果写 bc_compare.json。
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/art/scenes"
TONES = {"纸色": (0xF2, 0xF0, 0xE8), "水蓝": (0x60, 0xD6, 0xE6), "橙色": (0xFF, 0x72, 0x2E), "墨色": (0x18, 0x19, 0x26)}


def worst_box(d: np.ndarray, w: int = 160, h: int = 90) -> tuple:
    s = d.sum(2)
    ii = s.cumsum(0).cumsum(1)
    ii = np.pad(ii, ((1, 0), (1, 0)))
    tot = ii[h:, w:] - ii[:-h, w:] - ii[h:, :-w] + ii[:-h, :-w]
    y, x = np.unravel_index(np.argmax(tot), tot.shape)
    return int(x), int(y), w, h


def tone_bias(a: np.ndarray, b: np.ndarray, alpha: np.ndarray) -> dict:
    out = {}
    for name, rgb in TONES.items():
        mask = (np.abs(a[..., :3] - np.array(rgb)).max(2) <= 6) & (alpha > 250)
        if mask.sum() < 500:
            continue
        diff = (b[..., :3][mask] - a[..., :3][mask]).mean(0)
        out[name] = {"像素": int(mask.sum()), "平均偏差RGB": [round(float(x), 2) for x in diff],
                     "最大差": int(np.abs(b[..., :3][mask] - a[..., :3][mask]).max())}
    return out


def main() -> None:
    got, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    rows = {}
    for f in sorted(got.glob("*.png")):
        a = np.asarray(Image.open(SRC / f.name).convert("RGBA"), dtype=np.int16)
        b = np.asarray(Image.open(f).convert("RGBA"), dtype=np.int16)
        vis = a[..., 3] > 0
        d = np.abs(a - b)
        d[..., :3] *= vis[..., None]
        x, y, w, h = worst_box(d[..., :3])
        rows[f.name] = {"最大差": int(d.max()), "平均差": round(float(d[vis][:, :3].mean()), 3) if vis.any() else 0,
                        "差>8的像素占比%": round(float((d[..., :3].max(2) > 8)[vis].mean() * 100), 3) if vis.any() else 0,
                        "最难看的一块": [x, y, w, h], "大平面": tone_bias(a, b, a[..., 3])}
        ia, ib = Image.open(SRC / f.name).convert("RGBA"), Image.open(f).convert("RGBA")
        crop = (x, y, x + w, y + h)
        for k in (1, 2):
            ca, cb = ia.crop(crop).resize((w * k * 2, h * k * 2), Image.NEAREST), ib.crop(crop).resize((w * k * 2, h * k * 2), Image.NEAREST)
            sheet = Image.new("RGBA", (ca.width * 2 + 30, ca.height + 30), "#191717")
            sheet.paste(ca, (0, 30), ca)
            sheet.paste(cb, (ca.width + 30, 30), cb)
            font_path = Path("C:/Windows/Fonts/msyh.ttc")
            from PIL import ImageFont
            font = ImageFont.truetype(str(font_path), 16) if font_path.exists() else None
            ImageDraw.Draw(sheet).text((6, 4), f"{f.name}  左：无损   右：BC7   {'原尺寸（每像素放大 2 倍显示）' if k == 1 else '放大两倍（每像素放大 4 倍显示）'}", fill="#f1d59a", font=font)
            sheet.save(out / f"{f.stem}-x{k}.png")
    (out / "bc_compare.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1), encoding="utf-8")
    worst = sorted(rows.items(), key=lambda kv: -kv[1]["差>8的像素占比%"])
    for n, r in worst[:12]:
        print(n, r["最大差"], r["平均差"], r["差>8的像素占比%"], {k: v["平均偏差RGB"] for k, v in r["大平面"].items()})


if __name__ == "__main__":
    main()
