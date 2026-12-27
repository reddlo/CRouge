"""大白话总检查（docs/design/15-plain-text.md 第三节换词表）：左边的词出现在任何给玩家看的字符串里就报错。

    py -3 -X utf8 tools/story/plain.py                 扫 data 和 src，全报
    py -3 -X utf8 tools/story/plain.py --summary       每个文件只报条数
    py -3 -X utf8 tools/story/plain.py data/story      只扫这个目录或文件（可写几个）

各条线推之前都跑，零条才算过。
只查给玩家看的字：json 里跳过编号、说明这类键（见 SKIP_KEYS）和 flag 名；.gd 里只看字符串字面量，
跳过注释行和 push_error、print、assert 那几行。居民的名字（响得很、先押着……）先抠掉再查，「影响」「声响」这类不算。
单字的词（压、事、口、底、块……）只按它作为术语的写法查，日常说法不拦。
"""
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

# (正则, 该换成什么)
BANNED = [
    (r"瓢", "桶"), (r"舀", "装（水）"),
    (r"(?<![战老木灰米])斗(?![士边])", "桶"),
    (r"有水溢出|溢出的水|水装不下|溢出去的水", "快进过头"),
    (r"一[个团] [0-9.]+ 重的|减 [0-9.]+ 重的气泡", "一个重 N 的（放下的新块）"),   # 统筹 12-27 换词：新块写「重 N」，动块写「N 重量的」
    (r"存 [0-9]+ 重量|把存的|存着东西|秒数最短的物品|秒数最长的|一样重时", "攒、触发最勤／最慢的物品、差不多重"),
    (r"快进约|倒退约", "快进 N 秒（不写「约」）"),
    (r"最重一堆", "最重的一堆"), (r"会计时的物品", "有计时的物品"),             # 统筹 12-27 Gemini 小样
    (r"水位早 |水位晚 ", "水位提前／推迟 N 秒上涨"), (r"最低到四成", "最低降到 40%"), (r"触发一下", "触发一次"),
    (r"把别处同样的块合并", "从别处同一种块里，合并"), (r"各放一个泥巴", "各放一团泥巴"),
    (r"金币再重 [0-9]|就再重 [0-9]", "（每有 1 金币，重量 +N）"), (r"转给我方|转给秒数", "两件事各写真数"),            # 物品身上不说「水」，水只留给桶（统筹 12-27）
    (r"有水流掉|流掉的水|水白白流|白流", "快进白白浪费"),
    (r"流进来的水|流过它的水|不装水|自己装水|装着水的", "被快进的秒数、计时"),     # 水斗、我方的斗都叫桶；战斗、老斗、木盒和物品名（油漆桶、水龙头、栅栏）不算（统筹 12-27）
    (r"(?<![正面])对面", "对方"),
    (r"分量", "重量"), (r"压力", "总重"),
    (r"近段|中段|梢段|梢上|梢那|段界", "内侧、中间、外侧"),
    (r"正下方", "下方"),
    (r"里侧|外侧邻居|两侧邻居", "左边、右边、相邻的物品"),
    (r"落(方|圆|软)(块|泥)?|落块", "放一个重 N 的方块／圆球／泥巴"),
    (r"圆块", "圆球"), (r"软泥", "泥巴"),
    (r"顶气|板底的气|板底下的气", "气泡"),
    (r"接满|白响|响一次|每响|一响|响完|接雨", "每 N 秒、触发"),
    (r"糊住|糊不上|被糊|糊你|糊回", "减速"),
    (r"盖住", "封住"), (r"敞开", "加速"),
    (r"[0-9.一二两三四五六七八九十半]+\s*杯", "快进、倒退 N 秒"),
    (r"钉住", "固定"), (r"敲掉", "削掉 N 重量"), (r"劈开", "拆成两半"),
    (r"吞掉|吞进", "吃掉"),
    (r"归堆|对换", "合并、交换"),
    (r"按再远一段算|按近一段算|再远一段|近一段算|往远里算|往近里算", "当成更靠外（更靠内）计算"),
    (r"板刚歪向|歪向对面|歪向我", "我方变得更重时、对方变得更重时"),
    (r"[薄厚实沉]档", "1 级、2 级、3 级、4 级"),
    (r"★", "3 级解锁"), (r"合档", "合成升级"),
    (r"[滚摞粘顶溢憋套捎攒晃捞]族|第五族|一族", "类型：滚球 堆叠……"),
    (r"「(沿|尖|滑|招)」|带沿|有沿|带尖|带滑|带招", "挡板、尖刺、防减速、嘲讽"),
    (r"肚里|空肚|肚子|肚量", "里面装着、放进去"),
    (r"散件|换件|口和底|换口|换底|衬", "配件、改装"),
    (r"凹痕|道痕|留痕|一道「", "强化"),
    (r"毛病", "缺陷"), (r"弯法", "起始能力"), (r"板材", "木板"),
    (r"托付|捎", "委托、送"),
    (r"[0-9]+\s*块(?!儿|木|板|石|布|地|方)|[两二三四五六七八九十百]+块(?!儿|木|板|石|布|地|方)|一块钱|没花的", "金币"),
    # 统筹 12-28：「一块」「那块」指金币的漏网之鱼（传话管、渔网那几段）
    (r"一块一句|给过一块|多给一块|便宜一块|贵一块|几块钱|「一块。」|你那块。|那块自己跳|躺着一块，", "金币"),
    (r"摊子|摊主|摊上|摊前|进摊|折给|再看一眼", "商店、刷新、出售"),
    (r"小板|野物", "路边战斗"),
    (r"接着压|去明天|压一晚", "开始战斗、继续、下一天"),
    (r"歇一歇|见过的|词表", "暂停、图鉴、名词解释"),
    (r"存好，", "保存并返回标题／保存并退出"),
    (r"输了\s*[0-9]\s*/\s*3", "还能输 N 次"),
    (r"水归", "胜利、失败"),
    (r"认个熟|认熟", "结成搭档"),
    (r"最快的(两件|三件)?物品|最慢的物品", "秒数最短的物品、秒数最长的物品"),
]
BANNED_RE = [(re.compile(p), say) for p, say in BANNED]

NAMES = ["垫子", "一堆", "倒倒", "浅浅", "封口", "晒两天", "一肚子", "响得很", "隔代", "撑着", "拿着呢", "沾光",
         "漏网", "别晃", "两片", "挨个儿", "先押着", "过堂", "没拆", "掂掂", "小的", "薄的", "厚的", "旧提手"]
SKIP_KEYS = {"id", "note", "about", "idea", "deliver_note", "effect_from", "pic", "why", "label", "settle", "args",
             "history_keys_note", "clues_note", "from", "key", "keys", "who", "flag", "flags_all", "flags_none",
             "flags_any", "unflag", "quest", "after", "until", "do", "a", "on", "if", "k", "tag", "tags", "fam",
             "fam2", "shape", "seg", "dent", "role_note", "src", "thing", "source", "when", "need", "bind", "file",
             "path", "kind", "group", "place", "cast", "clue", "hint", "band", "mode", "main", "how", "terms"}
# data 下会显示的字段（统筹 12-26：只认玩家真看得到的；按 src 里谁读它来定）。不在名单里的文件整个不扫。
DISPLAY = [
    ("data/items/", {"name", "flavor"}),
    ("data/parts/actions.json", {"cn", "card", "card_per", "card_n", "card_fall", "card_dyn", "card_own", "card_opp",
                                 "card_whole", "card_neg", "cn_neg", "cn_opp", "card_ripe", "cn_ripe", "card_pull",
                                 "cn_pull", "limit"}),
    ("data/parts/conditions.json", {"cn", "short"}),
    ("data/parts/triggers.json", {"cn", "card"}),
    ("data/systems/dents.json", {"name", "text"}),
    ("data/systems/flaws.json", {"name", "text", "clause", "text_off"}),
    ("data/systems/handles.json", {"name", "text", "unlock"}),
    ("data/systems/parts.json", {"name", "text"}),
    ("data/systems/planks.json", {"name", "text"}),
    ("data/systems/quests.json", {"name", "text"}),
    ("data/systems/day_verbs.json", {"cn"}),
    ("data/run/endings.json", {"stage", "text"}),
    ("data/run/planks.json", {"name", "text"}),
    ("data/run/quests.json", {"name", "inside"}),
    ("data/run/ranks.json", {"text"}),
    ("data/run/wilds.json", {"name", "line"}),
    ("data/run/scenes/", {"title", "stage", "text", "aside", "frames"}),
    ("data/foes/", {"name", "trick", "line"}),
    ("data/story/barks.json", {"text"}),
    ("data/story/ending_lines.json", {"replace", "prefix"}),
    ("data/story/flaws.json", {"nick", "clause", "text"}),
    ("data/story/glossary.json", {"text"}),
    ("data/story/guide.json", {"text", "skip"}),
    ("data/story/handover.json", {"text"}),
    ("data/story/opening.json", {"first_screen", "top_lost", "money_note", "segs"}),
    ("data/story/quests/", {"name", "text", "gain"}),
    ("data/story/scenes/", {"title", "stage", "text", "aside", "frames"}),
    ("data/story/signs.json", {"text", "first_line", "first_line_after_flat"}),
    ("data/story/stalls.json", {"text"}),
    ("data/story/teach.json", {"text", "try"}),
    ("data/story/roles.json", {"role", "show"}),
    ("data/story/terms.json", {"show", "text"}),
]


def display_keys(rel):
    for pre, keys in DISPLAY:
        if rel.startswith(pre):
            return keys
    return None


FLAG_LIKE = re.compile(r"^[^\s。，！？：；、]+\.[^\s。，！？：；、]+$")
GD_STR = re.compile(r'"((?:[^"\\]|\\.)*)"')
GD_SKIP_LINE = re.compile(r"^\s*#|push_error|push_warning|print|assert|preload|load\(|RegEx")
HAN = re.compile(r"[\u4e00-\u9fff]")


def _item_names():
    out = []
    d = os.path.join(ROOT, "data", "items")
    for f in os.listdir(d) if os.path.isdir(d) else []:
        if f.endswith(".json"):
            with open(os.path.join(d, f), encoding="utf-8") as fh:
                out += [it.get("name", "") for it in json.load(fh) if isinstance(it, dict)]
    return sorted({n for n in out if len(n) >= 2}, key=len, reverse=True)


ITEM_NAMES = _item_names()
WILD_NAMES = ["一只瓢虫"]


def strip_names(text):
    """居民名、物品名（豁底瓢、半桶水……）是名字，不算术语。物品名本身由物品线按表另改。"""
    for n in ITEM_NAMES + WILD_NAMES:
        text = text.replace(n, "＿")
    for n in NAMES:
        text = text.replace(n, "＿")
    return text


def hits(text):
    if not HAN.search(text) or FLAG_LIKE.match(text):
        return []
    t = strip_names(text)
    out = []
    for rx, say in BANNED_RE:
        m = rx.search(t)
        if m:
            out.append((m.group(0), say))
    return out


def walk_json(node, path, key, out, keys=None):
    if isinstance(node, str):
        if (key in keys) if keys is not None else (key not in SKIP_KEYS):
            for word, say in hits(node):
                out.append((path, word, say, node))
    elif isinstance(node, dict):
        for k, v in node.items():
            walk_json(v, f"{path}.{k}", k, out, keys)
    elif isinstance(node, list):
        for i, v in enumerate(node):
            walk_json(v, f"{path}[{i}]", key, out, keys)


EXPLICIT = set()


def scan_json(p, out):
    rel = os.path.relpath(p, ROOT).replace("\\", "/")
    keys = display_keys(rel)
    if keys is None and p not in EXPLICIT:
        return
    try:
        with open(p, encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, json.JSONDecodeError):
        return
    walk_json(data, rel, "", out, keys)


# 当键用的字符串（编号、日志键、比较、查表），不给玩家看，不报（统筹 12-27）
KEY_FIELD = re.compile(r'"(k|kind|main|belly|slot|type|group|fam|fam2|tag|shape|id|key)"\s*:\s*$')
KEY_CALL = re.compile(r'(\.(has|get|erase|find|begins_with|ends_with|contains)|\b(check_item|_term|compile|match_item))\(\s*([^()"]*,\s*)?$')
KEY_CONST = re.compile(r'const\s+\w*(KIND|KEY|FAM)\w*\s*:?=\s*\[?[^=]*$')
KEY_LINE = re.compile(r'errs\.append|errors\.append|bad\.append')
CMP_BEFORE = re.compile(r'(==|!=|\bin)\s*$')
CMP_AFTER = re.compile(r'^\s*(==|!=)')
MATCH_BRANCH = re.compile(r'^\s*("[^"]*"\s*,\s*)*"[^"]*"\s*:\s*$')      # match 里一行几个分支
IN_LIST = re.compile(r'\bin\s*\[[^\]]*$')                                  # key in ["…", "…"]
SUBSCRIPT = re.compile(r'\w\[[^\]]*$')                                     # d["…" if x else "…"]
REPLACE_FROM = re.compile(r'\.replace\(\s*$')                               # .replace("要找的", "换成的")
CODE_IDENT = re.compile(r'[a-z_]+\.[a-z_]+\.[a-z_]+')                        # 给开发看的报错里带字段路径
# 只给开发看的文件：战斗日志自检，报错不会到玩家眼前
DEV_FILES = {"src/view/battle/battle_score.gd"}
LIST_FIND = re.compile(r'^[^\]]*\]\s*\.(find|has)\(')                     # ["…", "…"].find(key)
# 实在认不出来、确认是键的个别地方：(文件, 字面)
KEY_ALLOW = {("src/run/scenes_data.gd", "托付")}


def is_key_literal(code, m, rel=""):
    text = m.group(1)
    before, after = code[:m.start()], code[m.end():]
    if (rel, text) in KEY_ALLOW:
        return True
    if len(text) == 1:                                   # 单字的族、标签、形状编号
        return True
    if MATCH_BRANCH.match(code.rstrip("\n")) or IN_LIST.search(before) or LIST_FIND.match(after):
        return True
    if SUBSCRIPT.search(before) or REPLACE_FROM.search(before) or CODE_IDENT.search(text):
        return True
    a = after.lstrip()
    if a.startswith(":") and not a.startswith(":="):     # 字典键、match 分支
        return True
    if CMP_BEFORE.search(before) or CMP_AFTER.match(after):
        return True
    if KEY_FIELD.search(before) or KEY_CALL.search(before) or KEY_CONST.search(before):
        return True
    return False


def scan_gd_line(line, rel=""):
    """一行 gd 里给玩家看的旧词：[(词, 换成什么, 原字符串)]。"""
    if GD_SKIP_LINE.search(line) or KEY_LINE.search(line):
        return []
    code = line.split("  #")[0]
    out = []
    for m in GD_STR.finditer(code):
        if is_key_literal(code, m, rel):
            continue
        for word, say in hits(m.group(1)):
            out.append((word, say, m.group(1)))
    return out


def scan_gd(p, out):
    rel = os.path.relpath(p, ROOT).replace("\\", "/")
    if rel in DEV_FILES:
        return
    with open(p, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            for word, say, text in scan_gd_line(line, rel):
                out.append((f"{rel}:{n}", word, say, text))


# 开发用的命令行（文字版、自动玩家）不给玩家看，不扫
SKIP_DIRS = ("src/cli", "src/audio")


def targets(args):
    roots = [a for a in args if not a.startswith("--")] or ["data", "src"]
    files = []
    for r in roots:
        p = os.path.join(ROOT, r)
        if os.path.isfile(p):
            files.append(p)
            EXPLICIT.add(p)          # 点名的文件（比如引擎导出的成品卡面）不在名单里也全扫
            continue
        for base, _, names in os.walk(p):
            for n in names:
                full = os.path.join(base, n)
                rel = os.path.relpath(full, ROOT).replace("\\", "/")
                if n.endswith((".json", ".gd")) and not rel.startswith(SKIP_DIRS):
                    files.append(full)
    return sorted(files)


def run(args):
    out = []
    for p in targets(args):
        (scan_json if p.endswith(".json") else scan_gd)(p, out)
    return out


def main():
    out = run(sys.argv[1:])
    if "--summary" in sys.argv:
        per = {}
        for where, *_ in out:
            f = re.split(r"[.:\[]", where.replace(".json", "\0").replace(".gd", "\1"))[0]
            f = f.replace("\0", ".json").replace("\1", ".gd")
            per[f] = per.get(f, 0) + 1
        for f, n in sorted(per.items(), key=lambda x: -x[1]):
            print(f"{n:5d}  {f}")
    else:
        for where, word, say, text in out:
            print(f"{where}: 「{word}」换成「{say}」：{text}")
    print(f"换词表左边的词：{len(out)} 处")
    return 1 if out else 0


if __name__ == "__main__":
    sys.exit(main())
