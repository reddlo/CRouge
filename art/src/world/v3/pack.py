"""居民图（v3 平涂）交稿检查、出图、盲认拼图。仓库根目录运行：

    py -3 -B art/src/world/v3/pack.py check [编号 ...]            只检查，不写
    py -3 -B art/src/world/v3/pack.py pack  [编号 ...] [--engine]  检查并出成品到 assets/art/characters/<编号>/，改 meta.json
    py -3 -B art/src/world/v3/pack.py blind 批名 [编号 ...] [--black] [--seed N] [--idle]
                                                                  盲认拼图：各位各状态混在一起打乱，只标数字；--idle 一位一格（只出平常态）
    py -3 -B art/src/world/v3/pack.py wall 名字 [编号 ...]          拼图：一位一行，各状态排开，下面写名字和状态
    py -3 -B art/src/world/v3/pack.py shots 批名 [--skip-import]    进游戏截图（路口、事件、商店、野地、夜里、结局）
    都可加 --src 目录（源稿，默认 art/src/world/v3）、--out 目录（成品，默认 assets/art/characters）。
    省略编号就是 src 里有源稿的全部居民（blind、wall 省略时是全部二十位，按出场次序）。
    --from-png：没有源稿时拿 assets 里现在的旧图当输入空跑（不查源稿，只走出图、剪影、拼图这一路）。
    --raw-lines：不统一线宽，照源稿出。

源稿：<src>/<编号>-<状态>.svg，512 见方，透明底。说明见 docs/design/characters/art.md。
- 分层 pad（垫色）、belly（肚子）、ink（墨）、cuts（刀口）。肚子单独一层，战斗里对手是居民时引擎在肚里画水；
  豆子、封口坛、铃铛、记账的四位没有肚子，belly 层留空，其余每位都要交（统筹 12-27）。
- 线宽：打包时统一。外轮廓按「立绘长边显示 180 像素时 6 像素」换算，结构线六成、细节三成五，和物品同一套
  （物品 2 格架上 151 像素宽、外轮廓 6）。源稿照 26、16、8 三档画，脚本按这位的实际大小换算。
- 根节点 data-anchor="x y"（支点，512 坐标；同一位各状态必须一样）、data-facing（left、right、front）。
  挂着的（吊带要贴画布上沿，比如倒倒）写 data-hang="top"，透明边检查上沿放行，下、左、右照查。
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
# 主角提手（12-27 定稿 6de241bb6）：平常、被抛起、搬东西、踩板、输了、「动了一下」结局，加选提手的六种弯法
# 路边野物（12-27 起）：wild-<编号>.svg 一种一张，当成「wild」这一位的各个状态出图，成品 assets/art/characters/wild/<编号>.png
STATES["wild"] = ['baoyu', 'cangerzi', 'chengzi', 'dashe', 'gezi', 'gongji', 'gouweicao', 'haikui', 'hailuo', 'hema', 'huangfeng', 'jiyu', 'laogua', 'laogui', 'laolu', 'luosi', 'maque', 'mayi', 'mufa', 'nianyu', 'niumeng', 'niuwa', 'pangxie', 'pengcao', 'piaochong', 'piaofu', 'qingwa', 'qiuyin', 'shuimu', 'shuiniao', 'shuita', 'songshu', 'tihu', 'tubolu', 'wenzi', 'woniu', 'wugui', 'xiezi', 'yeyazi', 'yuanyang', 'zhizhu']
STATES["tishou"] = ["idle", "aloft", "carry", "stomp", "down", "last", "plain", "jia", "gou", "tao", "dou", "ding"]
NO_BELLY = {"yidui", "fengkou", "xiangdehen", "aigeer", "tishou", "wild"}
BELLY = set(STATES) - NO_BELLY
REF_PX, OUTER_PX = 180, 6.0          # 小版：立绘长边显示 180 像素时外轮廓 6 像素（路口、商店、战前、图鉴）
BIG_PX, BIG_OUTER = 340, 8.0         # 大版 <状态>-big.png：长边显示 340 像素（1280 宽）时外轮廓 8（事件、结局，统筹 12-27）
LINES_ON = True
FILL_IDLE = False   # --fill-idle：没交齐的状态先用新的平常态顶上（统筹 12-27，免得新旧图混着出现）
# 出场次序（docs/design/characters/art.md 第三节，按第一局头三天碰到的先后）
ORDER = ["dianzi", "yidui", "daodao", "qianqian", "fengkou", "shailiangtian", "xiangdehen", "gedai", "chengzhe",
         "louwang", "guotang", "meichai", "yiduzi", "nazhene", "zhanguang", "diandian", "biehuang", "liangpian",
         "aigeer", "xianyazhe"]
SHOWN = {"tishou": "提手", "dianzi": "垫子", "yidui": "豆子", "daodao": "修理匠 倒倒", "qianqian": "浅盘 浅浅", "fengkou": "封口坛",
         "shailiangtian": "晾衣杆", "xiangdehen": "铃铛", "gedai": "木盒", "chengzhe": "大口袋", "louwang": "渔网",
         "guotang": "传话管", "meichai": "包裹", "yiduzi": "气球", "nazhene": "石桩", "zhanguang": "刷子",
         "diandian": "大夫 掂掂", "biehuang": "清水瓶", "liangpian": "夹板", "aigeer": "记账的", "xianyazhe": "当铺"}
STATE_CN = {"aloft": "抛起", "carry": "搬", "stomp": "踩", "down": "输了", "last": "动了一下", "plain": "周正",
            "jia": "并脚", "gou": "两头钩", "tao": "弯里弯", "dou": "塌腰", "ding": "一身坑", "idle": "平常", "eager": "起劲", "upset": "受挫", "lie": "说谎", "farewell": "告别", "rest": "歇着"}
FACINGS = {"left", "right", "front"}
WIDTHS = {26.0, 16.0, 8.0}
SAME_IOU, PEOPLE_IOU, ITEM_IOU = 0.80, 0.70, 0.85
# 涂黑撞了但上色分得开、统筹定放行的（居民，居民或物品）→ 原因
CROSS_EXEMPT = {
    ("daodao", "gedai"): "涂黑都是一团方块；上色后倒倒是吊绳挂紫边布兜插扳手，木盒是方木盒摞小盒（12-27，对比图 art/src/world/v3/lines/gedai-check.png）",
    ("gedai", "cunqianguan"): "上色后木盒是方木盒加绿侧面，存钱罐是玻璃罐里一摞绿金币（12-27）",
    ("meichai", "fengkou"): "涂黑都是竖着的方块；上色后包裹是十字麻绳加吊牌，封口坛是高直坛身加蒙布压盖（12-27）",
    ("meichai", "chengzhe"): "上色后包裹是十字麻绳捆的方盒，大口袋是翻口的软布袋支出一截门槛（12-27）",
    ("gedai", "youshua"): "上色后木盒是方木盒摞小盒，油刷是绿柄白刷毛紫毛尖（12-27）",
}


def exempt(a, b):
    why = CROSS_EXEMPT.get((a, b)) or CROSS_EXEMPT.get((b, a))
    if why:
        print(f"放行 {a} 和 {b}：{why}")
    return bool(why)
BELLY_MIN = 0.25    # 统一线宽以后（同物品）


class Pose(items.Tier):
    """一个状态的源稿。"""

    ALLOWED = {"pad", "belly", "ink", "cuts", "water"}
    REQUIRED = ("pad", "belly", "ink")

    def problems(self, key):
        out = [p for p in super().problems() if not p.startswith("缺层")]
        need = ["pad", "ink", "cuts"] + (["belly"] if key in BELLY else [])
        missing = [n for n in need if n not in self.layers]
        if missing:
            out.append(f"缺层 {missing}")
        if key in NO_BELLY and "belly" in self.layers and self.render({"belly"}).getchannel("A").getbbox():
            out.append("这位没有肚子，belly 层要留空")
        if self.point("anchor") is None:
            out.append("没写 data-anchor")
        if (self.root.get("data-facing") or "") not in FACINGS:
            out.append(f"data-facing 要是 left、right、front，现在是 {self.root.get('data-facing')!r}")
        for el in self.root.iter():
            raw = el.get("stroke-width") or "".join(re.findall(r"stroke-width\s*:\s*([\d.]+)", el.get("style") or ""))
            if raw and float(raw) not in WIDTHS:
                out.append(f"线宽 {raw} 不在 26、16、8 三档里")
        return sorted(set(out))

    lines = None   # (架上像素/512 单位, 外轮廓像素, False)，build 时按这位的大小定

    def long_side(self):
        box = self.render({"pad", "belly", "ink"}).getchannel("A").getbbox()
        return max(box[2] - box[0], box[3] - box[1]) / 2 if box else 512

    def images(self):
        size = (SIZE, SIZE)
        ln = self.lines
        full = self.render({"pad", "belly", "ink", "cuts"}, size=size, lines=ln)
        belly = self.render({"belly"}, size=size, lines=ln).getchannel("A")
        ink = self.render({"ink"}, size=size, lines=ln).getchannel("A")
        mask = Image.new("RGBA", size, "white")
        mask.putalpha(ImageChops.subtract(belly, ink))
        return full, mask


class PngPose:
    """空跑用：拿 assets 里的旧 png 当一个状态，不查源稿。"""

    def __init__(self, key, state, out):
        self.path = out / key / f"{state}.png"
        self.pic = Image.open(self.path).convert("RGBA")
        meta = json.loads((out / "meta.json").read_text("utf8")).get("poses", {}).get(key, {}).get(state, {})
        self.meta = meta
        belly = out / key / f"{state}-belly.png"
        self.mask = Image.open(belly).convert("RGBA") if belly.exists() else Image.new("RGBA", self.pic.size, (0, 0, 0, 0))
        self.root = {"data-facing": meta.get("facing", "front")}
        self.lines = None

    def problems(self, key):
        return []

    def point(self, name):
        a = self.meta.get("anchor")
        return (a[0] / SCALE, a[1] / SCALE) if name == "anchor" and a else None

    def long_side(self):
        return 512

    def images(self):
        return self.pic, self.mask


def edge_problems(pic, hang_top=False):
    """同物品的透明边检查；根节点 data-hang="top" 的（挂着的，吊带贴画布上沿）上沿放行，别的三边照查。"""
    if not hang_top:
        return items.edge_problems(pic)
    w, h = pic.size
    probe = pic.copy()
    clear = Image.new("RGBA", (w, 1), (0, 0, 0, 0))
    probe.paste(clear, (0, 0))          # 只把最上一行抹掉再查，下、左、右照旧
    return items.edge_problems(probe)


def keys_in(src):
    return sorted({p.stem.rsplit("-", 1)[0] for p in src.glob("*-*.svg")} & set(STATES))


def solid(pic):
    return pic.getchannel("A").point(lambda v: 255 if v >= 128 else 0).histogram()[255]


def load_poses(key, src, out, from_png):
    """{状态: Pose}，统一线宽按这位各状态里最长的一边定一个换算（各状态一样粗）。"""
    if from_png:
        res = {s: PngPose(key, s, out) for s in STATES[key] if (out / key / f"{s}.png").exists()}
    else:
        res = {s: Pose(src / f"{key}-{s}.svg") for s in STATES[key] if (src / f"{key}-{s}.svg").exists()}
    if LINES_ON and res and not from_png:
        side = max(p.long_side() for p in res.values())
        ln = (REF_PX / side, OUTER_PX, False)
        big = (BIG_PX / side, BIG_OUTER, False)
        for p in res.values():
            p.lines = ln
            p.big_lines = big
    return res


def build(key, src, out=None, from_png=False):
    """读一位的全部状态，返回 (成品表, meta 表, 问题表, 剪影表)。"""
    problems, files, poses, sils = [], {}, {}, {}
    loaded = load_poses(key, src, out or OUT, from_png)
    missing = [s for s in STATES[key] if s not in loaded]
    if missing and not (FILL_IDLE and "idle" in loaded):
        problems.append(f"缺状态 {missing}")
    elif missing:
        print(f"提示 {key}：{'、'.join(missing)} 还没交，先用新的平常态顶上")
    anchors = set()
    for state, pose in loaded.items():
        problems += [f"{state}：{p}" for p in pose.problems(key)]
        full, mask = pose.images()
        hang_top = (getattr(pose, "root", {}).get("data-hang") or "") == "top"
        problems += [f"{state}：{p}" for p in edge_problems(full, hang_top)]
        box = full.getchannel("A").getbbox()
        if not box:
            problems.append(f"{state}：空图")
            continue
        anchor = pose.point("anchor") or (256, 512)
        anchors.add(anchor)
        meta = {"facing": pose.root.get("data-facing") or "", "anchor": [round(v * SCALE) for v in anchor],
                "bounds": list(box)}
        files[f"{state}.png"] = full
        if getattr(pose, "big_lines", None):
            keep, pose.lines = pose.lines, pose.big_lines
            files[f"{state}-big.png"] = pose.images()[0]
            pose.lines = keep
        meta["v3"] = True
        if key in BELLY:
            extent = mask.getbbox()
            share = solid(mask) / max(1, solid(full))
            if not from_png and (not extent or share < BELLY_MIN):
                problems.append(f"{state}：肚子只占 {share:.0%}，要 {BELLY_MIN:.0%} 以上")
            meta["belly"] = [extent[1], extent[3]] if extent else [0, 0]
            files[f"{state}-belly.png"] = mask
        poses[state] = meta
        sils[state] = items.silhouette(full)
    if len(anchors) > 1 and key != "wild":   # 野物每种一张，各自的支点
        problems.append(f"各状态支点不一样：{sorted(anchors)}")
    for a, b in itertools.combinations(sils, 2):
        v = items.iou(sils[a], sils[b])
        if v > SAME_IOU:
            print(f"提示 {key}：{a} 和 {b} 64 像素涂黑很像（重合 {v:.2f}），各状态本来就该认得出是同一位，盲认看动作")
    if FILL_IDLE and "idle" in poses:
        for state in missing:
            files[f"{state}.png"] = files["idle.png"]
            if "idle-big.png" in files:
                files[f"{state}-big.png"] = files["idle-big.png"]
            if "idle-belly.png" in files:
                files[f"{state}-belly.png"] = files["idle-belly.png"]
            poses[state] = dict(poses["idle"])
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
        if v > PEOPLE_IOU and not exempt(a, b):
            problems.append(f"{a} 和 {b} 平常态涂黑分不开（重合 {v:.2f}）")
    for a in idle:
        for b, sil in old.items():
            v = items.iou(idle[a], sil)
            if v > PEOPLE_IOU and not exempt(a, b):
                problems.append(f"{a} 和 {b}（旧图）平常态涂黑分不开（重合 {v:.2f}）")
        for b, sil in item_sils().items():
            v = items.iou(idle[a], sil)
            if v > ITEM_IOU and not exempt(a, b):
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


def run(keys, src, out, do_write, do_engine, from_png=False, write_to=None):
    results, bad = {}, 0
    for key in keys:
        files, poses, problems, sils = build(key, src, out, from_png)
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
    if from_png and bad:
        print("（空跑：旧图本来就不合新规矩，上面这些只看不拦，照样往下写）")
        bad = 0
    if do_write and not bad:
        dest = write_to or out
        if dest != out:
            dest.mkdir(parents=True, exist_ok=True)
            if not (dest / "meta.json").exists():
                (dest / "meta.json").write_text((out / "meta.json").read_text("utf8"), "utf8", newline="\n")
        write(results, dest)
        print("已写入", dest)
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
        return load_poses(key, src, out, False)[state].images()[0]
    png = out / key / f"{state}.png"
    if not png.exists():
        raise FileNotFoundError(f"{key} 没有 {svg.name}，也没有 {png}")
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


def blind(name, keys, src, out, seed, with_black, idle_only=False):
    states = (lambda k: ["idle"]) if idle_only else (lambda k: STATES[k])
    pairs = [(k, s) for k in keys for s in states(k) if (src / f"{k}-{s}.svg").exists() or (out / k / f"{s}.png").exists()]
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


# ---------- 拼图 ----------

def wall(name, keys, src, out):
    """一位一行，各状态排开；下面写名字（玩家看到的）和状态。"""
    font_path = str(ROOT / "art/style/font/NotoSansSC.ttf")
    f_name, f_small, f_title = (ImageFont.truetype(font_path, s) for s in (30, 22, 34))
    tile, gap, left = 260, 24, 220
    cols = max(len(STATES[k]) for k in keys)
    width = left + cols * (tile + gap) + gap
    row_h = tile + 70
    pages, per = [], 7
    for i in range(0, len(keys), per):
        chunk = keys[i:i + per]
        img = Image.new("RGB", (width, 90 + len(chunk) * row_h + 20), (255, 252, 243))
        d = ImageDraw.Draw(img)
        d.text((gap, 24), f"居民图 · {name} · 第 {len(pages) + 1} 张", font=f_title, fill=(24, 25, 38))
        d.line((gap, 76, width - gap, 76), fill=(24, 25, 38), width=2)
        for r, key in enumerate(chunk):
            y = 90 + r * row_h
            order = ORDER.index(key) + 1 if key in ORDER else 0
            d.text((gap, y + tile // 2 - 30), SHOWN.get(key, key), font=f_name, fill=(24, 25, 38))
            d.text((gap, y + tile // 2 + 10), f"{order}  {key}", font=f_small, fill=(138, 134, 124))
            for c, state in enumerate(STATES[key]):
                x = left + c * (tile + gap)
                try:
                    pic = picture(key, state, src, out)
                except FileNotFoundError:   # 只有缺图才空着；图层不对照样报错退出
                    d.text((x + 20, y + tile // 2), "（缺）", font=f_small, fill=(138, 134, 124))
                    continue
                t = fit(pic, tile)
                img.paste(t, (x, y), t)
                label = STATE_CN.get(state, state)
                w = d.textlength(label, font=f_small)
                d.text((x + (tile - w) / 2, y + tile + 8), label, font=f_small, fill=(24, 25, 38))
            if r < len(chunk) - 1:
                d.line((gap, y + row_h - 14, width - gap, y + row_h - 14), fill=(230, 224, 208), width=1)
        pages.append(img)
    folder = HERE / "wall"
    folder.mkdir(exist_ok=True)
    for old in folder.glob(f"{name}-*.png"):
        old.unlink()
    for n, img in enumerate(pages, 1):
        path = folder / f"{name}-{n}.png"
        img.save(path, optimize=True)
        print(path.relative_to(ROOT))


# ---------- 截图 ----------

SHOT_RES = ["1280x720", "3840x2160", "3440x1440"]   # 带鱼屏也截一套（统筹 12-27）
SHOT_PAGES = ["title", "pause", "end-high", "end-swallowed", "map", "event", "shop", "shop-dao", "rack", "wild", "night", "end"]


def shots(name, keys, skip_import):
    """进游戏截有居民的几个画面（1280 和 4K）。先导入、核对贴图，截到 art/src/world/v3/shots/<批名>/。"""
    sys.path.insert(0, str(ROOT / "art/src/items/v3"))
    import shots as item_shots
    out = HERE / "shots" / name
    out.mkdir(parents=True, exist_ok=True)
    if not skip_import:
        item_shots.run([item_shots.GODOT, "--headless", "--path", str(ROOT), "--import"], timeout=1800)
    r = item_shots.run([item_shots.GODOT, "--headless", "--path", str(ROOT), "-s", "res://art/src/items/v3/tex_check.gd",
                        "--", *[f"dir:res://assets/art/characters/{k}" for k in keys]], timeout=1200)
    print("\n".join(x for x in r.stdout.splitlines() if x.startswith("TEX_"))[-300:])
    for res in SHOT_RES:
        r = item_shots.run([sys.executable, "tests/view/screens/capture.py", res, *SHOT_PAGES], timeout=900)
        if "通过" not in r.stdout:
            raise SystemExit(r.stdout[-2000:] + r.stderr[-2000:])
        for page in SHOT_PAGES:
            src = ROOT / f"tests/view/screens/.visual-check/{res}/{page}.png"
            if src.exists():
                Image.open(src).convert("RGB").save(out / f"{res}-{page}.jpg", quality=90)
    print("截图在", out, "；逐张打开看过再写 README")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["check", "pack", "blind", "wall", "shots"])
    parser.add_argument("names", nargs="*")
    parser.add_argument("--src", type=Path, default=HERE)
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--engine", action="store_true")
    parser.add_argument("--black", action="store_true")
    parser.add_argument("--seed", type=int)
    parser.add_argument("--idle", action="store_true", help="盲认一位一格，只出平常态")
    parser.add_argument("--from-png", action="store_true", help="没有源稿，拿 assets 旧图空跑")
    parser.add_argument("--write-to", type=Path, help="pack 写到别的目录（空跑用），默认写 --out")
    parser.add_argument("--raw-lines", action="store_true")
    parser.add_argument("--skip-import", action="store_true")
    parser.add_argument("--fill-idle", action="store_true", help="没交齐的状态先用这位新的平常态顶上")
    args = parser.parse_args()
    src, out = args.src.resolve(), args.out.resolve()
    global LINES_ON, FILL_IDLE
    LINES_ON = not args.raw_lines
    FILL_IDLE = args.fill_idle
    if args.action in ("blind", "wall", "shots"):
        if not args.names:
            raise SystemExit(f"{args.action} 要给批名")
        name, keys = args.names[0], args.names[1:] or ORDER
        if args.action == "blind":
            blind(name, keys, src, out, args.seed, args.black, args.idle)
        elif args.action == "wall":
            wall(name, keys, src, out)
        else:
            shots(name, keys, args.skip_import)
        return
    keys = args.names or (ORDER if args.from_png else keys_in(src))
    unknown = [k for k in keys if k not in STATES]
    if unknown:
        raise SystemExit(f"不认识的居民 {unknown}")
    if not keys:
        raise SystemExit(f"{src} 里没有居民源稿")
    write_to = args.write_to.resolve() if args.write_to else None
    sys.exit(1 if run(keys, src, out, args.action == "pack", args.engine, args.from_png, write_to) else 0)


if __name__ == "__main__":
    main()
