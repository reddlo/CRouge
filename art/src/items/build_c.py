"""分批制版。py -3 -B art/src/items/build_c.py 1 [draw|pack|check|all]。

批号 1 到 9。未整合新物品表的工作树用 --data 指向新版 data/items。
只验收用 check，缺少的校样从 SVG 临时生成。新增或修改画稿用 all。
"""

import argparse
import json
import shutil
import tempfile
from pathlib import Path

from parts import HERE, ROOT, raster
from build import parallel
import carve
import check
import engine
import items
import pack
import sheets
import verify
import tao
import shao
import zan
import bridge_items3

# 后换号的五件归回各族，保持出图次序及母版的示范凹痕不变。
DEFERRED = [shao.songshuiguan, zan.zhaolingwan, zan.musheng, bridge_items3.nidou, bridge_items3.yaopen]
FAMILIES = (tao.ART, shao.ART, zan.ART, bridge_items3.ART)
ART = [obj for family in FAMILIES for obj in family if obj not in DEFERRED] + DEFERRED
TABLES = ("tao", "shao", "zan", "bridge-items3")


def register(folder, batch):
    # 仅登记 C 线。其他线尚在换号，不依赖整库能通过校验。
    catalog = {}
    for filename, family in zip(TABLES, FAMILIES, strict=True):
        path = folder / (filename + ".json")
        rows = json.loads(path.read_text("utf-8-sig"))
        mismatch = {obj.key for obj in family} ^ {row["id"] for row in rows}
        if mismatch:
            raise ValueError(f"{path} 画稿与表格编号不一致 {sorted(mismatch)}，请检查 --data")
        for num, obj in enumerate(rows, 1):
            if obj["id"] in catalog:
                raise ValueError(f"{path}:{num} 重号 {obj['id']}")
            catalog[obj["id"]] = obj
    if len({obj.key for obj in ART}) != len(ART):
        raise ValueError("画稿重号")
    for obj in batch:
        data = catalog.get(obj.key, {})
        if (obj.label, obj.slots) != (data.get("name"), data.get("cells")):
            raise ValueError(f"{obj.key} 编号、品名或占格不符")
    items.ALL = tuple(items.BY_KEY.values()) + tuple(ART)
    items.shell_paths.cache_clear()


def validate(keys, name):
    # 1024 校样不入库，在干净检出上仅补当前批缺的校样。
    for key in keys:
        for tier in range(4):
            path = HERE / f"{key}-{tier}.png"
            if not path.exists():
                raster(path.with_suffix(".svg").read_text("utf8")).save(path)
    with tempfile.TemporaryDirectory(dir=HERE / ".scratch") as temp:
        folder = Path(temp)
        for key in keys:
            for tier in range(4):
                for ext in ("svg", "png"):
                    shutil.copy(HERE / f"{key}-{tier}.{ext}", folder)
        shutil.copytree(HERE / "sheets" / name, folder / name)
        if check.check(folder):
            raise ValueError(f"{name} 母版检查失败")
    sheet = HERE / "sheets" / name
    if (sheet / "sheet.svg").read_text("utf8") != sheets.sheet(keys):
        raise ValueError(f"{name} 总览与原图不一致")
    sheets.verify_blind(sheet, keys)
    verify.collisions(sorted(p.parent.name for p in pack.OUT.glob("*/0.png")))
    for key in keys:
        verify.fixed_layers(key)
        folder = pack.OUT / key
        stats = json.loads((folder / "meta.json").read_text("utf8"))
        for tier in range(4):
            verify.check_mask(folder, stats, tier)
    print(name, "四档固定层、吊点及遮罩通过")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("batch", type=int)
    parser.add_argument("action", nargs="?", default="all", choices=["draw", "pack", "check", "all"])
    parser.add_argument("--data", type=Path, default=ROOT / "data/items")
    args = parser.parse_args()
    batch = ART[12 * (args.batch - 1):12 * args.batch]
    if not batch:
        parser.error("未登记批次")
    register(args.data, batch)
    name = f"c-{args.batch:02}"
    keys = [obj.key for obj in batch]
    (HERE / ".scratch").mkdir(exist_ok=True)
    if args.action in ("all", "draw"):
        parallel(carve.draw, batch)
        sheets.write(keys, name)
    if args.action in ("all", "pack"):
        parallel(pack.pack, keys)
        engine.verify(keys, True)
    if args.action in ("all", "check"):
        validate(keys, name)


if __name__ == "__main__":
    main()
