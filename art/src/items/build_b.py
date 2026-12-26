"""按批出图。例：py -3 -B art/src/items/build_b.py 1，校样留本机。"""

import argparse
from parts import HERE
import build
import carve
import proofs
import engine
import pack
import sheets
import verify
import yi_b
import bie_b
import ding
import lao
import bridge_items2

FAMILIES = {"yi": yi_b, "bie": bie_b, "ding": ding, "lao": lao, "bridge-items2": bridge_items2}


def catalog():
    art = tuple(obj for module in FAMILIES.values() for obj in module.ART)
    proofs.validate(art, FAMILIES)
    proofs.order(build.ART + art)
    return art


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
    folder = HERE / "sheets" / label
    proofs.inspect(keys, [folder / "sheet"])
    sheets.verify_blind(folder, keys)
    if args.preview:
        return
    build.parallel(pack.pack, keys)
    engine.verify(keys, update=True)
    build.parallel(verify.verify_key, keys)
    verify.collisions(sorted(f.name for f in pack.OUT.iterdir() if (f / "0.png").exists()))


if __name__ == "__main__":
    main()
