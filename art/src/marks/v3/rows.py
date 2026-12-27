"""从玩家看到的效果文字（src/cli/rules_sys_dump.gd 导出的 .scratch/sys_text.json）生成 188 枚的拼图数据 marks.json。
木板、配件按关键词自动配部件；强化、缺陷手写。生成一次以后 marks.json 可以手改，手改的行在 OVERRIDE 里记一笔，重新生成不会丢。

    py -3 -X utf8 art/src/marks/v3/rows.py
"""

import json
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
GROUP = {"木板": "planks", "配件": "parts", "强化": "dents", "缺陷": "flaws"}


# 次数：小方点竖排，几次几个点。试过「三」字刻痕加箭头（sheets/count-try.png 下排），48 像素下像菜单图标，不用
COUNT = {1: "dots1", 2: "dots2", 3: "dots3"}


def P(p, slot="main", rot=0, flip=False, scale=1.0):
    return {"p": p, "slot": slot, "rot": rot, "flip": flip, "scale": scale}


def block_of(s):
    if "圆球" in s:
        return "ball"
    if "泥巴" in s:
        return "goo"
    if "气泡" in s:
        return "bubble"
    return "square"


def condition(c):
    """触发条件 → 角上一个小记号（最多一个）。"""
    rules = [
        ("气泡破", "burst"), ("圆球滚动", "roll"), ("掉水", "sink"), ("水位过半", "gauge"), ("水位", "tide"),
        ("装满", "bucket"), ("战斗开始", "flag"), ("白白浪费", "spill"), ("快进过头", "spill"),
        ("被减速", "mud"), ("解除封住", "lid_open"), ("有块放到", "landing"), ("对方那边", "cross"),
        ("动了我方", "clamp"), ("变了形状", "morph"), ("挡住圆球", "wall"),
    ]
    if "差不多重" in c:
        return P("lever", "corner")
    if "被快进" in c:
        return P("pour", "corner")
    if "轻时" in c or "更轻" in c:
        return P("feather", "corner")
    if "变得更重" in c:
        return P("weight", "corner", flip="对方" in c)
    for key, part in rules:
        if key in c:
            # 同一个记号，对方的那一侧就左右翻过来
            mine = key in ("圆球滚动", "掉水") and "对方" in c[max(0, c.find(key) - 6):c.find(key)]
            return P(part, "corner", flip=mine, scale=0.85 if part == "lid_open" else 1.0)
    if "更重" in c or "更轻" in c or "差不多重" in c or "不比" in c:
        rot = 0 if "差不多" in c else (-14 if "我方" in c else 14)
        return P("lever", "corner", rot=rot)
    return None


def action(a):
    """主效果 → 一到两个部件。"""
    blk = block_of(a)
    if "变成" in a:
        m = re.search(r"的(方块|圆球|泥巴|块)(?:的一部分)?变成(方块|圆球|泥巴)", a)
        if m:
            return [P(block_of(m.group(1)), "aux", ), P(block_of(m.group(2)), "main")]
    if "拆成两半" in a:
        return [P("split")]
    if "固定" in a:
        return [P(blk), P("nail", "on", scale=0.8)]
    if "推下水" in a or "掉水" in a and "推" in a:
        return [P("arrow", "main", rot=20), P("sink", "aux")]
    if "推" in a or "往外" in a or "推到" in a:
        rot = 180 if "内侧" in a else 0
        return [P("arrow", "main", rot=rot), P(blk, "aux")]
    if "削掉" in a:
        return [P("blade"), *( [P(blk, "aux")] if blk != "square" else [])]
    if "气泡" in a and "贴" in a:
        return [P("bubble", "under")]
    if "戳破" in a:
        return [P("spike"), P("bubble", "aux")]
    if "交换" in a:
        return [P("swap")]
    if "合并" in a:
        return [P("clamp"), P(blk, "aux")]
    if "吃掉" in a or "吞" in a:
        return [P("jar")]
    if "攒" in a:
        return [P("jar"), P("square", "aux")]
    if "倍数" in a:
        return [P("lever", rot=(-16 if "+1" in a else 16))]
    if "三段" in a:
        return [P("lever", rot=(-16 if "内侧 ×3" in a else 0))]
    if "推迟" in a:
        return [P("tide"), P("wall", "aux")]
    if "提前" in a:
        return [P("tide"), P("arrow", "aux", rot=-90)]
    if "倒退" in a:
        return [P("pour", flip=True), P("pour", "aux", scale=0.8)]
    if "快进" in a:
        return [P("pour")]
    if "加速" in a:
        return [P("raincup")]
    if "减速" in a:
        return [P("mud")]
    if "封住" in a:
        return [P("lid")]
    if "清掉" in a:
        return [P("brush"), P("mud", "aux")]
    if "各放一个" in a:
        return [P(blk), P(COUNT[3], "aux")]
    if "更重时，放到更外" in a:
        return [P(blk), P("arrow", "aux")]
    if "再放一次" in a:
        return [P("copy"), P("arrow", "aux", rot=180)]
    if "下一个块重量增加" in a:
        return [P("weight"), P("arrow", "aux", rot=0)]
    if "重量 +" in a or "放的块重量" in a or "更重" in a:
        return [P("weight")]
    if "挡板" in a:
        return [P("wall")]
    if "放" in a:
        return [P(blk)]
    return [P("bell")]


def plank_row(r):
    text = r["text"]
    seg = None
    SEG = {"内侧": 0, "中间": 1, "外侧": 2}
    m = re.search(r"只能铺在(内侧|中间|外侧)(?:或(内侧|中间|外侧))?。", text)
    if m:
        seg = SEG[m.group(1)] if not m.group(2) else [SEG[m.group(1)], SEG[m.group(2)]]
    body = re.sub(r"只能铺在.*?。|只能从包裹那里买到。", "", text)
    cond, act = (body.split("：", 1) + [""])[:2] if "：" in body else ("", body)
    if "三段" in cond or "挡板" in cond:   # 「三段的倍数反过来：……」「这一段有挡板。挡住圆球时：……」冒号前不是条件
        cond, act = ("", body) if "三段" in cond else (cond, act)
    parts = action(act or cond)
    c = condition(cond)
    if c and len(parts) < 3:
        parts.append(c)
    return {"base": "plank", "seg": seg, "parts": parts[:3]}


def part_row(r):
    k = r["id"]
    text = r["text"]
    if k.startswith("k"):
        c = condition(text.replace("改成", "").split("触发")[0]) or P("bell", "corner")
        c["slot"] = "main"
        extra = []
        if "右边没有物品" in text:
            c = P("x")
            extra = [P("arrow", "aux")]
        elif "第 2 桶" in text:
            extra = [P(COUNT[2], "aux")]
        elif "右边" in text:
            extra = [P("arrow", "aux", rot=0)]
        elif "左边" in text:
            extra = [P("arrow", "aux", rot=180)]
        elif "正对面" in text:
            extra = [P("arrow", "aux", rot=-90)]
        elif "前 8 秒" in text or "战斗开始" in text and "flag" != c["p"]:
            extra = [P("flag", "aux", scale=0.8)]
        elif "每 3 次" in text:
            extra = []
            c = P(COUNT[3])
        elif "每 2 秒" in text:
            c = P("bell")
            extra = [P(COUNT[1], "aux")]
        return {"base": "mouth", "seg": None, "parts": [c] + extra}
    if k.startswith("d"):
        return {"base": "bottom", "seg": None, "parts": action(text)[:2]}
    return {"base": "pad", "seg": None, "parts": PAD.get(k, [P("bell")])}


PAD = {
    "c01": [P("copy")], "c02": [P(COUNT[3])], "c03": [P("swap")], "c04": [P("arrow", rot=90), P("shield", "aux")],
    "c05": [P("shield")], "c06": [P("flag")], "c07": [P("bell"), P("arrow", "aux", rot=180)],
    "c08": [P("copy"), P("arrow", "aux", rot=180)], "c09": [P("feather")], "c10": [P("weight")],
    "c11": [P("bell", scale=0.6), P(COUNT[3], "aux")], "c12": [P("square"), P("ball", "aux")],
    "c13": [P("arrow", rot=180)], "c14": [P("arrow"), P("square", "aux")], "c15": [P("goo")],
    "c16": [P("ball")], "c17": [P("bell"), P("arrow", "aux", rot=0)], "c18": [P("arrow", rot=-30), P(COUNT[1], "aux")],
    "c19": [P("raincup"), P("flag", "aux")], "c20": [P("mud"), P("flag", "aux")],
    "c21": [P("copy"), P("arrow", "aux", rot=0)], "c22": [P("pour", flip=True)],
}

DENTS = {
    "jian": [P("spike")], "daiqi": [P("bubble")], "yan": [P("wall"), P("ball", "aux")],
    "furuan": [P("goo")], "gai": [P("lid"), P("mud", "corner")], "gezhe": [P("wall"), P("raincup", "aux")],
    "daoliu": [P("pour", flip=True)], "tiezhe": [P("morph")], "qiangsheng": [P("bucket")],
    "busuan": [P("jar"), P("square", "aux")], "ji": [P("raincup"), P("flag", "corner")], "zhanzhu": [P("nail"), P("square", "aux")],
    "she": [P("jar")], "daixiao": [P("square", ), P("arrow", "aux", rot=180)],
    "kongxiang": [P("copy"), P("x", "aux")], "zhaozhe": [P("copy"), P(COUNT[1], "aux")],
    "xiaosheng": [P("shield")], "tiantou": [P("weight")], "men": [P("pour"), P("flag", "corner")],
    "aishu": [P("bucket"), P("bell", "aux")], "duban": [P("tide"), P(COUNT[3], "aux")],
    "shu": [P("link"), P("raincup", "aux")], "rang": [P("link"), P("shield", "aux")], "nian": [P("copy"), P("link", "aux")],
}

FLAWS = {
    "1": [P("bell"), P(COUNT[1], "aux")], "2": [P("bell"), P("mud", "aux")], "3": [P("bell"), P("x", "aux")],
    "4": [P("wall"), P("x", "aux")], "5": [P("lever", rot=14)], "6": [P("gauge")],
    "7": [P("feather")], "8": [P("sink")], "9": [P("arrow", rot=180), P("square", "aux")],
    "10": [P("lid"), P("link", "aux")], "11": [P("pour"), P("x", "aux")], "12": [P("bell"), P("cross", "aux")],
    "13": [P("jar"), P("nail", "aux")], "14": [P(COUNT[3]), P("x", "aux")],
}

# 自动规则不合适、手改过的行：编号 → 整行（base 不写就用组的底）
OVERRIDE = {
    # 我方圆球滚，对方的也跟着滚（每场三次）：角上我方滚球，正中翻过来的滚球是对方的
    "lunban": {"base": "plank", "seg": None, "parts": [P("roll", flip=True), P(COUNT[3], "aux"), P("roll", "corner")]},
    # 挡住圆球时把那一堆变成方块：圆球变方块，角上挡板
    "bianban": {"base": "plank", "seg": 2, "parts": [P("ball", "aux"), P("square"), P("wall", "corner")]},
}


def main():
    rows = json.loads((ROOT / ".scratch/sys_text.json").read_text("utf8"))["rows"]
    out = []
    for r in rows:
        g = GROUP[r["kind"]]
        if g == "planks":
            d = plank_row(r)
        elif g == "parts":
            d = part_row(r)
        elif g == "dents":
            d = {"base": "plate", "seg": None, "parts": DENTS[r["id"]]}
        else:
            d = {"base": "tile", "seg": None, "parts": FLAWS[r["id"]]}
        if d["base"] == "plank" and not any(x["slot"] == "corner" for x in d["parts"]):
            for part in d["parts"]:   # 木板没有条件记号时，旁边那个部件放大占满左边
                if part["slot"] == "aux":
                    part["slot"] = "side"
        for part in d["parts"]:   # 朝左的箭头放到左边，左右一眼分开
            if part["p"] == "arrow" and part["slot"] == "aux" and part["rot"] == 180:
                part["slot"] = "auxl"
        d = OVERRIDE.get(r["id"], d)
        out.append({"id": r["id"], "group": g, "name": r["who"], "text": r["text"], **d})
    (HERE / "marks.json").write_text(json.dumps(out, ensure_ascii=False, indent=1), "utf8")
    print(len(out), "枚写入", HERE / "marks.json")


if __name__ == "__main__":
    main()
