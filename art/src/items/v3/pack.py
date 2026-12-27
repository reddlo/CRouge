"""平涂新稿（v3）打包、检查、拼图。仓库根目录运行：

    py -3 -B art/src/items/v3/pack.py pack [编号 ...]      导成 assets/art/items/<编号>/，省略编号打包 v3 里全部
    py -3 -B art/src/items/v3/pack.py check [编号 ...]     只检查，不写
    py -3 -B art/src/items/v3/pack.py sheet 批名 [编号 ...] 拼一张整图到 art/src/items/v3/sheets/批名.png
    py -3 -B art/src/items/v3/pack.py marks                族标和状态图标（只有 families、states 两组）art/samples/flat/marks/v3/ 进 assets/art/marks；
                                                           木板、配件、强化、缺陷四组不归这里，用 art/src/marks/v3/compose.py
    可加 --src 目录 --out 目录（试通用），--engine 打包后用 Godot 无界面导入验一遍。

源稿：art/src/items/v3/<编号>-<0..3>.svg，512 见方，分层 pad（垫色）、belly（肚子）、ink（墨）、cuts（刀口），
水层 water 可有可无但必须是空的。根节点 data-hook、data-mouth、data-open 各为 "x y"（512 坐标），四级相同。
成品和老图同一套规矩：宽 240×格数−26，高至多 436，四级共用画布；meta.json 里 hook/mouth/open 换算到成品像素，
开口横坐标是半宽，belly 是四级肚子遮罩的 [上沿, 下沿]。没有新稿的物品不动，照旧用老图。
依赖：Pillow、resvg-py（见 art/src/items/README.md 的安装行）。
"""

import argparse
import copy
import itertools
import json
import math
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree as ET

import resvg_py
from PIL import Image, ImageChops, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
SRC = HERE
OUT = ROOT / "assets/art/items"
SHEETS = HERE / "sheets"
MARK_SRC = ROOT / "art/samples/flat/marks/v3"
MARK_OUT = ROOT / "assets/art/marks"
SAMPLES = ("menhu", "chaihuoduo", "chengtuo")

SVG = "http://www.w3.org/2000/svg"
ET.register_namespace("", SVG)
ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")
ET.register_namespace("inkscape", "http://www.inkscape.org/namespaces/inkscape")

INK, PAPER, PAD_A, PAD_B, WATER = "#181926", "#FFFCF3", "#594469", "#748249", "#60D6E6"
COLORS = {INK, PAPER, PAD_A, PAD_B}
LAYERS = ("pad", "belly", "ink", "cuts")
BANNED_TAGS = {"linearGradient", "radialGradient", "filter", "pattern", "mask", "image", "text", "feGaussianBlur"}
BANNED_ATTRS = ("filter", "opacity", "fill-opacity", "stroke-opacity", "mask")
TIER_IOU = 0.95      # 同一件四级两两的 64 像素剪影重合度上限
CROSS_IOU = 0.85     # 和同格数别的物品比（老线验收用的同一个数）
BELLY_MIN = 0.30
# 剪影相撞单独放行：(新图, 旧图) → 原因。旧图以后重画，届时删掉这一行。
CROSS_EXEMPT = {
    ("qiudan", "yaopen"): "旧图药盆以后重画（2026-12-27 统筹定）",
    ("qiudan", "yancaitan"): "旧图腌菜坛以后重画（2026-12-27 统筹定）",
    ("dingzhen", "leishi"): "顶针带小坑、垒石分层，盲认分得开（2026-12-27 统筹定）",
    ("fengtiao", "menkan"): "涂黑都是竖着的方块；上色后封条是纸白方块加绿紫两道交叉封带，捕鼠夹是板上一副弹簧夹和一块奶酪（2026-12-27 门槛换成捕鼠夹后重比，对比图 blind/fixc-check）",
    ("niguan", "dingzhen"): "涂黑都是上窄下宽一坨；上色后泥罐下半截一摊紫泥、顶针满身小坑（2026-12-27 统筹定：颜色和里面的东西分得开就放行）",
    ("niguan", "gundan"): "上色后泥罐是罐口加紫泥，木蛋是绿蛋托加裂纹（2026-12-27 统筹定）",
    ("niguan", "leishi"): "上色后泥罐是一只罐，垒石是几块扁石摞着（2026-12-27 统筹定）",
    ("xuyuhulu", "menhulu"): "涂黑都是细颈大肚瓶；上色后花瓶是敞口加一道绿腰带、紫圈足，瓶中船是软木塞加瓶里一条船（2026-12-27，对比图 blind/fixc-check）",
    ("fupiao", "menkan"): "涂黑都是竖着的一块方板；上色后温度计是纸白板上一根紫液玻璃管，捕鼠夹是板上一副弹簧夹和一块奶酪（2026-12-27，对比图 blind/fixc-check）",
    ("jieshuidie", "menkan"): "涂黑都是竖着的一块；上色后买菜袋是紫提手的布袋、袋口冒出菜叶和萝卜，捕鼠夹是板上一副弹簧夹和一块奶酪（2026-12-27，对比图 blind/fixd-check）",
    ("guoba", "nitong"): "涂黑都是上宽一块；上色后糊面包是一片带咬口的面包、绿边，泥桶是木桶口上淌紫泥（2026-12-27，对比图 blind/fixe-check）",
    ("wutan", "shuipiao"): "涂黑都是带把的直筒；上色后暖水瓶是软木塞加斜格藤编，马克杯是光身杯加一道紫带（2026-12-27，对比图 blind/fixe-check）",
    ("lingqiandai", "douyanban"): "涂黑都是一团方块；上色后零钱袋是两颗扣珠的紫边钱包，栅栏是一排尖板加绿横条（2026-12-27，对比图 blind/fixe-check）",
    ("lingqiandai", "niguan"): "上色后零钱袋是顶上两颗扣珠的钱包，泥罐是盖口加下半截紫泥（2026-12-27，对比图 blind/fixe-check）",
    ("lingqiandai", "dingzhen"): "上色后零钱袋是两颗扣珠的软钱包，顶针是满顶小坑加黑底圈（2026-12-27，对比图 blind/fixe-check）",
    ("chouti", "menban"): "涂黑都是一大块方的；上色后抽屉是柜子拉出一只白抽屉，大门是拱形双开门（2026-12-27，对比图 blind/fixe-check）",
    ("chouti", "qianxiang"): "涂黑都是方箱；上色后抽屉是拉出一只抽屉，钱箱是带锁的横条木箱（2026-12-27，对比图 blind/fixe-check）",
    ("daoguaping", "louqiqiu"): "涂黑都是一颗圆球；上色后椰子是切口紫圈加一根绿苇管，漏气皮球是紫色瓣加补丁和挂环（2026-12-27，对比图 blind/fixf-check）",
    ("buding", "famahe"): "涂黑都是上窄下宽；上色后围裙是挂脖紫带加绿系带和大口袋，积木是方块圆柱三角摞起来（2026-12-27，对比图 blind/fixf-check）",
    ("shaguo", "taomiluo"): "涂黑都是一口宽锅；上色后砂锅是盖子盖钮加紫耳，淘米箩是绿箩里冒尖的白米（2026-12-27，对比图 blind/fixf-check）",
    ("modaoshi", "bangke"): "涂黑都是一团胖的；上色后盐罐是撒孔盖加紫箍绿腰带，蚌壳是一片片放射纹的白贝壳（2026-12-27，对比图 blind/fixf-check）",
    ("konglibao", "nitong"): "涂黑都是上面冒一团的桶；上色后啤酒杯是绿木箍杯加白沫和把手，泥桶是木桶口淌紫泥（2026-12-27，对比图 blind/fixg-check）",
    ("konglibao", "modaoshi"): "上色后啤酒杯是绿木箍杯加白沫和把手，盐罐是撒孔盖加紫箍斜放（2026-12-27，对比图 blind/fixg-check）",
    ("dongua", "migang"): "涂黑都是半圆一大块；上色后大南瓜是一瓣瓣鼓棱加绿蒂，冰屋是砖缝加拱门洞（2026-12-27，对比图 blind/fixh-check）",
    ("songshuiguan", "nitong"): "涂黑都是上面冒一排的方块；上色后火柴盒是推开的盒里一排紫火柴头，泥桶是木桶口淌紫泥（2026-12-27，对比图 blind/fixh-check）",
    ("songshuiguan", "konglibao"): "上色后火柴盒是方盒加一排紫火柴头，啤酒杯是绿木箍杯加白沫和把手（2026-12-27，对比图 blind/fixh-check）",
    ("songshuiguan", "dingzhen"): "上色后火柴盒是方盒加一排紫火柴头，顶针是满顶小坑加黑底圈（2026-12-27，对比图 blind/fixh-check）",
    ("tuokuang", "nitong"): "涂黑都是一只桶；上色后垃圾桶是掀开一半的绿盖加探出的紫菜叶，泥桶是桶口淌紫泥（2026-12-27，对比图 blind/fixi-check）",
    ("feishuitong", "nitong"): "上色后牛奶罐是紫盖双耳加绿箍的铁罐，泥桶是木桶口淌紫泥（2026-12-27 统筹定看颜色放行，对比图 blind/fixk-check）",
    ("famianpen", "suogui"): "上色后面粉袋是绿扎口布袋冒白面，锁柜是绿框黑挂锁（2026-12-27 统筹定看颜色放行，对比图 blind/fixk-check）",
    ("famianpen", "loushao"): "上色后面粉袋是布袋冒白面，潜水头盔是紫格圆窗加绿铆钉底座（2026-12-27 统筹定看颜色放行，对比图 blind/fixk-check）",
    ("loushao", "menban"): "上色后潜水头盔是圆盔加紫格圆窗，大门是拱形双开门（2026-12-27 统筹定看颜色放行，对比图 blind/fixk-check）",
    ("loushao", "baofu"): "上色后潜水头盔是圆盔加紫格圆窗，包袱是白包裹顶上紫布结（2026-12-27 统筹定看颜色放行，对比图 blind/fixk-check）",
    ("huqiangshua", "qiudan"): "上色后奶油派是绿边派皮上一团白奶油，洋葱是紫白相间的瓣（2026-12-27 统筹定看颜色放行，对比图 blind/fixk-check）",
    ("yulou", "dingzhen"): "上色后刨丝器是带提把的梯形、一面黑刨孔加绿侧面，顶针是满顶小坑加黑底圈（2026-12-27 统筹定看颜色放行，对比图 blind/fixk-check）",
    ("jiacenghu", "famianpen"): "上色后雪景球是玻璃圆罩里一座小房子和树、黑底座，面粉袋是绿扎口布袋冒白面（2026-12-27，对比图 blind/fixl-check）",
    ("jiacenghu", "loushao"): "上色后雪景球是玻璃罩里房子和树、黑底座，潜水头盔是紫格圆窗加绿铆钉底座（2026-12-27 大小统一以后，对比图 blind/size-check）",
    ("koowan", "zhaolingwan"): "上色后乌龟壳是一格格六边形的拱壳，金条是一摞长方金块（2026-12-27 大小统一以后，对比图 blind/size-check）",
    ("feishuitong", "tuokuang"): "上色后牛奶罐是紫盖双耳铁罐，垃圾桶是木桶掀开绿盖探出菜叶（12-27 大小统一以后）",
    ("gaojiaogui", "huozhan"): "上色后书架是一格格摆满书的木架，货棚是三角棚顶下摞着货箱（12-27 大小统一以后）",
    ("dinggang", "chenweng"): "涂黑都是大肚缸；上色后水缸口上半边绿木盖加一只瓢，沉瓮小口加一圈紫泥（2026-12-27 统筹定）",
    ("menkan", "dingzhen"): "只过线一点；上色后门槛是开着的绿门、顶针满是小坑，不会混（2026-12-27 统筹定）",
}
# 单独放行：样张柴火垛乙（2026-12-27 主人认过的样张）肚子分三块、合计约 27%，不改图。
BELLY_EXEMPT = {"chaihuoduo": 0.25, "xiangjiaopi": 0.24,
                # 下面几件统一线宽后肚子不到 25%，外轮廓加粗、里面不加粗也不够，统筹定按实际值放行（12-27）
                "tangxi": 0.16, "taotong": 0.24, "qigubao": 0.21, "chaowang": 0.21, "qiaogun": 0.23, "nidou": 0.14,
                # 外沿结构线改成外轮廓以后（统筹 12-27 定）
                "doudi": 0.23, "chengpan": 0.21, "tizi": 0.24}   # 香蕉皮：统一线宽后一级 24.9%，统筹定按实际值放行


def tag(el):
    return el.tag.rsplit("}", 1)[-1]


def cells_table():
    table = {}
    for path in (ROOT / "data/items").glob("*.json"):
        for it in json.loads(path.read_text("utf8")):
            table[it["id"]] = int(it["cells"])
    return table


def raster(svg_text, width=None):
    data = resvg_py.svg_to_bytes(svg_string=svg_text, width=width, skip_system_fonts=True)
    return Image.open(BytesIO(bytes(data))).convert("RGBA")


# 线宽统一（统筹 12-27）：按架上 1280×720 的实际显示，外轮廓几像素；结构线、细节按比例。
# 源稿不动，打包时把每条描边的 stroke-width 换算成这个粗细（把元素自身的缩放和成品缩放都算进去）。
# 填色块画的轮廓不归这里管。--raw-lines 关掉，--lines 1格,2格,3格 试别的数。
SHELF_PX = {1: 71, 2: 151, 3: 231}
LINE_PX = {1: 4.5, 2: 6.0, 3: 7.0}
LINE_RATIO = (1.0, 0.6, 0.35)          # 外轮廓、结构线、细节
_env = __import__("os").environ.get("PACK_LINES", "")   # 子进程从环境变量拿命令行的设定
LINES_ON = _env != "raw"
# 统一过线宽的，肚子下限和四级剪影重合上限放宽（统筹 12-27 定）
BELLY_MIN_LINES = 0.25
TIER_IOU_LINES = 0.97
# 外轮廓照标准加粗，里面的结构线、细节线不比源稿粗（1 格肚子小的几件，统筹 12-27 定）
KEEP_INNER = {"wangdou", "xiantuan", "chenggan", "tangxi", "taotong", "konglibao", "qigubao", "chaowang", "qiaogun", "nidou"}
# 外轮廓一半是填色块、一半是描边，统一以后两样对不上、露出碎边的，先照源稿，交画图线改成全描边
RAW_LINES = set()   # 球兜原来在这里，12-27 口沿改成全描边后拿掉
if _env and _env != "raw":
    LINE_PX.update(dict(zip((1, 2, 3), (float(v) for v in _env.split(",")))))
SHAPES = {"path", "circle", "ellipse", "rect", "line", "polyline", "polygon"}


def transform_scale(text):
    """svg 变换串的线性缩放（行列式开方）。"""
    a, b, c, d = 1.0, 0.0, 0.0, 1.0
    for name, args in re.findall(r"(\w+)\s*\(([^)]*)\)", text or ""):
        v = [float(x) for x in re.split(r"[\s,]+", args.strip()) if x]
        if name == "scale":
            m = (v[0], 0.0, 0.0, v[1] if len(v) > 1 else v[0])
        elif name == "matrix":
            m = (v[0], v[1], v[2], v[3])
        elif name == "rotate":
            r = math.radians(v[0])
            m = (math.cos(r), math.sin(r), -math.sin(r), math.cos(r))
        elif name in ("skewX", "skewY"):
            m = (1.0, 0.0, 0.0, 1.0)
        else:
            continue
        a, b, c, d = a * m[0] + c * m[1], b * m[0] + d * m[1], a * m[2] + c * m[3], b * m[2] + d * m[3]
    return math.sqrt(abs(a * d - b * c))


def line_rank(sw):
    return 0 if sw >= 20 else (1 if sw >= 11 else 2)


def with_lines(layer, unit, target, keep_inner=False):
    """layer 的副本，描边换成统一粗细。unit：512 坐标一单位在架上多少像素；target：外轮廓架上像素。
    keep_inner：结构线、细节线不比源稿粗。"""
    out = copy.deepcopy(layer)

    def walk(el, k, sw, stroke):
        k *= transform_scale(el.get("transform"))
        sw = el.get("stroke-width", sw)
        stroke = el.get("stroke", stroke)
        if tag(el) in SHAPES and stroke not in (None, "none") and sw and float(sw) > 0:
            rank = line_rank(float(sw))
            new = target * LINE_RATIO[rank] / (unit * k)
            if keep_inner and rank > 0:
                new = min(new, float(sw))
            el.set("stroke-width", f"{new:.3f}")
        for child in el:
            walk(child, k, sw, stroke)

    walk(out, 1.0, None, None)
    return out


class Tier:
    """一级的源稿。"""

    ALLOWED = {"pad", "belly", "ink", "cuts", "water"}   # 认得的顶层图层
    REQUIRED = ("pad", "belly", "ink")                    # 缺一层就退出

    def __init__(self, path):
        self.path = path
        self.root = ET.parse(path).getroot()
        self.layers = {el.get("id"): el for el in self.root if tag(el) == "g"}
        self.defs = [el for el in self.root if tag(el) == "defs"]
        self.validate()

    def validate(self):
        """不认识的顶层图层、图层外的图形、缺 pad/belly/ink：直接报错退出，不悄悄丢（统筹 12-27）。"""
        name = Path(self.path).name
        for el in self.root:
            kind = tag(el)
            if kind in ("defs", "title", "desc", "metadata", "namedview") or kind.endswith("namedview"):
                continue
            if kind != "g":
                raise SystemExit(f"{name}：顶层有不在图层里的 <{kind}>，要放进 {sorted(self.ALLOWED)} 里的一层")
            lid = el.get("id")
            if lid not in self.ALLOWED:
                raise SystemExit(f"{name}：不认识的图层 id={lid!r}（只认 {'、'.join(sorted(self.ALLOWED))}），"
                                 f"改名或并进认得的层再交")
        missing = [n for n in self.REQUIRED if n not in self.layers]
        if missing:
            raise SystemExit(f"{name}：缺图层 {'、'.join(missing)}（没有内容也要留一个空的 <g id=\"…\"/>）")

    def point(self, key):
        raw = self.root.get("data-" + key)
        return tuple(float(v) for v in re.split(r"[\s,]+", raw.strip())) if raw else None

    zoom = None   # (倍数, 中心 x, 中心 y)：打包时把这一级整体等比放大，见 size_zooms

    def layer(self, n, lines):
        el = self.layers[n]
        if self.zoom and self.zoom[0] != 1:
            k, cx, cy = self.zoom
            el = copy.deepcopy(el)
            el.set("transform", f"translate({cx:.3f} {cy:.3f}) scale({k:.5f}) translate({-cx:.3f} {-cy:.3f}) "
                   + (el.get("transform") or ""))
        return with_lines(el, *lines) if lines else el

    def svg(self, names, view, size, lines=None):
        x, y, w, h = view
        body = "".join(ET.tostring(d, encoding="unicode") for d in self.defs)
        order = [el.get("id") for el in self.root if tag(el) == "g"]
        body += "".join(ET.tostring(self.layer(n, lines), encoding="unicode") for n in order if n in names)
        return (f'<svg xmlns="{SVG}" xmlns:xlink="http://www.w3.org/1999/xlink" '
                f'width="{size[0]}" height="{size[1]}" viewBox="{x:.4f} {y:.4f} {w:.4f} {h:.4f}">{body}</svg>')

    def render(self, names, view=(0, 0, 512, 512), size=(1024, 1024), lines=None):
        return raster(self.svg(names, view, size, lines))

    def problems(self):
        """源稿本身的毛病：分层、颜色、水、渐变滤镜。"""
        out = []
        missing = [n for n in LAYERS if n not in self.layers]
        if missing:
            out.append(f"缺层 {missing}")
        for el in self.root.iter():
            name = tag(el)
            if name in BANNED_TAGS:
                out.append(f"有 {name}")
            for attr in BANNED_ATTRS:
                if el.get(attr) not in (None, "1", "1.0"):
                    out.append(f"有 {attr}={el.get(attr)}")
            style = el.get("style") or ""
            if re.search(r"opacity|filter|gradient|url\(#(?!inside)", style):
                out.append(f"style 里有 {style}")
            for attr in ("fill", "stroke"):
                v = (el.get(attr) or "").strip()
                for m in re.findall(rf"{attr}\s*:\s*([^;]+)", style):
                    v = m.strip()
                if not v or v == "none" or v.startswith("url("):
                    continue
                if v.upper() == WATER.upper():
                    if not self.in_water(el):
                        out.append("水蓝出现在水层以外")
                elif v.upper() not in {c.upper() for c in COLORS}:
                    out.append(f"颜色 {v} 不在四色里")
        if "water" in self.layers:
            pic = self.render({"water"})
            if pic.getchannel("A").getbbox():
                out.append("水层画了水（交稿只交空肚子）")
        return sorted(set(out))

    def in_water(self, el):
        water = self.layers.get("water")
        return water is not None and any(x is el for x in water.iter())


def tiers(key, src):
    paths = [src / f"{key}-{i}.svg" for i in range(4)]
    missing = [p.name for p in paths if not p.exists()]
    if missing:
        raise SystemExit(f"{key} 缺 {missing}")
    return [Tier(p) for p in paths]


def anchors(ts, key):
    """四级吊点、接雨口、开口必须一样。缺的从图上推一个并报出来。"""
    notes = []
    pts = {}
    for name in ("hook", "mouth", "open"):
        vals = [t.point(name) for t in ts]
        if any(v is None for v in vals):
            notes.append(f"缺 data-{name}，用推算值")
            vals = [guess(t, name) for t in ts]
        if len(set(vals)) != 1:
            notes.append(f"四级 data-{name} 不一样 {vals}")
        pts[name] = vals[0]
    return pts, notes


def guess(t, name):
    dry = t.render({"pad", "belly", "ink"}).getchannel("A").getbbox()
    belly = t.render({"belly"}).getchannel("A").getbbox() or dry
    x0, y0, x1, y1 = (v / 2 for v in dry)
    if name == "hook":
        return ((x0 + x1) / 2, y0)
    if name == "mouth":
        return ((belly[0] + belly[2]) / 4, belly[1] / 2)
    return ((x0 + x1) / 2, y1)


class Frame:
    """四级共用的成品画布。cx 是开口横坐标，落在半宽上。"""

    def __init__(self, cells, ts, cx, key=""):
        self.cells = cells
        self.keep = key in KEEP_INNER
        self.raw = key in RAW_LINES
        self.fit(ts, cx, None)
        for _ in range(2):   # 线宽跟着缩放走，缩放又看外框：统一线宽以后再量两遍外框
            if not LINES_ON or self.raw:
                break
            self.fit(ts, cx, (self.unit, LINE_PX[cells], self.keep))

    def fit(self, ts, cx, lines):
        # 外框量的时候画布四边各多留 64：线加粗以后可能伸出 512 画布
        # 外框量的时候画布四边各多留 192：线加粗、大小统一放大以后可能伸出 512 画布
        boxes = [t.render({"pad", "belly", "ink"}, (-192, -192, 896, 896), (1792, 1792), lines).getchannel("A").getbbox()
                 for t in ts]
        x0 = min(b[0] for b in boxes) / 2 - 192
        y0 = min(b[1] for b in boxes) / 2 - 192
        x1 = max(b[2] for b in boxes) / 2 - 192
        y1 = max(b[3] for b in boxes) / 2 - 192
        self.width = self.cells * 240 - 26
        half = max(cx - x0, x1 - cx, 1)
        self.scale = min((self.width - 4) / (2 * half), 424 / (y1 - y0))
        # 开口偏在一边的件（斜长的）按开口居中会两边空出一大块：撑不到格子框九成的，改按外框居中
        # （开口点照实际位置写进 meta，引擎按 meta 取点，统筹 12-27）
        fill = max((x1 - x0) * self.scale / (self.width - 4), (y1 - y0) * self.scale / 424)
        if SIZE_ON and fill < 0.9:
            cx = (x0 + x1) / 2
            self.scale = min((self.width - 8) / (x1 - x0), 424 / (y1 - y0))
        self.height = min(436, math.ceil((y1 - y0) * self.scale) + 8)
        self.cx, self.my = cx, (y0 + y1) / 2

    @property
    def view(self):
        w, h = self.width / self.scale, self.height / self.scale
        return (self.cx - w / 2, self.my - h / 2, w, h)

    def convert(self, pt):
        return [round(self.width / 2 + (pt[0] - self.cx) * self.scale),
                round(self.height / 2 + (pt[1] - self.my) * self.scale)]

    @property
    def unit(self):
        """512 坐标一单位在架上（1280×720）多少像素。"""
        return self.scale * SHELF_PX[self.cells] / self.width

    def lines(self):
        return (self.unit, LINE_PX[self.cells], self.keep) if LINES_ON and not self.raw else None

    def images(self, t):
        size = (self.width, self.height)
        ln = self.lines()
        dry = t.render({"pad", "belly", "ink"}, self.view, size, ln)
        belly = t.render({"belly"}, self.view, size, ln).getchannel("A")
        ink = t.render({"ink"}, self.view, size, ln).getchannel("A")
        mask = Image.new("RGBA", size, "white")
        mask.putalpha(ImageChops.subtract(belly, ink))
        cuts = t.render({"cuts"}, self.view, size, ln)
        return dry, mask, cuts


def silhouette(pic, side=64):
    alpha = pic.getchannel("A")
    box = alpha.getbbox()
    crop = alpha.crop(box)
    k = side / max(crop.size)
    small = crop.resize((max(1, round(crop.width * k)), max(1, round(crop.height * k))), Image.LANCZOS)
    out = Image.new("L", (side, side), 0)
    out.paste(small, ((side - small.width) // 2, (side - small.height) // 2))
    return out.point(lambda v: 255 if v >= 128 else 0)


def iou(a, b):
    inter = ImageChops.darker(a, b).histogram()[255]
    union = ImageChops.lighter(a, b).histogram()[255]
    return inter / max(1, union)


def edge_problems(pic):
    out = []
    a = pic.getchannel("A")
    w, h = a.size
    border = [a.getpixel((x, 0)) for x in range(w)] + [a.getpixel((x, h - 1)) for x in range(w)]
    border += [a.getpixel((0, y)) for y in range(h)] + [a.getpixel((w - 1, y)) for y in range(h)]
    if max(border):
        out.append("贴边了，透明边不干净")
    solid = a.point(lambda v: 255 if v == 255 else 0).filter(__import__("PIL.ImageFilter", fromlist=["x"]).MaxFilter(7))  # 3 像素内有实心的算尖角抗锯齿，不算碎渣
    semi = a.point(lambda v: 255 if 0 < v < 255 else 0)
    stray = ImageChops.subtract(semi, solid).histogram()[255]
    if stray > 8:
        out.append(f"有 {stray} 个孤立的半透明像素（毛边、碎渣）")
    return out


# 大小统一（统筹 12-27）：一级长边至少占格子框 85%（斜长的看面积），四级撑满，二三级按原稿比例落在中间。
# 每一级整体等比放大，中心是吊点（吊点不动）；四级不动，线宽照统一标准重新换算。--raw-size 关掉。
SIZE_ON = __import__("os").environ.get("PACK_SIZE", "") != "raw"
SIZE_MIN = 0.85
SIZE_KEEP = set()          # 个别不放大的件


def tier_size(t, frame):
    """这一级在成品格子框里的 (长边占比, 面积开方)；面积开方用来比斜长的件。"""
    ln = frame.lines()
    pic = t.render({"pad", "belly", "ink"}, (-192, -192, 896, 896), (1792, 1792), ln)
    a = pic.getchannel("A")
    box = a.getbbox()
    if not box:
        return 0.0, 0.0
    bw, bh = (box[2] - box[0]) / 2, (box[3] - box[1]) / 2
    fw, fh = (frame.width - 2) / frame.scale, 434 / frame.scale
    area = a.point(lambda v: 255 if v >= 128 else 0).histogram()[255] / 4
    return max(bw / fw, bh / fh), math.sqrt(area)


def rel_sizes(ts, frame):
    """各级相对四级的大小：「长边/四级长边」和「面积开方/四级面积开方」里小的那个（斜长的件靠面积）。"""
    s = [tier_size(t, frame) for t in ts]
    r4, q4 = max(s[3][0], 1e-6), max(s[3][1], 1e-6)
    return [max(min(x[0] / r4, x[1] / q4), 1e-3) for x in s]


def fit_sizes(ts, cells, cx, hook, key):
    """一级相对四级不到 SIZE_MIN 的，一二三级各自等比放大（中心是吊点，四级不动）：
    一级到 SIZE_MIN，二三级按原来在一级和四级之间的位置等比落在中间，一级比一级大。返回 (frame, 倍数)。"""
    frame = Frame(cells, ts, cx, key)
    m = rel_sizes(ts, frame)
    if m[0] >= SIZE_MIN:
        return frame, [1.0] * 4
    want = []
    for i in range(4):
        pos = 1.0 if i == 3 else max(0.0, min(1.0, (m[i] - m[0]) / max(1 - m[0], 1e-6)))
        want.append(SIZE_MIN + pos * (1 - SIZE_MIN))
    for i in (1, 2):
        want[i] = max(want[i], want[i - 1] + 0.02)
    k = [1.0] * 4
    cur = m
    for _ in range(3):
        for i in range(3):
            k[i] = max(1.0, min(2.5, k[i] * want[i] / cur[i]))
        for t, z in zip(ts, k):
            t.zoom = (z, hook[0], hook[1])
        cur = rel_sizes(ts, frame)
        if all(abs(w - x) < 0.015 for w, x in zip(want[:3], cur[:3])):
            break
    return Frame(cells, ts, cx, key), k


def build(key, src, cells):
    """读四级、出成品，返回 (文件表, 问题表, 64 像素剪影)。"""
    ts = tiers(key, src)
    problems = []
    for i, t in enumerate(ts):
        problems += [f"{i} 级：{p}" for p in t.problems()]
    pts, notes = anchors(ts, key)
    problems += notes
    if SIZE_ON and key not in SIZE_KEEP:
        frame, _ = fit_sizes(ts, cells, pts["open"][0], pts["hook"], key)
    else:
        frame = Frame(cells, ts, pts["open"][0], key)
    files, sils, meta = {}, [], {"belly": [], "cells": cells, "size": [frame.width, frame.height]}
    meta.update({k: frame.convert(v) for k, v in pts.items()})
    for i, t in enumerate(ts):
        dry, mask, cuts = frame.images(t)
        files[f"{i}.png"], files[f"{i}-belly.png"], files[f"{i}-cuts.png"] = dry, mask, cuts
        extent = mask.getbbox()
        if not extent:
            problems.append(f"{i} 级没有肚子")
            meta["belly"].append([0, 0])
        else:
            meta["belly"].append([extent[1], extent[3]])
            share = mask.getchannel("A").point(lambda v: 255 if v >= 128 else 0).histogram()[255]
            body = dry.getchannel("A").point(lambda v: 255 if v >= 128 else 0).histogram()[255]
            if share < BELLY_EXEMPT.get(key, BELLY_MIN_LINES if LINES_ON else BELLY_MIN) * body:
                problems.append(f"{i} 级肚子只占 {share / max(1, body):.0%}，要三成以上")
        problems += [f"{i} 级：{p}" for p in edge_problems(dry)]
        sils.append(silhouette(dry))
    for a, b in itertools.combinations(range(4), 2):
        v = iou(sils[a], sils[b])
        if v > (TIER_IOU_LINES if LINES_ON else TIER_IOU):
            # 升级只许变大变厚（fix1 新规矩），64 像素剪影先缩到同一大小再比，四级本来就会很像；
            # 四级靠盲认把关，这里只提示不退回（12-27 起）
            print(f"提示 {key}：{a} 级和 {b} 级 64 像素剪影很像（重合 {v:.2f}），盲认过就行")
    files["meta.json"] = meta
    return files, problems, sils


def write(key, files, out):
    folder = out / key
    folder.mkdir(parents=True, exist_ok=True)
    for name, value in files.items():
        if name.endswith(".json"):
            text = json.dumps(value, ensure_ascii=False, separators=(",", ":")) + "\n"
            (folder / name).write_text(text, encoding="utf8", newline="\n")
        else:
            value.save(folder / name)


def keys_in(src):
    return sorted({p.name.rsplit("-", 1)[0] for p in src.glob("*-[0-3].svg")})


def job(args):
    key, src, out, cells, do_write = args
    files, problems, sils = build(key, src, cells)
    if do_write:
        write(key, files, out)
    return key, problems, [s.tobytes() for s in sils]


def cross_check(results, table):
    """新图 0 级和同格数的别的物品比剪影：新图之间、新图和老图（assets 里的 0.png）。"""
    problems = []
    new = {k: Image.frombytes("L", (64, 64), sils[0]) for k, _, sils in results}
    for key, sil in new.items():
        for other, cells in table.items():
            if other == key or cells != table[key]:
                continue
            if other in new:
                if other < key:
                    continue
                theirs = new[other]
            else:
                path = OUT / other / "0.png"
                if not path.exists():
                    continue
                with Image.open(path) as pic:
                    theirs = silhouette(pic.convert("RGBA"))
            v = iou(sil, theirs)
            why = CROSS_EXEMPT.get((key, other)) or CROSS_EXEMPT.get((other, key))
            if v > CROSS_IOU and why:
                print(f"放行 {key} 和 {other} 剪影相撞（重合 {v:.2f}）：{why}")
            elif v > CROSS_IOU:
                problems.append(f"{key} 和 {other}（同 {cells} 格）剪影撞了（重合 {v:.2f}）")
    return problems


def run(keys, src, out, do_write):
    table = cells_table()
    unknown = [k for k in keys if k not in table]
    if unknown:
        raise SystemExit(f"data/items 里没有 {unknown}")
    with ProcessPoolExecutor(max_workers=4) as pool:
        results = list(pool.map(job, [(k, src, out, table[k], do_write) for k in keys]))
    bad = 0
    for key, problems, _ in results:
        print(("通过 " if not problems else "退回 ") + key)
        for p in problems:
            print("   ", p)
        bad += bool(problems)
    cross = cross_check(results, table)
    for p in cross:
        print("退回", p)
    print(f"{len(keys)} 件，{bad} 件有问题，剪影相撞 {len(cross)} 处" + ("，已写入 " + str(out) if do_write else ""))
    return not bad and not cross


def engine_check(keys, out):
    sys.path[:0] = [str(HERE.parent), str(ROOT / "art/style")]
    import engine  # noqa: E402  老线的 Godot 导入验证，按原样复用
    if out != OUT:
        print("--engine 只验 assets/art/items，试通目录跳过")
        return
    engine.verify(keys, update=False)
    # 工程本身也要重新导入，不然游戏和截图拿的还是 .godot/imported 里的旧缓存。
    import subprocess
    subprocess.run([engine.GODOT, "--headless", "--path", str(ROOT), "--import"], cwd=ROOT,
                   capture_output=True, timeout=900)
    print("已重新导入工程；截图前再跑 tex_check（shots.py 会自动跑）")


# ---------- 拼图 ----------

def tile(pic, side):
    k = min(side / pic.width, side / pic.height)
    return pic.resize((max(1, round(pic.width * k)), max(1, round(pic.height * k))), Image.LANCZOS)


def sheet(name, keys, out):
    rows = [k for k in SAMPLES if (out / k / "0.png").exists()] + [k for k in keys if k not in SAMPLES]
    big, small, pad = 300, 64, 24
    width = pad + 4 * (big + pad) + 4 * (small + 12) + pad
    height = pad + len(rows) * (big + pad + 20)
    canvas = Image.new("RGBA", (width, height), (233, 230, 222, 255))  # 比纸深一点，肚子的纸白看得出
    draw = ImageDraw.Draw(canvas)
    for r, key in enumerate(rows):
        y = pad + r * (big + pad + 20)
        draw.text((pad, y), key + ("  (sample)" if key in SAMPLES else ""), fill=INK)
        for i in range(4):
            path = out / key / f"{i}.png"
            if not path.exists():
                continue
            with Image.open(path) as raw:
                pic = raw.convert("RGBA")
            t = tile(pic, big)
            x = pad + i * (big + pad)
            canvas.alpha_composite(t, (x + (big - t.width) // 2, y + 16 + big - t.height))
            s = tile(pic, small)
            sx = pad + 4 * (big + pad) + i * (small + 12)
            canvas.alpha_composite(s, (sx + (small - s.width) // 2, y + 16 + big - s.height))
        if r == len([k for k in SAMPLES if k in rows]) - 1:
            draw.line((pad, y + big + pad + 8, width - pad, y + big + pad + 8), fill=INK, width=2)
    SHEETS.mkdir(exist_ok=True)
    path = SHEETS / f"{name}.png"
    canvas.convert("RGB").save(path)
    print("拼图", path, len(rows), "件")


# ---------- 小图标 ----------

MARK_GROUPS = ("families", "states")   # 只有这两组正式稿在游戏里；planks、parts、dents、flaws 由 art/src/marks/v3/compose.py 拼


def marks(src, out):
    groups = {g: json.loads((out / g / "meta.json").read_text("utf8")) for g in MARK_GROUPS}
    done = []
    for path in sorted(src.glob("*.svg")):
        key = path.stem
        group = next((g for g, m in groups.items() if key in m["items"]), None)
        if not group:
            print("不认识的小图标", path.name, "（这里只收 families、states 的编号，木板、配件、强化、缺陷走 compose.py）")
            continue
        root = ET.parse(path).getroot()
        first = next((el for el in root if tag(el) == "rect"), None)
        view = (root.get("viewBox") or "0 0 64 64").split()
        if first is not None and first.get("x") in (None, "0") and first.get("y") in (None, "0") \
                and first.get("width") == view[2] and first.get("height") == view[3]:
            root.remove(first)  # 整张纸底去掉，游戏里要透明底
        size = groups[group]["size"]
        root.set("width", str(size[0]))
        root.set("height", str(size[1]))
        pic = raster(ET.tostring(root, encoding="unicode"))
        pic.save(out / group / groups[group]["items"][key]["file"])
        done.append(f"{group}/{key}")
    print("小图标", len(done), "张：", " ".join(done))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["pack", "check", "sheet", "marks"])
    parser.add_argument("names", nargs="*")
    parser.add_argument("--src", type=Path)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--engine", action="store_true")
    parser.add_argument("--raw-lines", action="store_true", help="不统一线宽，照源稿描边")
    parser.add_argument("--raw-size", action="store_true", help="不统一大小，照源稿")
    parser.add_argument("--lines", help="试别的线宽：1格,2格,3格 的架上像素，如 4.5,6,7")
    args = parser.parse_args()
    if args.raw_size:
        import os
        os.environ["PACK_SIZE"] = "raw"
        global SIZE_ON
        SIZE_ON = False
    if args.raw_lines or args.lines:
        import os
        os.environ["PACK_LINES"] = "raw" if args.raw_lines else args.lines
        global LINES_ON
        LINES_ON = not args.raw_lines
        if args.lines:
            LINE_PX.update(dict(zip((1, 2, 3), (float(v) for v in args.lines.split(",")))))
    src = (args.src or (MARK_SRC if args.action == "marks" else SRC)).resolve()
    out = (args.out or (MARK_OUT if args.action == "marks" else OUT)).resolve()
    if args.action == "marks":
        marks(src, out)
        return
    if args.action == "sheet":
        if not args.names:
            parser.error("sheet 要一个批名")
        sheet(args.names[0], args.names[1:] or keys_in(src), out)
        return
    keys = args.names or keys_in(src)
    ok = run(keys, src, out, args.action == "pack")
    if args.action == "pack" and args.engine:
        engine_check(keys, out)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
