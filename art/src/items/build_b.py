"""按批出图。例：py -3 -B art/src/items/build_b.py 1，校样留本机。"""

import argparse
import json
import shutil
import tempfile
from pathlib import Path

from parts import HERE, ROOT
import build
import carve
import check
import engine
import items
import pack
import sheets
import verify
import yi_b
import bie_b

FAMILIES = {"yi": yi_b, "bie": bie_b}


def catalog():
    # 各线合并前其他族可能仍在改编号。仅登记本线，保留最初 34 件的凹口次序。
    art = []
    seen = {a.key for a in build.ART}
    for family, module in FAMILIES.items():
        path = ROOT / f"data/items/{family}.json"
        rows = json.loads(path.read_text("utf-8-sig"))
        for obj in module.ART:
            matches = [r for r in rows if r["id"] == obj.key]
            if len(matches) != 1 or obj.key in seen:
                raise ValueError(f"{path} 缺少或重复 {obj.key}")
            if (matches[0]["name"], matches[0]["cells"]) != (obj.label, obj.slots):
                raise ValueError(f"{path} 品名或格数与原稿不符 {obj.key}")
            seen.add(obj.key)
            art.append(obj)
    items.ALL = tuple(items.BY_KEY.values()) + build.ART + tuple(art)
    items.shell_paths.cache_clear()
    return art


def inspect(keys, folder):
    with tempfile.TemporaryDirectory(dir=HERE / ".scratch") as tmp:
        for key in keys:
            for tier in range(4):
                for ext in ("svg", "png"):
                    shutil.copyfile(HERE / f"{key}-{tier}.{ext}", Path(tmp) / f"{key}-{tier}.{ext}")
        shutil.copytree(folder, Path(tmp) / "sheet")
        if check.check(Path(tmp)):
            raise ValueError("本批母版检查未通过")
    sheets.verify_blind(folder, keys)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("batch", type=int)
    parser.add_argument("--preview", action="store_true")
    args = parser.parse_args()
    art = catalog()
    batch = art[(args.batch - 1) * 12:args.batch * 12]
    if not batch or args.batch < 1:
        parser.error("批号不存在")
    keys = [obj.key for obj in batch]
    label = f"b-{args.batch:02}"
    (HERE / ".scratch").mkdir(exist_ok=True)
    build.parallel(carve.draw, batch)
    sheets.write(keys, label)
    inspect(keys, HERE / "sheets" / label)
    if args.preview:
        return
    build.parallel(pack.pack, keys)
    engine.verify(keys, update=True)
    build.parallel(verify.verify_key, keys)
    verify.collisions(sorted(f.name for f in pack.OUT.iterdir() if (f / "0.png").exists()))


if __name__ == "__main__":
    main()
