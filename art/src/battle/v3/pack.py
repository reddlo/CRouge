"""战斗零件出图：把 art/src/battle/v3/*.svg 按图层拼成几张贴图，写到 assets/art/battle/v3/；四种块写到 assets/art/blocks/v3/。

每张贴图 = 某个 SVG 里挑出的几层，画布四周各留 PAD 个逻辑单位（防线性过滤在边上切口），
按 SCALE 倍出图（1920×1080 逻辑坐标的 2 倍 = 4K 原尺寸）。程序按「viewBox 左上角 - PAD」摆放。

  PYTHONPATH=art/src/items/.scratch/lib py -3 -X utf8 art/src/battle/v3/pack.py

依赖：resvg-py（同 art/src/items 的安装行）。
"""
import copy
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import resvg_py

ROOT = Path(__file__).resolve().parents[4]
SRC = Path(__file__).resolve().parent
OUT = ROOT / "assets/art/battle/v3"
SCALE = 2
PAD = 4
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)

# 出图名 → (源文件, 取哪几层)。文字层（sign-text、numbers）由程序排，不出。
SHEETS = {
    "plank": ("plank.svg", ["plank", "grain-tip", "grain", "seams", "band-foe", "band-me"]),
    "plank-bare": ("plank.svg", ["plank", "grain", "seams", "band-foe", "band-me"]),
    "support": ("support.svg", ["leg-left", "leg-right", "pivot", "pins"]),
    "bucket-foe-bail": ("bucket-foe.svg", ["bail", "sign"]),
    "bucket-foe-body": ("bucket-foe.svg", ["body", "staves"]),
    "bucket-foe-hoop": ("bucket-foe.svg", ["upper-hoop", "lower-hoop"]),
    "bucket-me-bail": ("bucket-me.svg", ["bail", "sign"]),
    "bucket-me-body": ("bucket-me.svg", ["body", "staves"]),
    "bucket-me-hoop": ("bucket-me.svg", ["upper-hoop", "lower-hoop"]),
    "hook": ("hook.svg", ["hook", "socket"]),
    "nail": ("nail-fixed.svg", ["nail"]),
    "nail-plate": ("nail-fixed.svg", ["plate"]),
    "nail-trail": ("nail-flying.svg", ["trail"]),
}


def layers(src: str, keep: list[str]) -> str:
    tree = ET.parse(SRC / src)
    root = tree.getroot()
    ids = [g.get("id") for g in root]
    missing = [k for k in keep if k not in ids]
    if missing:
        raise SystemExit(f"{src} 缺图层 {missing}（有 {ids}）")
    out = copy.deepcopy(root)
    for g in list(out):
        if g.get("id") not in keep:
            out.remove(g)
    x, y, w, h = (float(v) for v in root.get("viewBox").split())
    out.set("viewBox", f"{x - PAD} {y - PAD} {w + 2 * PAD} {h + 2 * PAD}")
    out.set("width", str((w + 2 * PAD) * SCALE))
    out.set("height", str((h + 2 * PAD) * SCALE))
    return ET.tostring(out, encoding="unicode")


# 四种块：整张原样出（四周 32 透明像素，方、圆 512×512，泥、气 1024×512），给 BlockPrint 读。
BLOCKS = ROOT / "assets/art/blocks/v3"
BLOCK_NAMES = [f"{k}-{i}" for k in ("fang", "yuan", "ni", "qi") for i in (1, 2, 3)]


def blocks() -> None:
    BLOCKS.mkdir(parents=True, exist_ok=True)
    for name in BLOCK_NAMES:
        svg = (SRC / f"{name}.svg").read_text(encoding="utf-8")
        w = int(float(ET.fromstring(svg).get("width")))
        data = bytes(resvg_py.svg_to_bytes(svg_string=svg, width=w, skip_system_fonts=True))
        (BLOCKS / f"{name}.png").write_bytes(data)
    print("blocks", len(BLOCK_NAMES))


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (src, keep) in SHEETS.items():
        svg = layers(src, keep)
        w = int(float(ET.fromstring(svg).get("width")))
        data = bytes(resvg_py.svg_to_bytes(svg_string=svg, width=w, skip_system_fonts=True))
        (OUT / f"{name}.png").write_bytes(data)
        print(name, w)
    blocks()


if __name__ == "__main__":
    sys.exit(main())
