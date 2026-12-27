"""量物品图的线有多粗，按 1280×720 架上实际显示大小（1 格 71、2 格 151、3 格 231 像素宽）。

用法（仓库根目录）：
  py -3 -B -X utf8 tools/art/lines.py measure [编号 ...]   量 v3 源稿四级，出表 art/src/items/v3/lines/measure.md 和 .json
  （省略编号时量 art/src/items/v3 里所有有四级稿的）

量法：按 pack.py 的同一个画布把四级渲染到成品大小的 4 倍，沿整件剪影外沿每一点往里走，
数连续的墨有多宽，取中位数，就是「外轮廓粗细」；再换算到架上像素。
另外从 svg 里读描边：每条描边的 stroke-width × 自身变换的缩放，分成外轮廓、结构线、细节三档。
"""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "art/src/items/v3"))
import pack  # noqa: E402

SHELF = {1: 71, 2: 151, 3: 231}   # 架上一件的显示宽（1280×720）
OVERSAMPLE = 4
OUT = ROOT / "art/src/items/v3/lines"
AFTER = __import__("os").environ.get("LINES_AFTER") == "1"   # 量打包统一以后的粗细


def shelf_ratio(cells: int) -> float:
    return SHELF[cells] / (cells * 240 - 26)


def outer_width(dry: Image.Image, ink: Image.Image) -> tuple[float, float]:
    """剪影外沿往里数墨，返回 (中位数, 75 分位)，单位是传入图的像素。"""
    s = np.asarray(dry.getchannel("A")) >= 128
    m = np.asarray(ink.getchannel("A")) >= 128
    h, w = s.shape
    inner = np.zeros_like(s)
    inner[1:-1, 1:-1] = s[1:-1, 1:-1] & s[:-2, 1:-1] & s[2:, 1:-1] & s[1:-1, :-2] & s[1:-1, 2:]
    edge = s & ~inner & m
    ys, xs = np.nonzero(edge)
    if len(ys) == 0:
        return 0.0, 0.0
    blur = np.asarray(Image.fromarray((s * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)), dtype=float)
    gy, gx = np.gradient(blur)
    nx, ny = gx[ys, xs], gy[ys, xs]
    norm = np.hypot(nx, ny)
    ok = norm > 1e-3
    ys, xs, nx, ny, norm = ys[ok], xs[ok], nx[ok], ny[ok], norm[ok]
    nx, ny = nx / norm, ny / norm            # 指向剪影里面（亮的一边）
    steps = np.arange(0, 120, 0.5)
    px = np.clip(np.rint(xs[:, None] + nx[:, None] * steps[None, :]).astype(int), 0, w - 1)
    py = np.clip(np.rint(ys[:, None] + ny[:, None] * steps[None, :]).astype(int), 0, h - 1)
    run = m[py, px]
    first_gap = np.argmax(~run, axis=1)
    full = run.all(axis=1)
    first_gap[full] = len(steps)
    width = first_gap * 0.5
    width = width[(width > 0) & ~full]
    if len(width) == 0:
        return 0.0, 0.0
    return float(np.median(width)), float(np.percentile(width, 75))


def scale_of(transform: str) -> float:
    """一串 svg 变换的线性缩放（行列式开方）。"""
    mat = np.eye(3)
    for name, args in re.findall(r"(\w+)\s*\(([^)]*)\)", transform or ""):
        v = [float(x) for x in re.split(r"[\s,]+", args.strip()) if x]
        if name == "scale":
            sx = v[0]
            sy = v[1] if len(v) > 1 else v[0]
            t = np.diag([sx, sy, 1.0])
        elif name == "matrix":
            t = np.array([[v[0], v[2], v[4]], [v[1], v[3], v[5]], [0, 0, 1]])
        elif name == "rotate":
            a = math.radians(v[0])
            t = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
        else:
            t = np.eye(3)
        mat = mat @ t
    return math.sqrt(abs(np.linalg.det(mat[:2, :2])))


def strokes(t: "pack.Tier") -> list[float]:
    """ink 层里每条墨描边的实际宽度（512 坐标）。"""
    out = []
    ink = t.layers.get("ink")
    if ink is None:
        return out

    def walk(el, k, inherited):
        k = k * scale_of(el.get("transform"))
        sw = el.get("stroke-width") or inherited
        stroke = (el.get("stroke") or "").upper()
        if stroke == pack.INK.upper() and sw:
            out.append(float(sw) * k)
        for child in el:
            walk(child, k, sw)

    walk(ink, 1.0, None)
    return out


def measure_item(key: str, cells: int) -> dict:
    ts = pack.tiers(key, pack.SRC)
    pts, _ = pack.anchors(ts, key)
    frame = pack.Frame(cells, ts, pts["open"][0], key)
    ln = frame.lines() if AFTER else None
    size = (frame.width * OVERSAMPLE, frame.height * OVERSAMPLE)
    to_shelf = shelf_ratio(cells) / OVERSAMPLE
    unit = frame.scale * shelf_ratio(cells)          # 512 坐标一个单位在架上多少像素
    rows = []
    for i, t in enumerate(ts):
        dry = t.render({"pad", "belly", "ink"}, frame.view, size, ln)
        ink = t.render({"ink"}, frame.view, size, ln)
        med, p75 = outer_width(dry, ink)
        sw = sorted(strokes(t), reverse=True)
        rows.append({"tier": i, "outer": round(med * to_shelf, 2), "outer75": round(p75 * to_shelf, 2),
                     "stroke_max": round(sw[0] * unit, 2) if sw else None, "n_strokes": len(sw)})
    return {"id": key, "cells": cells, "unit": unit, "frame_scale": frame.scale, "tiers": rows}


def packed_keys() -> list[str]:
    return [k for k in pack.keys_in(pack.SRC)
            if all((pack.SRC / f"{k}-{i}.svg").exists() for i in range(4))
            and (pack.OUT / k / "meta.json").exists()]


def run_measure(keys: list[str]) -> list[dict]:
    cells = pack.cells_table()
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor() as ex:
        res = list(ex.map(_one, [(k, cells[k]) for k in keys]))
    return [r for r in res if r]


def _one(arg):
    key, cells = arg
    try:
        return measure_item(key, cells)
    except SystemExit:
        return None


def write_table(res: list[dict], names: dict[str, str]) -> Path:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"measure{'-after' if AFTER else ''}.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    lines = [f"# 物品外轮廓粗细（架上 1280×720 像素{'，打包统一线宽以后' if AFTER else '，源稿'}）", "",
             "外轮廓 = 剪影外沿往里连续的墨宽，取中位数。描边最大 = svg 里最粗一条墨描边换算到架上。", "",
             "| 格 | 编号 | 名字 | 一级 | 二级 | 三级 | 四级 | 描边最大（四级） | 512 一单位=架上像素 |",
             "|---|---|---|---|---|---|---|---|---|"]
    for r in sorted(res, key=lambda r: (r["cells"], -r["tiers"][3]["outer"])):
        t = r["tiers"]
        lines.append(f"| {r['cells']} | `{r['id']}` | {names.get(r['id'], '')} | "
                     + " | ".join(f"{x['outer']:.1f}" for x in t)
                     + f" | {t[3]['stroke_max'] if t[3]['stroke_max'] is not None else '—'} | {r['unit']:.3f} |")
    lines += ["", "## 按格数汇总（四级外轮廓）", ""]
    for c in (1, 2, 3):
        v = [r["tiers"][3]["outer"] for r in res if r["cells"] == c]
        if v:
            lines.append(f"- {c} 格 {len(v)} 件：最细 {min(v):.1f}，中位 {float(np.median(v)):.1f}，最粗 {max(v):.1f}")
    path = OUT / f"measure{'-after' if AFTER else ''}.md"
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return path


def item_names() -> dict[str, str]:
    names = {}
    for f in sorted((ROOT / "data/items").glob("*.json")):
        for it in json.loads(f.read_text(encoding="utf-8")):
            if isinstance(it, dict) and "id" in it:
                names.setdefault(it["id"], it["name"])
    return names


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("action", choices=["measure"])
    ap.add_argument("names", nargs="*")
    ap.add_argument("--after", action="store_true", help="量打包统一线宽以后的粗细，表写成 measure-after")
    a = ap.parse_args()
    if a.after:
        import os
        os.environ["LINES_AFTER"] = "1"
        global AFTER
        AFTER = True
    keys = a.names or packed_keys()
    res = run_measure(keys)
    print(write_table(res, item_names()).relative_to(ROOT))


if __name__ == "__main__":
    main()
