"""名词解释的配图：46 个词条每条一张，按意思直接用 parts/ 里的部件拼，不再借别的图标。

    py -3 -B art/src/marks/v3/words.py           出到 assets/art/marks/words/（192 见方 PNG）和 meta.json，再写对照表
一个部件居中放大；两个部件时主部件靠左上、副部件靠右下。每个部件先垫一圈纸色描边（同 compose.py）。
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from compose import ROOT, halo, part_svg, raster, GAP  # noqa: E402

OUT = ROOT / "assets/art/marks/words"
SIZE = 192

# 词条 → [主部件, 副部件]（副部件可省），每个部件可带 {"rot":…, "flip":True}
WORDS = {
    "桶": ["bucket"], "重量": ["weight"], "金币": ["weight", "dots3"],
    "内侧": ["lever", "dots1"], "中间": ["lever", "dots2"], "外侧": ["lever", "dots3"],
    "方块": ["square"], "圆球": ["ball"], "泥巴": ["goo"], "气泡": ["bubble"],
    "触发": ["burst"], "减速": ["mud"], "封住": ["lid"], "加速": ["lid_open"],
    "快进": ["pour"], "快进过头": ["pour", "spill"], "白白浪费": ["spill", "x"],
    "委托": ["jar", "arrow"], "提前触发": ["burst", "arrow"], "差不多重": ["lever"],
    "倒退": ["pour", {"p": "arrow", "flip": True}], "固定": ["nail"], "攒": ["jar", "landing"],
    "挡板": ["wall"], "尖刺": ["spike"], "防减速": ["shield"], "嘲讽": ["flag"],
    "放进去": ["jar"], "大容量": ["jar", "dots3"], "等级": ["dots3"], "合成升级": ["clamp"],
    "配件": ["cross"], "强化": ["square", "dots3"], "缺陷": ["split"], "木板": ["lever", "square"],
    "水位": ["tide"], "一堆": ["dots2"], "倍数": ["lever", "x"], "推": ["arrow"], "削掉": ["blade"],
    "复制": ["copy"], "吃掉": ["jar", "x"], "正对面": ["link"], "掉水": ["sink"], "放": ["landing"],
    "帮人": ["feather"],
}
ONE = (50, 50, 78)
TWO = [(42, 44, 64), (74, 74, 38)]


def word_svg(parts):
    layers = []
    spots = [ONE] if len(parts) == 1 else TWO
    for spec, (x, y, s) in zip(parts, spots):
        part = spec if isinstance(spec, dict) else {"p": spec}
        k = s / 100
        flip = " scale(-1 1)" if part.get("flip") else ""
        tr = f'translate({x} {y}) scale({k:.4f}){flip} rotate({part.get("rot", 0)})'
        body = part_svg(part["p"])
        layers.append(f'<g transform="{tr}">{halo(body, GAP / k)}{body}</g>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 100 100">'
            + "".join(layers) + "</svg>")


def main():
    terms = json.loads((ROOT / "data/story/terms.json").read_text("utf8"))["terms"]
    missing = [k for k in terms if k not in WORDS]
    extra = [k for k in WORDS if k not in terms]
    if missing or extra:
        sys.exit(f"词条对不上：缺 {missing}，多 {extra}")
    OUT.mkdir(parents=True, exist_ok=True)
    items, names, table = {}, {}, []
    for i, key in enumerate(terms):
        parts = WORDS[key]
        file = f"w{i + 1:02d}.png"
        raster(word_svg(parts)).save(OUT / file)
        ids = [p if isinstance(p, str) else p["p"] for p in parts]
        items[key] = {"file": file, "name": terms[key]["show"], "parts": ids}
        names[terms[key]["show"]] = key
        table.append(f"| {key} | {terms[key].get('pic', '')} | {' + '.join(ids)} | {file} |")
    (OUT / "meta.json").write_text(json.dumps({"names": names, "items": items}, ensure_ascii=False, indent=1), "utf8")
    doc = ["# 名词解释配图对照（46 条）", "", "部件在 art/src/marks/v3/parts/，图出在 assets/art/marks/words/。", "",
           "| 词条 | 图意（terms.json） | 部件 | 图 |", "|---|---|---|---|"] + table
    (ROOT / "docs/design/items/art/words-map.md").write_text("\n".join(doc) + "\n", "utf8")
    print(f"{len(items)} 张，对照表 docs/design/items/art/words-map.md")


if __name__ == "__main__":
    main()
