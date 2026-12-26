"""在仓库根目录运行 py -3 -B art/src/items/build.py all 或 check。"""

import argparse
from concurrent.futures import ThreadPoolExecutor

from parts import HERE, save_plate
from carve import draw
import proofs
import engine
import gun
import luo
import yi
import bie
import pack
import sheets
import verify

ART = gun.ART + luo.ART + yi.ART + bie.ART


def parallel(fn, vals):
    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(fn, vals))


def checks(keys, selected):
    extra = [HERE / "sheets/parts"]
    extra.extend(HERE / "sheets" / f"{i // 12 + 1:02}" / "sheet" for i in range(0, len(keys), 12))
    proofs.inspect(keys, extra)
    sheets.verify(keys)
    parallel(verify.verify_key, selected)
    verify.collisions(keys)
    print("源与成品逐像素一致，四档结构、开口、吊点、遮罩通过", len(selected), "件")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["all", "draw", "pack", "check", "sheets"])
    parser.add_argument("ids", nargs="*", help="只重做指定物品，省略则处理已登记全表")
    parser.add_argument("--skip-engine", action="store_true", help="已有导入配置时只更新图")
    args = parser.parse_args()
    # 首版保留验收时的题名和登记次序，物品线后续改名仍按编号和格数对接。
    for family in (gun, luo, yi, bie):
        proofs.validate(family.ART, [family.__name__], allow_renamed=True)
    proofs.order(ART)
    keys = [i.key for i in ART]
    selected = args.ids or keys
    if set(selected) - set(keys) or len(set(selected)) != len(selected):
        parser.error(f"编号未登记或重复 {selected}")
    if args.action in ("draw", "all"):
        parallel(draw, [obj for obj in ART if obj.key in selected])
    if args.action != "pack":
        parallel(proofs.preview, [HERE / f"{key}-{i}" for key in keys for i in range(4)])
    if args.action in ("sheets", "all", "draw"):
        save_plate()
        sheets.batches(keys)
    if args.action in ("pack", "all"):
        parallel(pack.pack, selected)
    if args.action in ("pack", "all", "check") and not args.skip_engine:
        engine.verify(selected, args.action != "check")
    if args.action in ("check", "all"):
        checks(keys, selected)


if __name__ == "__main__":
    main()
