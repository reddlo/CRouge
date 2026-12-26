"""把本线的实物登记到粗刻版母版，保留母版的内法线、凹痕和六版分层。"""

import json
from dataclasses import replace
from html import escape

from parts import HERE, ROOT
import items
from press import LAYERS, WALL, cuts, make, outline, poly, raster, xy


def records():
    catalog = {}
    for path in sorted((ROOT / "data/items").glob("*.json")):
        rows = json.loads(path.read_text("utf-8-sig"))
        for i, row in enumerate(rows, 1):
            key = row["id"]
            if not key.isascii() or not key.isalpha() or not key.islower() or key in catalog:
                raise ValueError(f"{path}:{i} 错误或重复的编号 {key!r}")
            if row["cells"] not in (1, 2, 3) or not row["name"]:
                raise ValueError(f"{path}:{i} {key} 缺少品名或格数错误")
            catalog[key] = row
    return catalog


def register(drawings):
    catalog = records()
    seen = set()
    for obj in drawings:
        row = catalog.get(obj.key, {})
        if obj.key in seen or (obj.label, obj.slots) != (row.get("name"), row.get("cells")):
            raise ValueError(f"data/items 下的 {obj.key} 与画稿品名、格数不符或重复")
        seen.add(obj.key)
    # 母版按登记次序决定凹口，不随局部打包的筛选条件改变。
    items.ALL = tuple(items.BY_KEY.values()) + tuple(drawings)
    items.shell_paths.cache_clear()


def body(obj, tier):
    # 抵消母版按档轮换的偏移，使只登记一组刀痕的物件也始终读第零组。
    data = items.layers(obj, tier, small=True, variant=-min(tier, 2))
    # 母版在实档还会移刀。单独压回同一组原始刀痕，保留旧样的默认走刀。
    marks = cuts(*obj.marks[obj.grade % len(obj.marks)])
    data = data.replace('<g id="cuts">', '<g id="cuts">\n' + marks)
    for layer in LAYERS:
        attr = f'inkscape:groupmode="layer" inkscape:label="{layer}"'
        data = data.replace(f'<g id="{layer}">', f'<g id="{layer}" {attr}>')
    # 展示稿有真实缺口。无痕外沿一同存进墨版，打包时不把示范凹痕烙在干底上。
    outer = outline(poly(obj.shell))
    return data.replace('data-wall="shell"', f'data-wall="shell" data-intact="{outer}"')


def draw(obj):
    hook, mouth = xy(obj.hook), xy(obj.mouth)
    shared = (f'data-kind="item" data-object="{obj.key}" data-name="{escape(obj.label)}" '
              f'data-slots="{obj.slots}" data-hook="{hook}" data-mouth="{mouth}" '
              'xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape"')
    for tier, width in enumerate(WALL):
        attrs = f'{shared} data-tier="{tier}" data-width="{width}"'
        svg = make(body(obj, tier), attrs=attrs)
        image = raster(svg)
        if tier == 0:
            # 落点取中轴末端。有柄或中缝时，仍在正中垂落。
            stripe = image.getchannel("A").crop((510, 0, 515, 1024)).getbbox()
            bottom = stripe[3] if stripe else image.getbbox()[3]
        svg = svg.replace('<svg ', f'<svg data-open="512 {bottom}" ', 1)
        stem = HERE / f"{obj.key}-{tier}"
        stem.with_suffix(".svg").write_text(svg, encoding="utf8", newline="\n")
        image.save(stem.with_suffix(".png"))


def item(key, name, cells, shell, hook, mouth, line, solid, marks, patch, under="", **kw):
    """每件的结构刀沿实物走，调用者指定一组一至三刀。"""
    return items.Item(key, name, cells, shell, hook, mouth, line, solid,
                      (marks,), patch, under, grade=0, **kw)


def reuse(original, key, name, cells, **changes):
    return replace(original, key=key, label=name, slots=cells, **changes)
