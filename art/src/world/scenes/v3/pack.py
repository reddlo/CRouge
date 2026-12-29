"""场景图（v3 平涂）交稿检查、出图、拼图。仓库根目录运行：

    py -3 -B -X utf8 art/src/world/scenes/v3/pack.py check [名字 ...]
    py -3 -B -X utf8 art/src/world/scenes/v3/pack.py pack  [名字 ...] [--engine]
    py -3 -B -X utf8 art/src/world/scenes/v3/pack.py wall 批名 [名字 ...]       拼一张：每张场景缩小排开，四层分开再叠一张
    都可加 --src 目录（源稿，默认本目录）、--out 目录（成品，默认 assets/art/scenes/v3，不碰游戏现在用的旧图）。
    --from-png：没有源稿时拿 assets/art/scenes 里现在的旧图当输入空跑（天、水、前景三层；天肚子、前景肚子空着）。

源稿：<src>/<名字>.svg，3840×2160，说明见 docs/design/scenes/art.md 和 docs/design/scenes/batches/。
- 分层（<g id>）：sky（天兜布边）、sky_belly（天肚子遮罩，一大块纸白）、water（交空的，水由程序画）、
  ground（前景：板、岸、桩、摊子、家什）、belly（前景里要装水的缸，只有水口那张有，别的留空）。
- 根节点 data-layout 写 甲、乙 或 特例。
- 颜色只许墨、纸、垫色甲、垫色乙；水蓝不许出现（水由程序画）。线宽三档 52、32、16（物品 512 画布 26/16/8 的两倍）。
成品（写到 --out）：<名字>-sky.png、<名字>-sky-belly.png（遮罩）、<名字>.png（前景）、<名字>-belly.png（有才出），
meta.json 记每张的 layout 和天肚子、前景肚子的外框。游戏那边换成新分层由界面线接，这里不改 assets/art/scenes 的旧图。
检查：颜色、分层、水层是空的、留白区里没有墨、远跷跷板在布局位置、天肚子拉到最低时不压远跷跷板。
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
sys.path.insert(0, str(ROOT / "art/src/items/v3"))
import pack as items  # noqa: E402

OLD = ROOT / "assets/art/scenes"
OUT = ROOT / "assets/art/scenes/v3"
W, H = 3840, 2160
LAYERS = ("sky", "sky_belly", "water", "ground", "belly")
WIDTHS = {52.0, 32.0, 16.0}
# 十二张，三批（docs/design/scenes/batches/）
BATCHES = [["dangzhong", "shuikou", "shaichang"],
           ["banfeng", "fengkoujia", "title"],
           ["night8_eve", "ending_settle", "ending_moved", "ending_household", "ending_tonight", "ending_flat"]]
NAMES = {"dangzhong": "中街", "shuikou": "水口", "shaichang": "晒场", "banfeng": "板缝底下", "fengkoujia": "最低处",
         "title": "标题", "night8_eve": "第八晚", "ending_settle": "先住下", "ending_moved": "动了一下",
         "ending_household": "本户", "ending_tonight": "今晚我来", "ending_flat": "平"}
ALL = [k for b in BATCHES for k in b]
LAYOUT = {"dangzhong": "甲", "shuikou": "甲", "title": "甲", "shaichang": "乙", "banfeng": "乙"}
LAYOUTS = {   # docs/design/scenes/art.md 第二节「坐标」（12-27 按各页实际窗口校正）
    "甲": {"plank": [2800, 830, 3650, 830], "stand": [200, 330, 1200, 910], "landmark": [1500, 200, 1200, 1040],
          "sky_belly": [1700, 0, 1280, 360], "near": 1240},
    "乙": {"plank": [190, 830, 1040, 830], "stand": [2440, 330, 1200, 910], "landmark": [1140, 200, 1200, 1040],
          "sky_belly": [860, 0, 1280, 360], "near": 1240},
}
EVENT_WINDOW = (168, 1366)   # 事件页露出的 y 范围（上面状态栏、下面文字板）
SKY_STRETCH = 1.25   # 新场景天坠到最低时天层竖着拉 1.25 倍（scenery.gd 的 NEW_SKY_STRETCH，12-27 从 1.89 收小）
SKY_GAP = 100        # 肚子和远跷跷板左右重叠时，坠到最低也要离板面这么多


FADE_ON = True
FADE, FADE_FAR = 0.35, 0.55   # 往纸色混多少：背景整层、远景


def fade(pic, k):
    """整层颜色往纸色混 k（透明度不动）。"""
    paper = Image.new("RGBA", pic.size, (0xFF, 0xFC, 0xF3, 255))
    mixed = Image.blend(pic.convert("RGBA"), paper, k)
    mixed.putalpha(pic.getchannel("A"))
    return mixed


class Scene(items.Tier):
    ALLOWED = set(LAYERS)
    REQUIRED = LAYERS
    def problems(self):
        out = [p for p in super().problems() if not p.startswith("缺层")]
        missing = [n for n in LAYERS if n not in self.layers]
        if missing:
            out.append(f"缺层 {missing}")
        layout = self.root.get("data-layout")
        if layout not in ("甲", "乙", "特例"):
            out.append(f"data-layout 要写 甲、乙 或 特例，现在是 {layout!r}")
        for el in self.root.iter():
            raw = el.get("stroke-width")
            if raw and float(raw) not in WIDTHS:
                out.append(f"线宽 {raw} 不在 52、32、16 三档里")
            for attr in ("fill", "stroke"):
                if (el.get(attr) or "").upper() == items.WATER.upper():
                    out.append("画了水蓝（水由程序画）")
        if "water" in self.layers and self.render({"water"}, (0, 0, W, H), (W // 4, H // 4)).getchannel("A").getbbox():
            out.append("水层不是空的")
        return sorted(set(out))

    def layers_png(self):
        size = (W, H)
        view = (0, 0, W, H)
        detached, removed = self.detach(view, size)
        try:
            out = {k: self.render({k}, view, size) for k in ("sky", "sky_belly", "ground", "belly") if k in self.layers}
        finally:
            for parent, i, el in reversed(removed):
                parent.insert(i, el)
        for line, hole in (("sky", "sky_belly"), ("ground", "belly")):
            if line in out and hole in out:
                ink = out[line]
                r, g, b, a = ink.split()
                dark = Image.merge("RGB", (r, g, b)).convert("L").point(lambda v: 255 if v < 90 else 0)
                dark = ImageChops.multiply(dark, a.point(lambda v: 255 if v >= 128 else 0))
                out[hole].putalpha(ImageChops.subtract(out[hole].getchannel("A"), dark))
        if False:
            # 天肚子遮罩扣掉天兜自己的墨线：程序在遮罩里画雨水，线照旧压在水上面（统筹 12-27）
            ink = self.render({"sky"}, view, size)
            r, g, b, a = ink.split()
            dark = Image.merge("RGB", (r, g, b)).convert("L").point(lambda v: 255 if v < 90 else 0)
            dark = ImageChops.multiply(dark, a.point(lambda v: 255 if v >= 128 else 0))
            mask = out["sky_belly"]
            mask.putalpha(ImageChops.subtract(mask.getchannel("A"), dark))
        self.detached = detached
        if FADE_ON:
            # 背景整层往纸色混，远景子组 id="far" 再淡一档；居民、主角是另画的，保持全黑（统筹 12-27）
            far = self.far_only(view, size)
            if far is not None:
                ground = fade(self.render_without_far(view, size), FADE)
                base = fade(far, FADE_FAR)
                base.alpha_composite(ground)
                out["ground"] = base
            elif "ground" in out:
                out["ground"] = fade(out["ground"], FADE)
            if "sky" in out:
                out["sky"] = fade(out["sky"], FADE)
        return out

    DETACH = ("plank", "logo")   # 标题：ground 里这两组单独出图，程序让 plank 绕 pivot 一沉一浮、logo 叠在最上（统筹 12-27）
    # 结局各给一处慢动作（统筹 12-27）：这一组单独出图，程序让它动，其余不动
    MOVE = {"ending_settle": "hero", "ending_moved": "hero", "ending_flat": "sealed", "ending_household": "splash"}

    def _group(self, gid):
        ground = self.layers.get("ground")
        return None if ground is None else next((el for el in ground.iter() if el.get("id") == gid), None)

    def detach(self, view, size):
        """{组名: 单独的图}，并把这些组从 ground 里拿掉（调用方渲染完 ground 再还原）。"""
        res, removed = {}, []
        name = Path(self.path).stem
        for gid in self.DETACH + ((self.MOVE[name],) if name in self.MOVE else ()):
            el = self._group(gid)
            if el is None:
                continue
            body = items.ET.tostring(el, encoding="unicode")
            res[gid] = items.raster(f'<svg xmlns="{items.SVG}" width="{size[0]}" height="{size[1]}" viewBox="0 0 {W} {H}">{body}</svg>')
            parent = next(p for p in self.layers["ground"].iter() if el in list(p))
            removed.append((parent, list(parent).index(el), el))
            parent.remove(el)
        return res, removed

    def pivot(self):
        el = self._group("pivot")
        if el is None:
            return None
        body = items.ET.tostring(el, encoding="unicode")
        pic = items.raster(f'<svg xmlns="{items.SVG}" width="{W // 4}" height="{H // 4}" viewBox="0 0 {W} {H}">{body}</svg>')
        box = pic.getchannel("A").getbbox()
        return [round((box[0] + box[2]) / 2 * 4), box[1] * 4] if box else None

    def _far(self):
        ground = self.layers.get("ground")
        return None if ground is None else next((el for el in ground.iter() if el.get("id") == "far"), None)

    def far_only(self, view, size):
        far = self._far()
        if far is None:
            return None
        body = items.ET.tostring(far, encoding="unicode")
        return items.raster(f'<svg xmlns="{items.SVG}" width="{size[0]}" height="{size[1]}" viewBox="0 0 {W} {H}">{body}</svg>')

    def render_without_far(self, view, size):
        _, removed = self.detach(view, size)
        try:
            return self._render_without_far(view, size)
        finally:
            for parent, i, el in reversed(removed):
                parent.insert(i, el)

    def _render_without_far(self, view, size):
        far = self._far()
        parent = next(el for el in self.layers["ground"].iter() if far in list(el))
        i = list(parent).index(far)
        parent.remove(far)
        try:
            return self.render({"ground"}, view, size)
        finally:
            parent.insert(i, far)


def png_layers(name: str) -> dict:
    """空跑：旧图三层当 sky、ground，水层不收，天肚子和前景肚子空着。"""
    res = {}
    for key, suffix in (("sky", "-sky"), ("ground", "")):
        p = OLD / f"{name}{suffix}.png"
        if p.exists():
            res[key] = Image.open(p).convert("RGBA").resize((W, H))
    res["sky_belly"] = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return res


def ink_in(pic: Image.Image, box) -> int:
    x, y, w, h = box
    crop = pic.crop((x, y, x + w, y + h)).convert("RGBA")
    px = crop.getdata()
    return sum(1 for r, g, b, a in px if a > 128 and r < 60 and g < 60 and b < 70)


def problems_of(name: str, layers: dict, layout: str, from_png: bool) -> list[str]:
    out = []
    lay = LAYOUTS.get(layout)
    if lay and "ground" in layers:
        stand = lay["stand"]
        small = layers["ground"].resize((W // 8, H // 8))
        n = ink_in(small, [v // 8 for v in stand])
        if n > 40:
            out.append(f"居民留白区（{stand}）里有墨 {n * 64} 像素左右")
    sb = layers.get("sky_belly")
    if sb is not None:
        box = sb.getchannel("A").getbbox()
        if not box and not from_png:
            out.append("没有天肚子")
        if box and lay:
            # 按水平位置查（统筹 12-27）：肚子和远跷跷板左右不重叠就放行；重叠时坠到最低也要离板面 SKY_GAP 以上
            px0, py, px1 = lay["plank"][0], lay["plank"][1], lay["plank"][2]
            overlap = box[0] < px1 and box[2] > px0
            low = box[3] * SKY_STRETCH
            if overlap and low > py - SKY_GAP:
                out.append(f"天肚子和远跷跷板左右重叠，坠到最低时下沿约 {low:.0f}，离板面（y {py}）不到 {SKY_GAP}")
    return out


def run(keys, src, out, write, from_png, engine):
    meta = {"size": [W, H], "layouts": LAYOUTS, "scenes": {}}
    bad = 0
    for name in keys:
        svg = src / f"{name}.svg"
        scene_obj = None
        if from_png:
            layers, problems, layout = png_layers(name), [], LAYOUT.get(name, "特例")
        elif svg.exists():
            s = Scene(svg)
            layers, problems, layout = s.layers_png(), s.problems(), s.root.get("data-layout") or ""
            scene_obj = s
        else:
            print("没有源稿", svg.name)
            bad += 1
            continue
        problems += problems_of(name, layers, layout, from_png)
        print(("退回 " if problems and not from_png else "通过 ") + name + ("：" + "；".join(problems) if problems else ""))
        if problems and not from_png:
            bad += 1
            continue
        if write:
            out.mkdir(parents=True, exist_ok=True)
            entry = {"name": NAMES.get(name, name), "layout": layout}
            for k, pic in layers.items():
                suffix = {"sky": "-sky", "sky_belly": "-sky-belly", "ground": "", "belly": "-belly"}[k]
                if k in ("sky_belly", "belly"):
                    a = pic.getchannel("A")
                    if not a.getbbox():
                        continue
                    mask = Image.new("RGBA", pic.size, "white")
                    mask.putalpha(a)
                    pic = mask
                    entry[k] = list(a.getbbox())
                pic.save(out / f"{name}{suffix}.png")
            for gid, pic in getattr(scene_obj, "detached", {}).items() if scene_obj else []:
                pic.save(out / f"{name}-{gid}.png")
                entry[gid] = list(pic.getchannel("A").getbbox() or [])
            if scene_obj and scene_obj.pivot():
                entry["pivot"] = scene_obj.pivot()
            meta["scenes"][name] = entry
    if write and meta["scenes"]:
        path = out / "meta.json"
        old = json.loads(path.read_text("utf8")) if path.exists() else {}
        old.setdefault("scenes", {}).update(meta["scenes"])
        old.update({"size": meta["size"], "layouts": meta["layouts"]})
        path.write_text(json.dumps(old, ensure_ascii=False, indent=1) + "\n", "utf8", newline="\n")
        print("已写入", out)
        if engine:
            godot = "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
            subprocess.run([godot, "--headless", "--path", str(ROOT), "--import"], cwd=ROOT, capture_output=True, timeout=1800)
            rel = out.relative_to(ROOT).as_posix()
            r = subprocess.run([godot, "--headless", "--path", str(ROOT), "-s", "res://art/src/items/v3/tex_check.gd", "--",
                                f"dir:res://{rel}"], cwd=ROOT, capture_output=True, text=True, encoding="utf-8",
                               errors="replace", timeout=1200)
            print("\n".join(x for x in r.stdout.splitlines() if x.startswith("TEX_"))[-300:])
    print(f"{len(keys)} 张，{bad} 张有问题")
    return bad


def wall(name, keys, src, out, from_png):
    """每张一行：叠好的整张 + 天、天肚子、前景、前景肚子四层小图，下面写名字和布局。"""
    font = ImageFont.truetype(str(ROOT / "art/style/font/NotoSansSC.ttf"), 26)
    big, small, gap = (768, 432), (256, 144), 20
    rows = []
    for k in keys:
        if from_png:
            layers = png_layers(k)
        elif (src / f"{k}.svg").exists():
            layers = Scene(src / f"{k}.svg").layers_png()
        elif (out / f"{k}.png").exists():
            layers = {"sky": Image.open(out / f"{k}-sky.png").convert("RGBA"), "ground": Image.open(out / f"{k}.png").convert("RGBA")}
        else:
            continue
        rows.append((k, layers))
    width = gap + big[0] + gap + 4 * (small[0] + gap)
    img = Image.new("RGB", (width, gap + len(rows) * (big[1] + 60)), (255, 252, 243))
    d = ImageDraw.Draw(img)
    for r, (k, layers) in enumerate(rows):
        y = gap + r * (big[1] + 60)
        full = Image.new("RGBA", (W, H), (242, 239, 231, 255))
        for key in ("sky", "sky_belly", "ground", "belly"):
            if key in layers:
                full.alpha_composite(layers[key])
        img.paste(full.resize(big).convert("RGB"), (gap, y))
        x = gap + big[0] + gap
        for key, label in (("sky", "天"), ("sky_belly", "天肚子"), ("ground", "前景"), ("belly", "前景肚子")):
            tile = Image.new("RGBA", (W, H), (210, 206, 196, 255))
            if key in layers:
                tile.alpha_composite(layers[key])
            img.paste(tile.resize(small).convert("RGB"), (x, y))
            d.text((x, y + small[1] + 4), label, font=font, fill=(24, 25, 38))
            x += small[0] + gap
        d.text((gap, y + big[1] + 6), f"{NAMES.get(k, k)}  {k}  布局 {LAYOUT.get(k, '特例')}", font=font, fill=(24, 25, 38))
    folder = HERE / "wall"
    folder.mkdir(exist_ok=True)
    path = folder / f"{name}.png"
    img.save(path, optimize=True)
    print(path.relative_to(ROOT))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("action", choices=["check", "pack", "wall"])
    ap.add_argument("names", nargs="*")
    ap.add_argument("--src", type=Path, default=HERE)
    ap.add_argument("--out", type=Path, default=OUT)
    ap.add_argument("--from-png", action="store_true")
    ap.add_argument("--engine", action="store_true")
    a = ap.parse_args()
    src, out = a.src.resolve(), a.out.resolve()
    if a.action == "wall":
        if not a.names:
            raise SystemExit("wall 要给批名")
        wall(a.names[0], a.names[1:] or ALL, src, out, a.from_png)
        return
    keys = a.names or (ALL if a.from_png else sorted(p.stem for p in src.glob("*.svg")))
    sys.exit(1 if run(keys, src, out, a.action == "pack", a.from_png, a.engine) else 0)


if __name__ == "__main__":
    main()
