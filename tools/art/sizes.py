"""量物品图各级在格子框里占多大，出表（打包后的 png，可以拿两个目录比改前改后）。

用法（仓库根目录）：
  py -3 -B -X utf8 tools/art/sizes.py [--before 目录] [--after 目录] [--out 文件]
  默认 after = assets/art/items，before 不给就只出一列。
格子框：宽 240×格数−26，高 436（物品成品画布的上限）。
- 长边：这一级不透明外框的宽、高各占格子框宽、高的比例，取大的那个。
- 面积：不透明像素占格子框面积的比例；斜长的件长边看着大、其实空，看这一栏。
- 一比四：一级的「长边/四级长边」和「面积开方/四级面积开方」里小的那个（打包时一级不到 0.85 就放大）。
"""
from __future__ import annotations

import argparse
import json
import math
import re
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def names() -> dict[str, str]:
    out = {}
    for f in sorted((ROOT / "data/items").glob("*.json")):
        for it in json.loads(f.read_text(encoding="utf-8")):
            if isinstance(it, dict) and "id" in it:
                out.setdefault(it["id"], it["name"])
    return out


def order() -> dict[str, int]:
    res = {}
    for line in (ROOT / "docs/design/items/art/order.md").read_text(encoding="utf-8").splitlines():
        m = re.match(r"^\| (\d+) \| `(\w+)`", line)
        if m:
            res[m.group(2)] = int(m.group(1))
    return res


def measure(folder: Path, key: str):
    meta = folder / key / "meta.json"
    if not meta.exists():
        return None
    cells = json.loads(meta.read_text(encoding="utf-8"))["cells"]
    W, H = cells * 240 - 26, 436
    rows = []
    for t in range(4):
        p = folder / key / f"{t}.png"
        if not p.exists():
            return None
        a = Image.open(p).getchannel("A")
        box = a.getbbox() or (0, 0, 0, 0)
        bw, bh = box[2] - box[0], box[3] - box[1]
        area = a.point(lambda v: 255 if v >= 128 else 0).histogram()[255]
        rows.append((max(bw / W, bh / H), area / (W * H)))
    l4, a4 = rows[3][0] or 1, rows[3][1] or 1
    rel = min(rows[0][0] / l4, math.sqrt(rows[0][1] / a4))
    return {"cells": cells, "long": [r[0] for r in rows], "area": [r[1] for r in rows], "rel1": rel}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--before", type=Path)
    ap.add_argument("--after", type=Path, default=ROOT / "assets/art/items")
    ap.add_argument("--out", type=Path, default=ROOT / "art/src/items/v3/sizes/measure.md")
    a = ap.parse_args()
    nm, od = names(), order()
    keys = sorted((p.name for p in a.after.iterdir() if (p / "meta.json").exists()), key=lambda k: od.get(k, 999))
    lines = ["# 物品各级占格子框多大", "",
             "格子框：宽 240×格数−26、高 436。长边、面积都是占格子框的比例；一比四是一级相对四级的大小（长边比和面积开方比里小的那个）。"
             + ("左边改前、右边改后。" if a.before else ""), "",
             "| 次序 | 编号 | 名字 | 格 | 长边 一/二/三/四级 | 面积 一/四级 | 一比四 |" + (" 改后长边 | 改后面积 一/四级 | 改后一比四 |" if a.before else ""),
             "|---|---|---|---|---|---|---|" + ("---|---|---|" if a.before else "")]
    small = []
    for k in keys:
        after = measure(a.after, k)
        if not after:
            continue
        cols = []
        for m in ([measure(a.before, k)] if a.before else []) + [after]:
            if not m:
                cols.append("— | — | —")
                continue
            cols.append(" / ".join(f"{v:.2f}" for v in m["long"]) + f" | {m['area'][0]:.2f} / {m['area'][3]:.2f} | {m['rel1']:.2f}")
        if after["rel1"] < 0.84:
            small.append(k)
        lines.append(f"| {od.get(k, '')} | `{k}` | {nm.get(k, '')} | {after['cells']} | " + " | ".join(cols) + " |")
    lines += ["", f"一比四还不到 0.84 的：{len(small)} 件" + (f"（{'、'.join(nm.get(k, k) for k in small)}）" if small else "")]
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(a.out)


if __name__ == "__main__":
    main()
