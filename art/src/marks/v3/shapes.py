"""底和部件的占位形状（100 单位见方，部件以中心为原点 -50..50）。
画图线的正式稿到了，放进 art/src/marks/v3/parts/<名字>.svg（同样 100 见方、中心原点），compose.py 会优先用正式稿。
"""

INK, PAPER, PAD_A, PAD_B, WATER = "#181926", "#FFFCF3", "#594469", "#748249", "#60D6E6"

# ---------- 底：画在 0..100 的画布上 ----------

BASES = {
    # 横板：一条木板，高约图高两成、靠底，两道刻缝分三段；seg 指定只能铺的段（一段或两段，垫绿）
    "plank": lambda seg=None: (
        "".join(f'<rect x="{[10, 37, 64][i]}" y="80" width="26" height="12" fill="{PAD_B}"/>'
                for i in ([] if seg is None else [seg] if isinstance(seg, int) else seg))
        + f'<path d="M8 78 H92 V94 H8 Z" fill="none" stroke="{INK}" stroke-width="5"/>'
        + f'<path d="M36 78 V94 M64 78 V94" stroke="{INK}" stroke-width="4"/>'),
    # 配件·口：倒 U 罐口沿，断口（锯齿）朝下
    "mouth": lambda seg=None: (
        f'<path d="M14 58 V28 Q14 14 28 14 H72 Q86 14 86 28 V58 L80 52 L74 58 L68 52 L62 58 V30 H38 V58 L32 52 L26 58 L20 52 Z" fill="{INK}"/>'),
    # 配件·底：U 罐底，壁薄口大，断口朝上；部件压在口上，露出一半以上
    "bottom": lambda seg=None: (
        f'<path d="M12 58 V82 Q12 94 24 94 H76 Q88 94 88 82 V58 L84 62 L80 58 V82 Q80 86 76 86 H24 Q20 86 20 82 V58 L16 62 Z" fill="{INK}"/>'),
    # 配件·垫：扁平垫片，断口在左
    "pad": lambda seg=None: (
        f'<path d="M14 70 L20 74 L14 78 L20 82 L14 86 H86 Q90 86 90 82 V74 Q90 70 86 70 Z" fill="{INK}"/>'),
    # 强化：六边形铁牌，顶角一颗铆钉
    "plate": lambda seg=None: (
        f'<path d="M50 8 L88 28 V74 L50 94 L12 74 V28 Z" fill="{PAPER}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<rect x="45" y="13" width="10" height="10" fill="{INK}"/>'),
    # 缺陷：圆角方瓦，右上缺角，缺角那里裂下一小角（不穿过部件），底下垫紫
    "tile": lambda seg=None: (
        f'<path d="M16 22 H66 L88 44 V84 Q88 90 82 90 H22 Q16 90 16 84 Z" transform="translate(4 4)" fill="{PAD_A}"/>'
        + f'<path d="M14 18 Q14 12 20 12 H62 L86 36 V80 Q86 86 80 86 H20 Q14 86 14 80 Z" fill="{PAPER}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
        + f'<path d="M74 24 L68 36 L76 42 L86 50" fill="none" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>'),
}

# 每种底上部件的槽位：名字 → (中心 x, 中心 y, 大小)；auxl 是 aux 的左右镜像，朝左的箭头放这里
SLOTS = {
    "plank": {"main": (66, 44, 50), "aux": (26, 56, 30), "side": (26, 44, 44), "corner": (22, 22, 32), "under": (62, 52, 48), "on": (64, 26, 36), "auxl": (26, 52, 34)},
    "mouth": {"main": (50, 70, 38), "aux": (76, 76, 24), "corner": (18, 82, 18), "under": (50, 92, 20), "on": (50, 70, 38), "auxl": (24, 76, 24)},
    "bottom": {"main": (50, 50, 46), "aux": (82, 28, 26), "corner": (16, 18, 22), "under": (50, 50, 42), "on": (50, 36, 34), "auxl": (18, 28, 26)},
    "pad": {"main": (50, 40, 40), "aux": (78, 40, 26), "corner": (18, 18, 18), "under": (52, 78, 16), "on": (50, 40, 40), "auxl": (22, 40, 26)},
    "plate": {"main": (50, 54, 40), "aux": (66, 70, 22), "corner": (30, 34, 18), "under": (50, 90, 22), "on": (50, 54, 40), "auxl": (34, 70, 22)},
    "tile": {"main": (42, 52, 40), "aux": (64, 70, 24), "corner": (28, 30, 18), "under": (50, 86, 20), "on": (42, 52, 40), "auxl": (24, 70, 24)},
}

# ---------- 部件：-50..50 ----------

def _arrow(fill=INK):
    return f'<path d="M-42 -12 H10 V-30 L44 0 L10 30 V12 H-42 Z" fill="{fill}"/>'

PARTS = {
    "square": (f'<rect x="-34" y="-34" width="68" height="68" fill="{INK}"/>', "方块：实墨方块，和战斗里的方块同形"),
    "ball": (f'<circle r="38" fill="{INK}"/><path d="M-18 -22 A28 28 0 0 1 20 -24" fill="none" stroke="{PAPER}" stroke-width="7"/>', "圆球：实墨圆，左上一道弧刀"),
    "goo": (f'<path d="M-44 20 Q-40 -20 -10 -24 Q30 -34 40 0 Q48 26 20 30 Q24 46 6 44 Q-4 30 -20 34 Q-46 38 -44 20 Z" fill="{PAD_A}" stroke="{INK}" stroke-width="5"/>', "泥巴：灰紫一摊，往下拉一道丝"),
    "bubble": (f'<path d="M-40 10 Q-46 -14 -24 -18 Q-20 -40 2 -34 Q18 -44 30 -26 Q48 -22 42 2 Q50 22 28 26 Q14 40 -6 30 Q-30 36 -40 10 Z" fill="{PAPER}" stroke="{INK}" stroke-width="6"/>', "气泡：五六个鼓包连成的白团，薄边"),
    "nail": (f'<rect x="-30" y="-44" width="60" height="14" fill="{INK}"/><path d="M-10 -32 H10 L4 40 L0 46 L-4 40 Z" fill="{INK}"/>', "钉子：一颗大头钉，帽宽杆尖（固定）"),
    "lid": (f'<path d="M-44 20 Q-44 -22 0 -24 Q44 -22 44 20 Z" fill="{INK}"/><rect x="-10" y="-38" width="20" height="16" fill="{INK}"/><rect x="-48" y="18" width="96" height="10" fill="{INK}"/>', "盖子：一只扣下来的锅盖，顶上盖钮（封住）"),
    "lid_open": (f'<g transform="rotate(-35 -40 20)"><path d="M-44 20 Q-44 -22 0 -24 Q44 -22 44 20 Z" fill="{INK}"/><rect x="-10" y="-38" width="20" height="16" fill="{INK}"/></g><rect x="-48" y="26" width="96" height="10" fill="{INK}"/>', "掀开的盖子：盖子斜掀起一边（解除封住）"),
    "mud": (f'<path d="M-44 -30 H44 V-6 Q34 6 30 30 Q22 34 20 8 Q10 0 4 20 Q0 40 -8 40 Q-14 20 -18 4 Q-30 0 -34 18 Q-44 20 -44 -6 Z" fill="{PAD_A}" stroke="{INK}" stroke-width="5"/>', "糊泥：一摊从上往下淌的紫泥（减速）"),
    "pour": (f'<g transform="rotate(-30)"><path d="M-30 -30 H24 V30 Q24 40 14 40 H-20 Q-30 40 -30 30 Z" fill="{PAPER}" stroke="{INK}" stroke-width="7"/><path d="M24 -24 L40 -36" stroke="{INK}" stroke-width="7"/></g><path d="M34 -24 Q46 0 36 44" fill="none" stroke="{WATER}" stroke-width="10"/>', "倒水：一只歪着倒水的罐，罐口流出一道水（快进）"),
    "raincup": (f'<path d="M-44 -4 H44 L30 40 H-30 Z" fill="{INK}"/><path d="M-30 0 H30 L22 30 H-22 Z" fill="{PAPER}"/><path d="M-16 -40 l6 14 a6 6 0 0 1 -12 0 Z M14 -44 l6 14 a6 6 0 0 1 -12 0 Z" fill="{WATER}"/>', "敞口接雨：一只大敞口碗，上面落两滴雨（加速）"),
    "bell": (f'<path d="M-34 22 Q-30 -30 0 -32 Q30 -30 34 22 L42 30 H-42 Z" fill="{INK}"/><rect x="-8" y="30" width="16" height="12" fill="{INK}"/><rect x="-6" y="-44" width="12" height="14" fill="{INK}"/>', "铃：一只小铃（触发）"),
    "arrow": (_arrow(), "箭头：粗箭头（推、方向），转角表示方向"),
    "lever": (f'<rect x="-46" y="-8" width="92" height="12" fill="{INK}"/><path d="M0 4 L18 36 H-18 Z" fill="{INK}"/>', "秤杆：一根横杆架在三角支点上，转角表示哪边重（倍数、更重更轻）"),
    "split": (f'<path d="M-36 -34 H-6 L-12 0 L-4 34 H-36 Z M6 -34 H36 V34 H8 L14 0 Z" fill="{INK}"/>', "裂开两半：一块方块从中间裂开，两半分开一点"),
    "blade": (f'<path d="M-40 -40 L30 30 L40 20 Z" fill="{INK}"/><rect x="18" y="-46" width="24" height="12" transform="rotate(45 30 -40)" fill="{INK}"/><rect x="-14" y="8" width="34" height="34" fill="{INK}"/><path d="M-14 8 L20 8 L20 22 Z" fill="{PAPER}"/>', "刀口：一块方块缺了一角，旁边一把斜刀（削）"),
    "wall": (f'<rect x="-10" y="-44" width="20" height="88" fill="{INK}"/><rect x="-24" y="34" width="48" height="10" fill="{INK}"/>', "挡板：一块竖插的挡板"),
    "bucket": (f'<path d="M-36 -34 H36 L28 40 H-28 Z" fill="{INK}"/><path d="M-26 -10 H26 L20 30 H-20 Z" fill="{WATER}"/><path d="M-40 -44 Q0 -66 40 -44" fill="none" stroke="{INK}" stroke-width="7"/>', "水桶：一只带提梁的桶，桶里一截水（装满桶）"),
    "jar": (f'<path d="M-20 -40 H20 V-30 Q40 -24 40 4 Q40 40 0 40 Q-40 40 -40 4 Q-40 -24 -20 -30 Z" fill="{PAPER}" stroke="{INK}" stroke-width="7"/><rect x="-14" y="-6" width="28" height="18" fill="{INK}"/>', "罐子：一只小口罐，肚里一块（攒、吃进去）"),
    "flag": (f'<rect x="-30" y="-44" width="9" height="88" fill="{INK}"/><path d="M-22 -42 L40 -24 L-22 -6 Z" fill="{PAD_B}" stroke="{INK}" stroke-width="5"/>', "三角旗：一根杆上一面三角旗（开场）"),
    "purse": (f'<path d="M-14 -36 H14 L8 -22 Q40 -10 38 18 Q36 42 0 42 Q-36 42 -38 18 Q-40 -10 -8 -22 Z" fill="{PAD_A}" stroke="{INK}" stroke-width="6"/><rect x="-18" y="-26" width="36" height="8" fill="{INK}"/>', "钱袋：一只扎口的小布袋（和钱有关）"),
    "swap": (f'<path d="M-36 -8 Q-36 -36 0 -36 H14 V-46 L38 -28 L14 -10 V-20 H0 Q-20 -20 -20 -8 Z M36 8 Q36 36 0 36 H-14 V46 L-38 28 L-14 10 V20 H0 Q20 20 20 8 Z" fill="{INK}"/>', "交换：一对首尾相接的弯箭头"),
    "tide": (f'<path d="M-4 -2 Q8 -10 20 -2 Q32 6 46 -2 V40 H-4 Z" fill="{WATER}"/><path d="M-30 -46 L-8 -18 H-22 V40 H-38 V-18 H-52 Z" transform="translate(4 0)" fill="{INK}"/>', "涨水：左边一只竖着往上的粗箭头，右边一截水（水位上涨）"),
    "gauge": (f'<rect x="-18" y="-44" width="36" height="88" fill="{PAPER}" stroke="{INK}" stroke-width="7"/><rect x="-11" y="0" width="22" height="37" fill="{WATER}"/>', "水尺：一根竖着的量筒，水到一半（水位过半）"),
    "sink": (f'<rect x="-38" y="-38" width="42" height="42" transform="rotate(-14 -17 -17)" fill="{INK}"/><path d="M-46 10 Q-30 0 -14 10 Q2 20 18 10 Q34 0 46 10 V40 H-46 Z" fill="{WATER}"/>', "掉水：一块歪着的方块半截泡进一道水里，偏左（翻转＝对方的块掉水）"),
    "burst": (f'<path d="M-40 0 L-20 -10 L-30 -36 L-4 -22 L6 -44 L14 -18 L40 -30 L26 -4 L44 12 L18 16 L22 42 L2 22 L-16 40 L-14 14 Z" fill="{PAPER}" stroke="{INK}" stroke-width="6"/>', "破泡：一团炸开的白泡碎片（气泡破了）"),
    "spike": (f'<rect x="-30" y="-40" width="60" height="12" fill="{INK}"/><path d="M-16 -28 H16 L0 44 Z" fill="{INK}"/>', "尖刺：一根往下的尖刺"),
    "brush": (f'<rect x="-6" y="-44" width="12" height="40" fill="{INK}"/><rect x="-30" y="-8" width="60" height="18" fill="{INK}"/><path d="M-30 10 H30 L26 40 H-26 Z" fill="{PAD_B}" stroke="{INK}" stroke-width="5"/>', "刷子：一把扫泥的刷子（清掉减速、刮泥）"),
    "clamp": (f'<path d="M-40 -40 H30 V-20 H-20 V20 H30 V40 H-40 Z" fill="{INK}"/><rect x="14" y="-6" width="30" height="12" fill="{INK}"/>', "夹子：一只 C 形夹（合并、动了我方的块）"),
    "copy": (f'<rect x="-40" y="-40" width="54" height="54" fill="{PAPER}" stroke="{INK}" stroke-width="7"/><rect x="-14" y="-14" width="54" height="54" fill="{INK}"/>', "复制：两块叠着的方片，一空一实（复制别人的效果）"),
    "weight": (f'<path d="M-14 -40 H14 V-30 H-14 Z" fill="{INK}"/><path d="M-22 -28 H22 L40 40 H-40 Z" fill="{INK}"/>', "秤砣：一只梯形秤砣（块更重）"),
    "feather": (f'<path d="M-36 40 Q-30 -20 30 -44 Q20 10 -36 40 Z" fill="{PAPER}" stroke="{INK}" stroke-width="6"/><path d="M-36 40 L18 -26" stroke="{INK}" stroke-width="5"/>', "羽毛：一片羽毛（块更轻）"),
    "roll": (f'<path d="M-46 40 L46 10 V40 Z" fill="{INK}"/><circle cx="-8" cy="0" r="22" fill="{INK}"/><path d="M-20 -10 A14 14 0 0 1 2 -14" fill="none" stroke="{PAPER}" stroke-width="5"/>', "滚球：斜坡上一颗球（圆球滚动；翻转＝对方的圆球）"),
    "landing": (f'<rect x="-22" y="-44" width="44" height="44" fill="{INK}"/><rect x="-44" y="22" width="88" height="12" fill="{INK}"/><path d="M-10 6 H10 L0 18 Z" fill="{INK}"/>', "落下：一块方块悬在一道横线上方（有块放到这一段）"),
    "cross": (f'<rect x="-6" y="-44" width="12" height="88" fill="{PAD_A}"/>' + _arrow().replace('d="M', 'transform="scale(0.9)" d="M'), "过界：一只箭头穿过一道紫色界线（块到了对面、从对面过来）"),
    "spill": (f'<path d="M-36 -20 H36 L28 36 H-28 Z" fill="{INK}"/><path d="M-26 -10 H26 L22 26 H-22 Z" fill="{WATER}"/><path d="M-30 -24 Q-44 -14 -42 20 M30 -24 Q44 -14 42 20" fill="none" stroke="{WATER}" stroke-width="8"/>', "溢出：一只满得往外流的杯子（快进过头、白白浪费）"),
    "morph": (f'<rect x="-44" y="-16" width="32" height="32" fill="{INK}"/><circle cx="26" cy="0" r="18" fill="{INK}"/><path d="M-6 -6 H8 V-12 L16 0 L8 12 V6 H-6 Z" fill="{INK}"/>', "变形：一块方块旁边一颗球（块变了形状）"),
    "dots1": (f'<rect x="-13" y="-13" width="26" height="26" fill="{INK}"/>', "一点：一个小方点（一次）"),
    "dots2": (f'<rect x="-13" y="-34" width="26" height="26" fill="{INK}"/><rect x="-13" y="8" width="26" height="26" fill="{INK}"/>', "两点：两个小方点竖排（第二次、第 2 桶）"),
    "dots3": (f'<rect x="-13" y="-44" width="26" height="24" fill="{INK}"/><rect x="-13" y="-12" width="26" height="24" fill="{INK}"/><rect x="-13" y="20" width="26" height="24" fill="{INK}"/>', "三点：三个小方点竖排（三次、每三次）"),
    "x": (f'<path d="M-40 -28 L-28 -40 L0 -12 L28 -40 L40 -28 L12 0 L40 28 L28 40 L0 12 L-28 40 L-40 28 L-12 0 Z" fill="{INK}"/>', "叉：一个粗叉（不、没有、不生效）"),
    "link": (f'<path d="M-46 0 L-24 -20 V-8 H24 V-20 L46 0 L24 20 V8 H-24 V20 Z" fill="{INK}"/>', "两头箭头：一根两头都有尖的横箭头（左右两边、相邻）"),
    "shield": (f'<path d="M0 -44 L38 -30 Q38 20 0 44 Q-38 20 -38 -30 Z" fill="{PAD_B}" stroke="{INK}" stroke-width="7"/>', "护盾：一块绿色护盾（护着、不被选中）"),
    "hook": (f'<path d="M-6 -44 H6 V14 Q6 30 22 30 Q34 30 34 16 L28 8 L44 4 L44 22 Q40 44 20 44 Q-6 44 -6 16 Z" fill="{INK}"/>', "钩：一只往上弯的钩（勾回、捞）"),
}
