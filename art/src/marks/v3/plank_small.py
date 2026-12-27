"""木板签在板上画得很小（不到 48 像素）时用的简版：只留主部件，不要底板和垫绿。

    py -3 -B art/src/marks/v3/plank_small.py     出到 assets/art/marks/planks_small/<id>.png（96 见方）
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from compose import ROOT, halo, part_svg, raster, GAP  # noqa: E402

OUT = ROOT / "assets/art/marks/planks_small"


def main():
    rows = [r for r in json.loads((HERE / "marks.json").read_text("utf8")) if r["group"] == "planks"]
    OUT.mkdir(parents=True, exist_ok=True)
    for r in rows:
        part = r["parts"][0]
        k = 0.84
        flip = " scale(-1 1)" if part.get("flip") else ""
        tr = f'translate(50 50) scale({k}){flip} rotate({part.get("rot", 0)})'
        body = part_svg(part["p"])
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 100 100">'
               f'<g transform="{tr}">{halo(body, GAP / k)}{body}</g></svg>')
        raster(svg, 96).save(OUT / f"{r['id']}.png")
    print(len(rows), "张")


if __name__ == "__main__":
    main()
