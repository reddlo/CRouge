"""物品图拼墙：用游戏里现在用的贴图（assets/art/items/<id>/<级>.png）拼成整张 PNG，给主人看。

次序照 docs/design/items/art/order.md，名字取 data/items/*.json 里现在的 name。
所有图按同一个比例缩，格子多的就宽，和游戏里一样看得出大小。底色是货卡纸色 CutTheme.PAPER。

用法（在仓库根目录跑）：
  py -3 -X utf8 tools/art/wall.py first3              头三天 112 件，一级、四级两种版式各出一份
  py -3 -X utf8 tools/art/wall.py all                 全部 324 件
  py -3 -X utf8 tools/art/wall.py gundan shiban 5 7   编号或次序号的清单
选项：
  --tiers 1|4|both   只出一级 / 一排四级 / 两种都出（默认 both）
  --name <名字>      输出文件名前缀（默认 first3、all 或 list）
  --out <目录>       输出目录（默认 art/src/items/v3/wall）
  --art <目录>       换一套贴图目录，新旧对比用
输出：<out>/<名字>-1级-<页>.png、<out>/<名字>-4级-<页>.png，宽 1900，一张放不下就分张。
"""
from __future__ import annotations

import argparse
import glob
import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
ORDER_MD = ROOT / "docs/design/items/art/order.md"
ITEMS_GLOB = str(ROOT / "data/items/*.json")
ART = ROOT / "assets/art/items"
FONT = ROOT / "art/style/font/NotoSansSC.ttf"
FIRST3 = 112

PAPER = (0xFF, 0xFC, 0xF3)       # CutTheme.PAPER，货卡纸色
INK = (0x18, 0x19, 0x26)         # CutTheme.INK
GREY = (0x8A, 0x86, 0x7C)
RULE = (0xE6, 0xE0, 0xD0)

WIDTH = 1900
MARGIN = 48
PAGE_MAX_H = 2600
HEADER_H = 96


@dataclass(frozen=True)
class Layout:
    tiers: tuple[int, ...]
    scale: float        # 贴图缩放：1 格原图宽 214
    gap_tier: int       # 同一件四级之间的空
    slots: int          # 一行分几栏；一件占「格数」栏，在占的栏里居中
    label_h: int
    name_size: int


LAYOUTS = {
    1: Layout((0,), 0.62, 0, 10, 56, 26),
    4: Layout((0, 1, 2, 3), 0.46, 14, 4, 60, 26),
}


@dataclass(frozen=True)
class Item:
    rank: int
    id: str
    name: str
    cells: int


def load_order() -> list[tuple[int, str]]:
    rows = []
    for line in ORDER_MD.read_text(encoding="utf-8").splitlines():
        m = re.match(r"^\| (\d+) \| `([a-z0-9_]+)` \|", line)
        if m:
            rows.append((int(m.group(1)), m.group(2)))
    if not rows:
        sys.exit(f"order.md 里没读到次序表：{ORDER_MD}")
    return rows


def load_names() -> dict[str, str]:
    names: dict[str, str] = {}
    for f in sorted(glob.glob(ITEMS_GLOB)):
        for it in json.loads(Path(f).read_text(encoding="utf-8")):
            if isinstance(it, dict) and "id" in it and "name" in it:
                names.setdefault(it["id"], it["name"])
    return names


def pick(args: list[str], order: list[tuple[int, str]]) -> tuple[list[tuple[int, str]], str]:
    if args == ["first3"]:
        return order[:FIRST3], "first3"
    if args == ["all"]:
        return order, "all"
    by_rank = dict(order)
    by_id = {i: r for r, i in order}
    out = []
    for a in args:
        if a.isdigit() and int(a) in by_rank:
            out.append((int(a), by_rank[int(a)]))
        elif a in by_id:
            out.append((by_id[a], a))
        else:
            sys.exit(f"不认识：{a}（要么是 order.md 里的次序号，要么是编号）")
    return out, "list"


def make_items(chosen: list[tuple[int, str]], names: dict[str, str]) -> list[Item]:
    items = []
    for rank, iid in chosen:
        meta = ART / iid / "meta.json"
        if not meta.exists():
            sys.exit(f"{iid} 没有贴图：{meta}")
        cells = json.loads(meta.read_text(encoding="utf-8"))["cells"]
        items.append(Item(rank, iid, names.get(iid, iid), cells))
    return items


def load_tier(iid: str, tier: int, scale: float) -> Image.Image:
    im = Image.open(ART / iid / f"{tier}.png").convert("RGBA")
    w, h = im.size
    return im.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.LANCZOS)


@dataclass
class Block:
    item: Item
    imgs: list[Image.Image]
    w: int
    h: int


def build_blocks(items: list[Item], lay: Layout) -> list[Block]:
    blocks = []
    for it in items:
        imgs = [load_tier(it.id, t, lay.scale) for t in lay.tiers]
        w = sum(i.width for i in imgs) + lay.gap_tier * (len(imgs) - 1)
        h = max(i.height for i in imgs)
        blocks.append(Block(it, imgs, w, h))
    return blocks


def flow(blocks: list[Block], lay: Layout) -> list[list[Block]]:
    """按次序从左往右填栏，一件占格数那么多栏，填不下换行。"""
    rows: list[list[Block]] = [[]]
    used = 0
    for b in blocks:
        if rows[-1] and used + b.item.cells > lay.slots:
            rows.append([])
            used = 0
        rows[-1].append(b)
        used += b.item.cells
    return [r for r in rows if r]


def row_height(row: list[Block], lay: Layout) -> int:
    return max(b.h for b in row) + lay.label_h + 28


def paginate(rows: list[list[Block]], lay: Layout) -> list[list[list[Block]]]:
    pages: list[list[list[Block]]] = [[]]
    h = HEADER_H
    for r in rows:
        rh = row_height(r, lay)
        if pages[-1] and h + rh > PAGE_MAX_H - MARGIN:
            pages.append([])
            h = HEADER_H
        pages[-1].append(r)
        h += rh
    return pages


def text_c(d: ImageDraw.ImageDraw, cx: float, y: float, s: str, font, fill) -> None:
    w = d.textlength(s, font=font)
    d.text((cx - w / 2, y), s, font=font, fill=fill)


def draw_page(rows: list[list[Block]], lay: Layout, title: str, path: Path) -> None:
    height = HEADER_H + sum(row_height(r, lay) for r in rows) + MARGIN
    page = Image.new("RGB", (WIDTH, height), PAPER)
    d = ImageDraw.Draw(page)
    f_title = ImageFont.truetype(str(FONT), 30)
    f_name = ImageFont.truetype(str(FONT), lay.name_size)
    f_small = ImageFont.truetype(str(FONT), 17)
    d.text((MARGIN, 30), title, font=f_title, fill=INK)
    d.line((MARGIN, HEADER_H - 12, WIDTH - MARGIN, HEADER_H - 12), fill=INK, width=2)

    y = HEADER_H
    for ri, row in enumerate(rows):
        rh = row_height(row, lay)
        img_h = max(b.h for b in row)
        slot_w = (WIDTH - 2 * MARGIN) / lay.slots
        last = ri == len(rows) - 1
        x0 = MARGIN
        for b in row:
            span = slot_w * b.item.cells
            x = x0 + (span - b.w) / 2
            ix = x
            for t, im in zip(lay.tiers, b.imgs):
                iy = y + 14 + (img_h - im.height) // 2
                page.paste(im, (round(ix), round(iy)), im)
                if len(lay.tiers) > 1:
                    text_c(d, ix + im.width / 2, y + 14 + img_h + 2, f"{t + 1}级", f_small, GREY)
                ix += im.width + lay.gap_tier
            cx = x + b.w / 2
            ny = y + 14 + img_h + (24 if len(lay.tiers) > 1 else 6)
            label = b.item.name
            nw = d.textlength(label, font=f_name)
            rank = f"{b.item.rank}"
            rw = d.textlength(rank, font=f_small)
            lx = cx - (nw + 8 + rw) / 2
            d.text((lx, ny + 7), rank, font=f_small, fill=GREY)
            d.text((lx + rw + 8, ny), label, font=f_name, fill=INK)
            x0 += span
        y += rh
        if not last:
            d.line((MARGIN, y - 8, WIDTH - MARGIN, y - 8), fill=RULE, width=1)
    page.save(path, optimize=True)


def run(items: list[Item], tiers: int, name: str, out: Path, scope: str) -> list[Path]:
    lay = LAYOUTS[tiers]
    pages = paginate(flow(build_blocks(items, lay), lay), lay)
    paths = []
    kind = "一级" if tiers == 1 else "四级"
    for n, rows in enumerate(pages, 1):
        count = sum(len(r) for r in rows)
        first = rows[0][0].item.rank
        lastr = rows[-1][-1].item.rank
        title = f"物品图 · {scope} · {kind} · 第 {n}/{len(pages)} 张（次序 {first}–{lastr}，{count} 件）"
        p = out / f"{name}-{tiers}级-{n}.png"
        draw_page(rows, lay, title, p)
        paths.append(p)
    return paths


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("what", nargs="+", help="first3、all，或编号/次序号清单")
    ap.add_argument("--tiers", choices=["1", "4", "both"], default="both")
    ap.add_argument("--name")
    ap.add_argument("--out", default=str(ROOT / "art/src/items/v3/wall"))
    ap.add_argument("--art", help="换一套贴图目录（默认 assets/art/items），新旧对比用")
    a = ap.parse_args()
    if a.art:
        global ART
        ART = Path(a.art).resolve()

    chosen, default_name = pick(a.what, load_order())
    items = make_items(chosen, load_names())
    scope = {"first3": f"头三天 {FIRST3} 件", "all": f"全部 {len(items)} 件"}.get(default_name, f"清单 {len(items)} 件")
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    name = a.name or default_name
    for old in out.glob(f"{name}-*级-*.png"):
        old.unlink()
    tiers = [1, 4] if a.tiers == "both" else [int(a.tiers)]
    for t in tiers:
        for p in run(items, t, name, out, scope):
            print(p.relative_to(ROOT) if p.is_relative_to(ROOT) else p)


if __name__ == "__main__":
    main()
