"""只读交付目录，查漏图、名单、支点和动画过程中的对白位。不重画、不导入。"""

import argparse
import json
from math import floor
from pathlib import Path

from portraits import CAST, MOODS, OUT, ROOT, SIZE
from PIL import Image
from handles import BENDS, MASTER
from neighbors import PEOPLE
from stage import CAPTIONS
import check


def read(path):
    return json.loads(path.read_text("utf8"))


def inventory(home, wanted, shape):
    files = set(home.rglob("*.png"))
    missing, extras = wanted - files, files - wanted
    check.expect(not missing and not extras, f"{home} 少 {missing}，多 {extras}")
    imports = set(home.rglob("*.png.import"))
    check.expect(imports == {p.with_suffix(".png.import") for p in wanted}, f"{home} 导入文件没配齐")
    for path in wanted:
        with Image.open(path) as picture:
            check.expect(picture.mode == "RGBA" and picture.size == shape, f"{path} 尺寸或通道错误")
        entry = path.with_suffix(".png.import").read_text("utf8")
        check.expect("mipmaps/generate=true" in entry and
                     "res://" + path.relative_to(ROOT).as_posix() in entry, f"{path} 导入设置错误")
    print(f"{home.name} 共 {len(files)} 张，路径、尺寸、多级贴图登记吻合")


def people(data):
    db = read(OUT / "meta.json")
    names = {r.name: r.key for r in CAST} | {n: k for n, k, _ in PEOPLE} | {"提手": "tishou"}
    bends = {n: v[0] for n, v in BENDS.items()}
    check.expect(db["names"] == names and set(db["poses"]) == set(names.values()), "立绘名字错位")
    check.expect(db["size"] == [SIZE, SIZE], "立绘尺寸登记错误")
    check.expect({r["id"] for r in read(data / "handles.json")} == set(bends.values()), "弯法 ID 已换")
    wanted = {r.key: set(MOODS.values()) for r in CAST}
    wanted.update({key: {"idle", "eager", "upset"} for _, key, _ in PEOPLE})
    wanted["tishou"] = set(bends.values()) | {v[0] for v in MASTER.values()}
    files = set()
    for k, states in wanted.items():
        check.expect(set(db["poses"][k]) == states, f"{k} 状态不全")
        for tag in states:
            path = OUT / k / f"{tag}.png"
            record = db["poses"][k][tag]
            with Image.open(path) as pic:
                check.expect(pic.getpixel(tuple(record["anchor"]))[3] >= 128, f"{path} 支点悬空")
                check.expect(list(pic.getbbox()) == record["bounds"], f"{path} 边界错位")
            files.add(path)
    inventory(OUT, files, (SIZE, SIZE))


def places():
    home = ROOT / "assets/art/scenes"
    db = read(home / "meta.json")
    daily = ("shaichang", "dangzhong", "shuikou", "banfeng", "fengkoujia")
    final = ("settle", "moved", "household", "tonight", "flat")
    keys = {name + tag for name in daily for tag in ("", "-late")} | {"title", "night8_eve"}
    keys.update("ending_" + name for name in final)
    check.expect(set(db["scenes"]) == keys, "场景名单错误")
    check.expect(db["layer_order"] == ["-sky", "-water", ""] and db["captions"] == CAPTIONS,
                 "场景层序或共用对白位错误")
    check.expect(db["fixed_plank"] == [2076, 1212, 3680, 1212], "远板移位")
    x, y, w, h = CAPTIONS
    paths = set()
    for key, row in db["scenes"].items():
        for suffix in db["layer_order"]:
            top, bottom = y, y + h
            if suffix == "-sky":
                top = floor(y / max(row["sky_scale_y"]))
            if suffix == "-water":
                top -= max(row["water_dy"])
                bottom -= min(row["water_dy"])
            path = home / f"{key}{suffix}.png"
            with Image.open(path) as image:
                check.expect(image.crop((x, top, x + w, bottom)).getbbox() is None, f"{path} 挡住对白")
            paths.add(path)
    inventory(home, paths, (3840, 2160))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=ROOT / "data/systems")
    parser.add_argument("--group", choices=("all", "actors", "views"), default="all")
    args = parser.parse_args()
    if args.group in ("actors", "all"):
        people(args.data)
    if args.group in ("views", "all"):
        places()


if __name__ == "__main__":
    main()
