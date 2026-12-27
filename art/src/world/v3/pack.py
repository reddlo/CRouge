"""居民图（v3 平涂）交稿检查、出图、盲认拼图。仓库根目录运行：

    py -3 -B art/src/world/v3/pack.py check [编号 ...]            只检查，不写
    py -3 -B art/src/world/v3/pack.py pack  [编号 ...] [--engine]  检查并出成品到 assets/art/characters/<编号>/，改 meta.json
    py -3 -B art/src/world/v3/pack.py blind 批名 [编号 ...] [--black] [--seed N]
                                                                  盲认拼图：各位各状态混在一起打乱，只标数字
    都可加 --src 目录（源稿，默认 art/src/world/v3）、--out 目录（成品，默认 assets/art/characters）。
    省略编号就是 src 里有源稿的全部居民。

源稿：<src>/<编号>-<状态>.svg，512 见方，透明底。说明见 docs/design/characters/art.md。
- 分层 pad（垫色）、ink（墨）、cuts（刀口），belly（肚子）只有浅浅、大口袋、澄水瓶三位要交，别人不交或留空。
- 根节点 data-anchor="x y"（支点，512 坐标；同一位各状态必须一样）、data-facing（left、right、front）。
- 只用墨、纸、垫色甲、垫色乙四色，不画水；线宽只许 26、16、8 三档。
成品：<状态>.png 1440 见方（pad、belly、ink、cuts 全叠），有肚子的另出 <状态>-belly.png（肚子遮罩，同物品）。
meta.json 的 poses[编号][状态] 写 facing、anchor、bounds（1440 像素），有肚子的加 belly [上沿, 下沿]。
检查：颜色、分层、支点、朝向、线宽、毛边、肚子占比；64 像素涂黑重合度——同一位各状态两两不超过 0.80，
不同居民平常态两两不超过 0.70，和物品一级不超过 0.85。
依赖：Pillow、resvg-py（同 art/src/items 的安装行）。
"""

import argparse
import hashlib
import itertools
import json
import random
import re
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "art/src/items/v3"))
import pack as items  # noqa: E402  物品那套的读稿、栅格、剪影、毛边检查，原样复用

OUT = ROOT / "assets/art/characters"
SIZE = 1440
SCALE = SIZE / 512
LEADS = ("dianzi", "yidui", "daodao", "qianqian", "fengkou")
STATES = {k: ["idle", "eager", "upset", "lie", "farewell"] for k in LEADS}
STATES["dianzi"] = STATES["dianzi"] + ["rest"]          # 歇着，结局用（统筹 12-27）
OTHERS = ("shailiangtian", "xiangdehen", "gedai", "chengzhe", "louwang", "guotang", "meichai", "yiduzi",
          "nazhene", "zhanguang", "diandian", "biehuang", "liangpian", "aigeer", "xianyazhe")
STATES.update({k: ["idle", "eager", "upset"] for k in OTHERS})
BELLY = {"qianqian", "chengzhe", "biehuang"}
FACINGS = {"left", "right", "front"}
WIDTHS = {26.0, 16.0, 8.0}
SAME_IOU, PEOPLE_IOU, ITEM_IOU = 0.80, 0.70, 0.85
BELLY_MIN = 0.30


class Pose(items.Tier):
    """一个状态的源稿。"""

    def problems(self, key):
        out = [p for p in super().problems() if not p.startswith("缺层")]
        need = ["pad", "ink", "cuts"] + (["belly"] if key in BELLY else [])
        missing = [n for n in need if n not in self.layers]
        if missing:
            out.append(f"缺层 {missing}")
        if key not in BELLY and "belly" in self.layers and self.render({"belly"}).getchannel("A").getbbox():
            out.append("不该交肚子（只有浅浅、大口袋、澄水瓶有）")
        if self.point("anchor") is None:
            out.append("没写 data-anchor")
        if (self.root.get("data-facing") or "") not in FACINGS:
            out.append(f"data-facing 要是 left、right、front，现在是 {self.root.get('data-facing')!r}")
        for el in self.root.iter():
            raw = el.get("stroke-width") or "".join(re.findall(r"stroke-width\s*:\s*([\d.]+)", el.get("style") or ""))
            if raw and float(raw) not in WIDTHS:
                out.append(f"线宽 {raw} 不在 26、16、8 三档里")
        return sorted(set(out))

    def images(self):
        size = (SIZE, SIZE)
        full = self.render({"pad", "belly", "ink", "cuts"}, size=size)
        belly = self.render({"belly"}, size=size).getchannel("A")
        ink = self.render({"ink"}, size=size).getchannel("A")
        mask = Image.new("RGBA", size, "white")
        mask.putalpha(ImageChops.subtract(belly, ink))
        return full, mask


def keys_in(src):
    return sorted({p.stem.rsplit("-", 1)[0] for p in src.glob("*-*.svg")} & set(STATES))


def solid(pic):
    return pic.getchannel("A").point(lambda v: 255 if v >= 128 else 0).histogram()[255]


def build(key, src):
    """读一位的全部状态，返回 (成品表, meta 表, 问题表, 剪影表)。"""
    problems, files, poses, sils = [], {}, {}, {}
    paths = {s: src / f"{key}-{s}.svg" for s in STATES[key]}
    missing = [s for s, p in paths.items() if not p.exists()]
    if missing:
        problems.append(f"缺状态 {missing}")
    anchors = set()
    for state, path in paths.items():
        if not path.exists():
            continue
        pose = Pose(path)
        problems += [f"{state}：{p}" for p in pose.problems(key)]
        full, mask = pose.images()
        problems += [f"{state}：{p}" for p in items.edge_problems(full)]
        box = full.getchannel("A").getbbox()
        if not box:
            problems.append(f"{state}：空图")
            continue
        anchor = pose.point("anchor") or (256, 512)
        anchors.add(anchor)
        meta = {"facing": pose.root.get("data-facing") or "", "anchor": [round(v * SCALE) for v in anchor],
                "bounds": list(box)}
        files[f"{state}.png"] = full
        if key in BELLY:
            extent = mask.getbbox()
            share = solid(mask) / max(1, solid(full))
            if not extent or share < BELLY_MIN:
                problems.append(f"{state}：肚子只占 {share:.0%}，要三成以上")
            meta["belly"] = [extent[1], extent[3]] if extent else [0, 0]
            files[f"{state}-belly.png"] = mask
        poses[state] = meta
        sils[state] = items.silhouette(full)
    if len(anchors) > 1:
        problems.append(f"各状态支点不一样：{sorted(anchors)}")
    for a, b in itertools.combinations(sils, 2):
        v = items.iou(sils[a], sils[b])
        if v > SAME_IOU:
            problems.append(f"{a} 和 {b} 64 像素涂黑分不开（重合 {v:.2f}）")
    return files, poses, problems, sils


def others_idle(out, skip):
    """别的居民现在的平常态（没有新稿的用 assets 里的旧图）。"""
    res = {}
    for key in STATES:
        path = out / key / "idle.png"
        if key not in skip and path.exists():
            with Image.open(path) as pic:
                res[key] = items.silhouette(pic.convert("RGBA"))
    return res


def item_sils():
    res = {}
    for path in sorted((ROOT / "assets/art/items").glob("*/0.png")):
        with Image.open(path) as pic:
            res[path.parent.name] = items.silhouette(pic.convert("RGBA"))
    return res


def cross(results, out):
    problems = []
    idle = {k: r[3]["idle"] for k, r in results.items() if "idle" in r[3]}
    old = others_idle(out, set(idle))
    for a, b in itertools.combinations(sorted(idle), 2):
        v = items.iou(idle[a], idle[b])
        if v > PEOPLE_IOU:
            problems.append(f"{a} 和 {b} 平常态涂黑分不开（重合 {v:.2f}）")
    for a in idle:
        for b, sil in old.items():
            v = items.iou(idle[a], sil)
            if v > PEOPLE_IOU:
                problems.append(f"{a} 和 {b}（旧图）平常态涂黑分不开（重合 {v:.2f}）")
        for b, sil in item_sils().items():
            v = items.iou(idle[a], sil)
            if v > ITEM_IOU:
                problems.append(f"{a} 平常态和物品 {b} 涂黑撞了（重合 {v:.2f}）")
    return problems


def write(results, out):
    meta_path = out / "meta.json"
    meta = json.loads(meta_path.read_text("utf8"))
    meta.setdefault("states", {}).setdefault("歇着", "rest")
    for key, (files, poses, _, _) in results.items():
        folder = out / key
        folder.mkdir(parents=True, exist_ok=True)
        for name, pic in files.items():
            pic.save(folder / name)
        meta.setdefault("poses", {}).setdefault(key, {}).update(poses)
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=1) + "\n", "utf8", newline="\n")


def engine(keys, out):
    godot = items.__dict__.get("GODOT") or "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
    if out != OUT:
        print("--engine 只验 assets/art/characters，试通目录跳过")
        return
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--import"], cwd=ROOT, capture_output=True, timeout=1800)
    r = subprocess.run([godot, "--headless", "--path", str(ROOT), "-s", "res://art/src/items/v3/tex_check.gd", "--",
                        *[f"dir:res://assets/art/characters/{k}" for k in keys]],
                       cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=1200)
    lines = [line for line in r.stdout.splitlines() if line.startswith("TEX_")]
    print("\n".join(lines[-5:]))
    if r.returncode or not any(line.startswith("TEX_OK") for line in lines):
        raise SystemExit("游戏里加载的居民图和 assets 里的 png 对不上")


def run(keys, src, out, do_write, do_engine):
    results, bad = {}, 0
    for key in keys:
        files, poses, problems, sils = build(key, src)
        results[key] = (files, poses, problems, sils)
    xs = cross(results, out)
    for key, (_, _, problems, _) in results.items():
        mine = problems + [p for p in xs if p.startswith(key + " ")]
        if mine:
            bad += 1
            print("退回", key, "；".join(mine))
        else:
            print("通过", key)
    print(f"{len(keys)} 位，{bad} 位有问题")
    if do_write and not bad:
        write(results, out)
        print("已写入", out)
        if do_engine:
            engine(keys, out)
    elif do_write:
        print("有问题，没写")
    return bad


# ---------- 盲认拼图 ----------

BIG, SMALL, PAD = 300, 64, 28
BG = (233, 230, 222, 255)


def picture(key, state, src, out):
    svg = src / f"{key}-{state}.svg"
    if svg.exists():
        return Pose(svg).images()[0]
    png = out / key / f"{state}.png"
    if not png.exists():
        raise SystemExit(f"{key} 没有 {svg.name}，也没有 {png}")
    return Image.open(png).convert("RGBA")


def fit(pic, side):
    box = pic.getchannel("A").getbbox()
    crop = pic.crop(box)
    k = side / max(crop.size)
    small = crop.resize((max(1, round(crop.width * k)), max(1, round(crop.height * k))), Image.LANCZOS)
    tile = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    tile.paste(small, ((side - small.width) // 2, (side - small.height) // 2), small)
    return tile


def black(pic):
    a = pic.getchannel("A")
    out = Image.new("RGBA", pic.size, (24, 25, 38, 255))
    out.putalpha(a.point(lambda v: 255 if v >= 128 else 0))
    return out


def blind(name, keys, src, out, seed, with_black):
    pairs = [(k, s) for k in keys for s in STATES[k] if (src / f"{k}-{s}.svg").exists() or (out / k / f"{s}.png").exists()]
    seed = seed if seed is not None else int(hashlib.md5(name.encode()).hexdigest()[:8], 16)
    random.Random(seed).shuffle(pairs)
    cols = 6
    cell_w, cell_h = BIG + SMALL + PAD * 3, BIG + PAD * 2
    rows = -(-len(pairs) // cols)
    try:
        font = ImageFont.truetype("C:/Windows/Fonts/msyhbd.ttc", 30)
    except OSError:
        font = ImageFont.load_default()
    folder = HERE / "blind" / name
    folder.mkdir(parents=True, exist_ok=True)
    answers = {}
    for tag, conv in [("sheet", lambda p: p)] + ([("sheet-black", black)] if with_black else []):
        canvas = Image.new("RGBA", (cols * cell_w, rows * cell_h), BG)
        draw = ImageDraw.Draw(canvas)
        for i, (k, s) in enumerate(pairs):
            x, y = (i % cols) * cell_w + PAD, (i // cols) * cell_h + PAD
            pic = conv(picture(k, s, src, out))
            canvas.alpha_composite(fit(pic, BIG), (x, y))
            canvas.alpha_composite(fit(pic, SMALL), (x + BIG + PAD, y + BIG - SMALL))
            draw.text((x - 18, y - 22), str(i + 1), fill=(200, 60, 30, 255), font=font)
            answers[str(i + 1)] = {"编号": k, "状态": s}
        canvas.convert("RGB").save(folder / f"{tag}.png")
    ans = HERE / "blind-answers"
    ans.mkdir(exist_ok=True)
    (ans / f"{name}.json").write_text(json.dumps(answers, ensure_ascii=False, indent=1), "utf8", newline="\n")
    print("盲认图", folder, "，答案", ans / f"{name}.json", "，共", len(pairs), "张")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["check", "pack", "blind"])
    parser.add_argument("names", nargs="*")
    parser.add_argument("--src", type=Path, default=HERE)
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--engine", action="store_true")
    parser.add_argument("--black", action="store_true")
    parser.add_argument("--seed", type=int)
    args = parser.parse_args()
    src, out = args.src.resolve(), args.out.resolve()
    if args.action == "blind":
        if not args.names:
            raise SystemExit("blind 要给批名")
        name, keys = args.names[0], args.names[1:] or keys_in(src)
        blind(name, keys, src, out, args.seed, args.black)
        return
    keys = args.names or keys_in(src)
    unknown = [k for k in keys if k not in STATES]
    if unknown:
        raise SystemExit(f"不认识的居民 {unknown}")
    if not keys:
        raise SystemExit(f"{src} 里没有居民源稿")
    sys.exit(1 if run(keys, src, out, args.action == "pack", args.engine) else 0)


if __name__ == "__main__":
    main()
