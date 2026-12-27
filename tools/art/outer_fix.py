"""把源稿里画在外沿的结构线、细节线改成外轮廓那一档（stroke-width 26）。

用法（仓库根目录）：
  py -3 -B -X utf8 tools/art/outer_fix.py [--dry] 编号 ...

做法：每一级把 pad、belly、ink 一起渲染，取剪影最外一圈（往里 6 像素，按 1024 画布）。
ink 层里每条结构线（11 到 20，细节线不动：鱼线、绳子这类本来就细），关掉它再渲染一次，差出来的像素就是这条线自己的；
这些像素有四成以上落在最外一圈里，就算外沿线，stroke-width 改成 26。改的是源稿，原文件先备份到 .scratch/outer_fix/。
"""
from __future__ import annotations

import argparse
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "art/src/items/v3"))
import pack  # noqa: E402

BACKUP = ROOT / ".scratch/outer_fix"
RING = 6          # 最外一圈的宽度（1024 画布像素）
SHARE = 0.55      # 一条线有多少落在最外一圈才算外沿


def alpha(t: "pack.Tier") -> np.ndarray:
    return np.asarray(t.render({"pad", "belly", "ink"}).getchannel("A")) >= 128


def ring(sil: np.ndarray) -> np.ndarray:
    img = Image.fromarray((sil * 255).astype(np.uint8))
    inner = np.asarray(img.filter(ImageFilter.MinFilter(2 * RING + 1))) >= 128
    return sil & ~inner


def candidates(t: "pack.Tier"):
    ink = t.layers.get("ink")
    out = []

    def walk(el, sw, stroke):
        sw = el.get("stroke-width", sw)
        stroke = el.get("stroke", stroke)
        if pack.tag(el) in pack.SHAPES and (stroke or "").upper() == pack.INK.upper() and sw and 11 <= float(sw) < 20:
            out.append(el)
        for c in el:
            walk(c, sw, stroke)

    if ink is not None:
        walk(ink, None, None)
    return out


def fix_tier(path: Path, dry: bool) -> list[str]:
    t = pack.Tier(path)
    full = alpha(t)
    edge = ring(full)
    changed = []
    for el in candidates(t):
        keep = el.get("stroke")
        el.set("stroke", "none")
        without = alpha(t)
        el.set("stroke", keep) if keep is not None else el.attrib.pop("stroke")
        own = full & ~without
        n = int(own.sum())
        if n == 0:
            continue
        share = float((own & edge).sum()) / n
        if share >= SHARE:
            changed.append(f"{el.get('stroke-width') or '继承'}→26（外沿占 {share:.0%}）")
            el.set("stroke-width", "26")
    if changed and not dry:
        BACKUP.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, BACKUP / path.name)
        t_tree = pack.ET.ElementTree(t.root)
        t_tree.write(path, encoding="unicode", xml_declaration=False)
    return changed


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("names", nargs="+")
    ap.add_argument("--dry", action="store_true", help="只报不改")
    a = ap.parse_args()
    for key in a.names:
        for i in range(4):
            path = pack.SRC / f"{key}-{i}.svg"
            got = fix_tier(path, a.dry)
            print(f"{key}-{i}: {len(got)} 条", "；".join(got))


if __name__ == "__main__":
    main()
