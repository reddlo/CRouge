"""从 marks.json 和 shapes.py 生成两份文档：
- docs/design/items/art/marks-typical.md：188 枚每枚一行，加分家表
- docs/design/items/art/batches/marks.md：给画图线的派工单（6 个底、全部部件）

    py -3 -B -X utf8 art/src/marks/v3/doc.py
"""

import collections
import itertools
import json
import math

import compose
from shapes import BASES, PARTS, SLOTS

ROOT, HERE = compose.ROOT, compose.HERE
GROUP_CN = {"planks": "木板", "parts": "配件", "dents": "强化", "flaws": "缺陷"}
BASE_CN = {"plank": "横板", "mouth": "残片·口", "bottom": "残片·底", "pad": "残片·垫", "plate": "六边铁牌", "tile": "缺角裂瓦"}
SLOT_CN = {"main": "正中", "aux": "旁边", "auxl": "左边", "side": "左边（放大）", "corner": "左上角", "under": "贴在下面", "on": "压在上面"}
SEG_CN = ["内侧", "中间", "外侧"]
MIN_LINE = 6          # 结构线下限：最终图宽的 6%（100 单位里 6 个单位）
OUTLINE = 8           # 外轮廓：最终图宽的 8%


def short(p):
    return PARTS[p][1].split("：")[0]


def pose(part):
    """部件的方向说明。"""
    p, rot, flip = part["p"], part.get("rot", 0), part.get("flip")
    if p == "arrow":
        return {0: "朝右", 180: "朝左", -90: "朝上", 90: "朝下"}.get(rot, f"斜 {rot}°")
    if p == "lever":
        return "水平" if rot == 0 else ("左头压低" if rot > 0 else "右头压低")
    if flip:
        return "左右翻过来"
    return ""


def describe(row):
    seg = row.get("seg")
    segs = [] if seg is None else [seg] if isinstance(seg, int) else seg
    head = BASE_CN[row["base"]] + (f"（{'、'.join(SEG_CN[i] for i in segs)}那段垫绿）" if segs else "")
    bits = []
    for part in row["parts"]:
        extra = pose(part)
        bits.append(f"{SLOT_CN[part['slot']]}{short(part['p'])}" + (f"（{extra}）" if extra else ""))
    return head + "；" + "，".join(bits)


def key_part(row):
    main = [p for p in row["parts"] if p["slot"] != "corner"] or row["parts"]
    p = main[0]
    return short(p["p"]) + (f"（{pose(p)}）" if pose(p) else "")


CAT = {
    "放块": {"square", "ball", "goo", "bubble"},
    "轻重": {"lever", "weight", "feather"},
    "水": {"tide", "gauge", "sink", "bucket", "spill", "pour", "raincup"},
    "时机与次数": {"bell", "dots1", "dots2", "dots3", "flag", "x"},
    "方向与邻居": {"arrow", "link", "cross", "swap", "copy"},
    "封、挡、钉": {"lid", "lid_open", "mud", "clamp", "nail", "wall", "shield", "brush"},
    "削、破、拆": {"split", "blade", "spike", "burst"},
    "块的动静": {"roll", "landing", "morph", "jar"},
}


def cat(p):
    return next(k for k, v in CAT.items() if p in v)


def family(row):
    """效果相近归一家。
    木板：除了角上的条件记号，其余部件一样（方向、垫绿的段可以不同）——家里只换条件。
    配件、强化、缺陷：同底、主部件同一类——家里只换主部件（同类里换一样）或旁边那一个。"""
    main = [p for p in row["parts"] if p["slot"] != "corner"] or row["parts"]
    if row["group"] == "planks":
        return (row["group"], row["base"], "＋".join(sorted(short(p["p"]) for p in main)))
    return (row["group"], row["base"], cat(row["parts"][0]["p"]))


def nearest(out):
    """每枚在同组里最像的一枚（48 像素部件层剪影重合最高）。"""
    best = {}
    for g in GROUP_CN:
        ids = [k for k, v in out.items() if v[0]["group"] == g]
        smalls = {k: compose.small(out[k][2]) for k in ids}
        bare = {}
        for a, b in itertools.combinations(ids, 2):
            ra, rb = out[a][0], out[b][0]
            for r in (ra, rb):
                kb = (r["base"], json.dumps(r.get("seg")))
                if kb not in bare:
                    bare[kb] = compose.small(compose.raster(compose.mark_svg({**r, "parts": []})))
            # 垫绿的段不同也只是底不同，按同一块光板扣（取不垫绿的那块），比的是部件
            base = compose.small(compose.raster(compose.mark_svg({**ra, "seg": None, "parts": []})))
            iou, _ = compose.similar(smalls[a], smalls[b], base)
            for x, y in ((a, b), (b, a)):
                if x not in best or iou > best[x][1]:
                    best[x] = (y, iou)
    return best


def diff_text(a, b):
    pa = collections.Counter((p["p"], p["slot"], pose(p)) for p in a["parts"])
    pb = collections.Counter((p["p"], p["slot"], pose(p)) for p in b["parts"])
    only_a = [f"{short(p)}{('（' + s + '）') if s else ''}" for (p, _, s) in (pa - pb)]
    only_b = [f"{short(p)}{('（' + s + '）') if s else ''}" for (p, _, s) in (pb - pa)]
    bits = []
    if a.get("seg") != b.get("seg"):
        bits.append("垫绿的段不同")
    if only_a or only_b:
        bits.append(f"它有{'、'.join(only_a) or '—'}，那枚有{'、'.join(only_b) or '—'}")
    return "；".join(bits) or "只差位置"


def typical(rows, out, best):
    L = ["# 物品后面的小图标：188 枚（拼图版）", "",
         "木板 84、配件 66、强化 24、缺陷 14，共 188 枚。名字和效果以 `src/cli/rules_sys_dump.gd` 导出的玩家文字为准。",
         "这张表由 `art/src/marks/v3/doc.py` 从 `art/src/marks/v3/marks.json` 生成。要改某一枚，改 marks.json（或 rows.py 的规则、OVERRIDE），再重新生成，不要直接改这份文档。", "",
         "## 怎么拼", "",
         "- 每枚 = 一个底 + 一到三个部件。底 6 个：横板（木板）、残片·口／底／垫（配件，按装的位置分三种外形）、六边铁牌（强化）、缺角裂瓦（缺陷）。部件清单和画法见 [派工单](batches/marks.md)。",
         "- 槽位：正中放主效果（木板上靠右、放大）；旁边放补一句的小部件；左上角放触发条件，**一枚最多一个**，比主部件小；贴在下面、压在上面给气泡、钉子用。",
         "- 次数用小方点竖排，几次几个点；「×」表示不能、不会。",
         "- 触发用铃。对方那边的同一个条件，把记号左右翻过来（滚球、掉水）。只能铺在某一段的木板，那一段（或两段）垫绿。",
         "- 部件盖住底的地方自动留一圈纸色空隙。只用墨、纸、垫紫、垫绿四色加水蓝，水蓝只在带水的部件上。",
         "- 检查（`compose.py check`）：同组两两在 48 像素下比部件层剪影和颜色，现在 0 对分不开；0 枚出框、多色、超过三个部件。", "",
         "占位总图（96、48、24 像素三档并排）：`art/src/marks/v3/sheets/planks.png`、`parts.png`、`dents.png`、`flaws.png`。", ""]
    for g, cn in GROUP_CN.items():
        items = [r for r in rows if r["group"] == g]
        L += [f"## {cn}（{len(items)} 枚）", "",
              "| 编号 | 名字 | 玩家看到的效果 | 画什么 | 一眼认出它的部件 | 最像谁，怎么分开 |", "|---|---|---|---|---|---|"]
        for r in items:
            other, iou = best[r["id"]]
            o = out[other][0]
            L.append(f"| `{r['id']}` | {r['name']} | {r['text'].replace('|', '／')} | {describe(r)} | {key_part(r)} | "
                     f"{o['name']}（`{other}`，重合 {iou:.2f}）：{diff_text(r, o)} |")
        L.append("")
    fams = collections.defaultdict(list)
    for r in rows:
        fams[family(r)].append(r)
    L += ["## 分家", "",
          "效果相近的归一家。木板：除了角上的条件记号其余部件都一样，家里只换条件（箭头方向、垫绿的段跟着效果走）。配件、强化、缺陷：同底、主部件同一类（放块、轻重、水、时机与次数、方向与邻居、封挡钉、削破拆、块的动静），家里只换主部件或旁边那一个。",
          f"共 {len(fams)} 家。", "",
          "| 组 | 底 | 家（木板写共有的部件，其余写主部件那一类） | 枚数 | 成员 |", "|---|---|---|---|---|"]
    for (g, base, label), members in sorted(fams.items(), key=lambda kv: (list(GROUP_CN).index(kv[0][0]), -len(kv[1]))):
        L.append(f"| {GROUP_CN[g]} | {BASE_CN[base]} | {label} | {len(members)} | "
                 + "、".join(f"{m['name']}" for m in members) + " |")
    count = collections.Counter(GROUP_CN[g] for (g, _, _) in fams)
    L += ["", "每组几家：" + "，".join(f"{k} {v} 家" for k, v in count.items()) + "。", ""]
    return "\n".join(L)


def part_usage(rows):
    use = collections.defaultdict(list)
    for r in rows:
        for p in r["parts"]:
            use[p["p"]].append((r, p))
    return use


REUSE = {
    "square": "板上方块（`src/view/screens/term_pictures.gd` 的 blocks()，名词解释「方」）",
    "ball": "板上圆球（同上，「圆」）",
    "goo": "板上泥巴（同上，「软」）",
    "bubble": "板上气泡（同上，「气」）",
    "mud": "状态图标「糊住」 `art/src/marks/states/goo.svg`",
    "lid": "状态图标「盖住」 `art/src/marks/states/lid.svg`",
    "lid_open": "状态图标「敞开」 `art/src/marks/states/open.svg`",
    "raincup": "名词解释「敞」（加速）",
    "pour": "名词解释「灌」（快进）",
    "jar": "族标「攒」 `art/src/marks/families/zan.svg`",
    "roll": "族标「滚」 `art/src/marks/families/gun.svg`",
    "spill": "族标「溢」 `art/src/marks/families/yi.svg`",
    "wall": "名词解释「沿」（挡板，强化 `yan` 旧图）",
    "spike": "名词解释「尖」（强化 `jian` 旧图）",
    "lever": "名词解释「板平／臂」（差不多重、倍数）",
}


def dispatch(rows):
    use = part_usage(rows)
    L = ["# 派工单：小图标的底和部件（188 枚拼图用）", "",
         "188 枚不逐张画，只画 6 个底和下面这些部件，`art/src/marks/v3/compose.py` 按 `marks.json` 拼出全部 188 张（分层 SVG + 192 见方 PNG）。",
         "现在用的是占位的简单形状（`art/src/marks/v3/shapes.py`），布局和分得开已经按占位调过。正式稿到了直接放进 `art/src/marks/v3/parts/`，重跑 `compose.py write` 就换上，不用再调位置；6 个底和全部部件都是正式稿以后，`compose.py write --assets` 才会写进游戏资源（有占位稿会拒绝）。", "",
         "## 交稿格式", "",
         "- 部件：`art/src/marks/v3/parts/<名字>.svg`，画布 100×100（`viewBox=\"-50 -50 100 100\"`），**锚点在画布中心 (0,0)**，形状居中、外沿顶到 ±44 左右，四边留 6 不画。",
         "- 底：`art/src/marks/v3/parts/base-<名字>.svg`，画布 100×100（`viewBox=\"0 0 100 100\"`），**锚点在左上角 (0,0)**，就是最终图的坐标；底的位置和大小照占位稿不动（部件槽位是按它摆的）。",
         "- 只用墨 `#181926`、纸 `#FFFCF3`、垫紫 `#594469`、垫绿 `#748249` 四色，加水蓝 `#60D6E6`，水蓝只画水。不要渐变、不要半透明。",
         "- 不用自己留白边：拼图时部件下面自动垫一圈纸色空隙（约最终图宽 7%），免得黑连黑。",
         "- 横板「只能铺某段」的垫绿段由脚本画（一段、两段都是），底稿里不画。底稿要是有纸色填色，把填色单独放进 `<g id=\"fill\">…</g>`，脚本把垫绿插在它后面、刻缝和外轮廓下面；没有填色层就让三段里留透明。刻缝照占位位置：x 36、64，段的范围见 `shapes.py` 的 `SEG_RECTS`。\n- 交稿前跑 `compose.py check`：垫绿段看不见会退回。改了 compose.py 的人跑 `compose.py selftest`：占位形状原样存成正式稿再拼，188 枚要逐像素一致。", "",
         "## 线宽（按 48 像素看）", "",
         f"最终图 192 见方，在物品格子里只有 48 像素。线宽一律按**最终图宽**算，比物品图粗：",
         "",
         f"| 档 | 占最终图宽 | 192 图上 | 48 像素下 | 用在哪 |", "|---|---|---|---|---|",
         f"| 粗 | {OUTLINE}% | {OUTLINE * 1.92:.0f} 像素 | {OUTLINE * 0.48:.1f} 像素 | 底的外轮廓、部件的外轮廓 |",
         f"| 中 | {MIN_LINE}% | {MIN_LINE * 1.92:.0f} 像素 | {MIN_LINE * 0.48:.1f} 像素 | 结构线（刻缝、裂、提梁、箭杆）；**这是下限，不许更细** |",
         "| 没有细档 | — | — | — | 比 6% 还细的细节，要么画成实心块，要么不画 |", "",
         "部件画在自己的 100 画布上，拼图时按槽位缩小，所以**画布里的线要按缩放放粗**：画布里线宽 = 最终线宽 ÷ 缩放。下表每个部件给了它常用槽位的缩放和画布里的最小结构线宽。缩到 0.3 以下的部件（角上的条件记号、旁边的小部件），线宽会超过画布的 20%，基本就是实心剪影，镂空只留一两道纸色刀口。", "",
         "## 六个底", "",
         "| 底 | 用在 | 画什么 | 占位里的位置（100 单位） | 槽位（中心 x, y, 大小） |", "|---|---|---|---|---|"]
    base_desc = {
        "plank": ("木板 84", "一条横板，高约图高两成、靠底，两道刻缝分内、中、外三段；上面留给部件：主部件（做什么）大、放右边，条件（什么时候）小、放左上角，没有条件时第二个部件放大占满左边", "x 8–92，y 78–94"),
        "mouth": ("配件·口 22", "倒 U 罐口沿，实墨，断口（锯齿）朝下", "x 14–86，y 14–58"),
        "bottom": ("配件·底 22", "U 形罐底，壁薄（约 8）、口大，实墨，断口（锯齿）在两壁顶上；部件压在口上，露出一半以上", "x 12–88，y 58–94"),
        "pad": ("配件·垫 22", "扁平垫片，实墨，断口（锯齿）在左", "x 14–90，y 70–86"),
        "plate": ("强化 24", "竖六边形铁牌，粗墨框纸白里，顶角一颗方铆钉", "x 12–88，y 8–94"),
        "tile": ("缺陷 14", "圆角方瓦，右上缺角，缺角那里裂下一小角（裂缝只在右上，不穿过部件），底下错开垫一块紫", "x 14–90，y 12–90"),
    }
    for b in BASES:
        used, what, box = base_desc[b]
        slots = "；".join(f"{SLOT_CN[k]} {v}" for k, v in SLOTS[b].items())
        L.append(f"| `base-{b}` {BASE_CN[b]} | {used} | {what} | {box} | {slots} |")
    L += ["", f"## 部件（{len(use)} 个）", "",
          "按用到的次数排。「沿用」一栏有现成稿的照现成稿缩画，不重画。",
          "",
          "| 名字 | 画什么 | 用几枚 | 常用槽位（缩放） | 画布里结构线至少 | 沿用 | 例子 |", "|---|---|---|---|---|---|---|"]
    for p, uses in sorted(use.items(), key=lambda kv: -len(kv[1])):
        slots = collections.Counter()
        scales = {}
        for r, part in uses:
            k = SLOTS[r["base"]][part["slot"]][2] / 100 * part.get("scale", 1.0)
            slots[part["slot"]] += 1
            scales[part["slot"]] = min(scales.get(part["slot"], 9), k)
        top = slots.most_common(2)
        slot_txt = "、".join(f"{SLOT_CN[s]}（{scales[s]:.2f}）" for s, _ in top)
        kmin = min(scales[s] for s, _ in top)
        line = math.ceil(MIN_LINE / kmin)
        ex = "、".join(f"{r['name']}" for r, _ in uses[:3])
        L.append(f"| `{p}` | {PARTS[p][1]} | {len(uses)} | {slot_txt} | {line} | {REUSE.get(p, '新画')} | {ex} |")
    L += ["", "## 交稿以后", "",
          "1. 放进 `art/src/marks/v3/parts/`，跑 `py -3 -B -X utf8 art/src/marks/v3/compose.py check`：出框、多色、水蓝、同组 48 像素分不开都会报。",
          "2. 过了跑 `compose.py write`，拼图出到 `art/src/marks/v3/out/`，四张总图进 `art/src/marks/v3/sheets/`；全部正式稿到齐后跑 `compose.py write --assets`，PNG 进 `assets/art/marks/planks|parts|dents|flaws`，文件名不变，游戏那边不用改。",
          "3. 有一枚要单独调（换部件、挪位置），改 `rows.py` 的 OVERRIDE，不改正式部件。", ""]
    return "\n".join(L)


def main():
    rows = compose.load()
    out, bad, clashes = compose.build(rows)
    best = nearest(out)
    (ROOT / "docs/design/items/art/marks-typical.md").write_text(typical(rows, out, best), "utf8")
    (ROOT / "docs/design/items/art/batches/marks.md").write_text(dispatch(rows), "utf8")
    print("写好 marks-typical.md 和 batches/marks.md")


if __name__ == "__main__":
    main()
