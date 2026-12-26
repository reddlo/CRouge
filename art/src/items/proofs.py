"""分批复核源件。校样本地补齐，隔离目录只含本批 SVG 与对应 PNG。"""

import json
import shutil
import tempfile
from pathlib import Path

from parts import HERE, ROOT
import items
import check
from press import raster


def order(drawings):
    """固定母版切口次序，允许其他线的物品表仍在调整。"""
    items.ALL = tuple(items.BY_KEY.values()) + tuple(drawings)
    items.shell_paths.cache_clear()


def validate(drawings, families, allow_renamed=False):
    catalog = {}
    for family in families:
        file = ROOT / "data/items" / f"{family}.json"
        for index, row in enumerate(json.loads(file.read_text("utf-8-sig")), 1):
            catalog.setdefault(row["id"], []).append((row, f"{file}:{index}"))
    seen = set()
    for obj in drawings:
        key = obj.key
        if not key.isascii() or not key.isalpha() or not key.islower() or key in seen:
            raise ValueError(f"画稿编号非法或重复 {key!r}")
        rows = catalog.get(key, [])
        if len(rows) != 1:
            raise ValueError(f"{key} 在选定名单中缺失或重号 {[loc for _, loc in rows]}")
        row, source = rows[0]
        if row["cells"] != obj.slots or obj.slots not in (1, 2, 3):
            raise ValueError(f"{source} {key} 格数与画稿不符")
        if not allow_renamed and obj.label != row["name"]:
            raise ValueError(f"{source} {key} 品名与画稿不符")
        seen.add(key)


def preview(stem):
    svg, png = stem.with_suffix(".svg"), stem.with_suffix(".png")
    if not png.exists() or png.stat().st_mtime_ns < svg.stat().st_mtime_ns:
        raster(svg.read_text("utf8")).save(png)


def inspect(keys, extra=()):
    scratch = HERE / ".scratch"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as tmp:
        folder = Path(tmp)
        stems = [HERE / f"{key}-{tier}" for key in keys for tier in range(4)]
        for stem in [*stems, *extra]:
            dest = folder / stem.relative_to(HERE)
            dest.parent.mkdir(exist_ok=True, parents=True)
            for ext in (".svg", ".png"):
                shutil.copyfile(stem.with_suffix(ext), dest.with_suffix(ext))
        if check.check(folder):
            raise ValueError("母版检查未通过")
