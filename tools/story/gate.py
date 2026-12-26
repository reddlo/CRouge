"""文字闸：06 第 10 节能由脚本查的那几类（词、句式、票数、标点）。"""
import re

BANNED_WORDS = [
    # 他们没有的身体部位
    "眼睛", "眨", "瞪", "耳朵", "鼻", "闻", "嘴角", "微笑", "脸", "皱眉", "手指", "拳", "膝", "心跳", "眼泪",
    # 天上没有的东西、没有的时辰
    "太阳", "月亮", "星", "阳光", "日出", "日落", "几点", "小时", "点钟", "年", "月",
    # 全作不用的词
    "仿佛", "似乎", "某种", "无尽", "命运", "羁绊", "救赎", "治愈", "温柔", "孤独", "灵魂", "意义", "岁月",
    # 当比喻用的沉和轻
    "心里沉甸甸", "沉甸甸", "压力大", "轻松", "分量十足",
    # 这里低是好
    "低落", "高兴", "高升", "抬举", "看高一头", "低声下气",
    # 界面的词
    "攻击", "伤害", "防御", "阵容", "战斗力", "属性", "品质", "流派", "买家", "套路", "打工", "内卷", "躺平",
    "安全感", "情绪", "体验",
    # 题眼不许念出来
    "空着也有空着的好",
    # 桥段
    "改变了我", "教会了我",
]
# 封口嘴里不许有的字
FENGKOU_BANNED = ["我", "沉", "怕"]

PATTERNS = [
    (re.compile(r"不是[^。！？]{0,24}，而是"), "“不是……，而是……”"),
    (re.compile(r"与其[^。！？]{0,24}不如"), "“与其……不如……”"),
    (re.compile(r"也许这就是"), "“也许这就是……”"),
    (re.compile(r"原来[^。！？]{0,24}一直都"), "“原来……一直都……”"),
    (re.compile(r"(舀满?|洒掉|多舀|水斗|斗里)[^。，、；！？]{0,4}格"), "斗里的水论瓢不论格（格只指架上的位置）"),
    (re.compile(r"(架上|架子)[^。，、；！？]{0,4}瓢"), "架上论格不论瓢"),
    (re.compile(r"[他她它](有些|有点|很)?(失落|难过|伤心|开心|害怕|紧张|感动)"), "旁白替人物报心情"),
]

CN_DIGIT = "零一二三四五六七八九"


def cn_num(n):
    """0..99 的中文写法，给票数用。"""
    if n < 10:
        return CN_DIGIT[n]
    tens, ones = divmod(n, 10)
    head = "" if tens == 1 else CN_DIGIT[tens]
    return head + "十" + (CN_DIGIT[ones] if ones else "")


HAND_VOTE = re.compile(r"[零一二三四五六七八九十]{1,4}比[零一二三四五六七八九十]{1,4}")
VOTE = re.compile(r"\{vote:(\d+)\}")
PLACEHOLDER = re.compile(r"\{([^{}]+)\}")


def render(text, total=40):
    """把占位换成大致的长度，用来量字数。"""
    def sub(m):
        key = m.group(1)
        if key.startswith("vote:"):
            n = int(key[5:])
            return cn_num(n) + "比" + cn_num(max(total - n, 0))
        if key in ("dianzi_n", "fengkou_n"):
            return "两千零九"
        return "某某某"
    return PLACEHOLDER.sub(sub, text)


def sentences(text):
    return [s for s in re.split(r"[。！？]", text) if s.strip()]


def check_text(text, who, where, errs, warns):
    """查一段文字。who 是说话的人（旁白为 None）。"""
    if not isinstance(text, str):
        errs.append(f"{where}: 文字不是字符串")
        return
    for w in BANNED_WORDS:
        if w in text:
            errs.append(f"{where}: 退回词“{w}”：{text}")
    for pat, name in PATTERNS:
        if pat.search(text):
            errs.append(f"{where}: 退回句式 {name}：{text}")
    if who == "封口":
        bare = PLACEHOLDER.sub("", text)
        for w in FENGKOU_BANNED:
            if w in bare:
                errs.append(f"{where}: 封口不说“{w}”：{text}")
    for s in sentences(text):
        if s.count("……") >= 2:
            errs.append(f"{where}: 一句里两个以上省略号：{text}")
    if who != "一堆":
        for m in re.finditer("——", text):
            at_edge = m.start() == 0 or m.end() >= len(text.rstrip("。！？”’"))
            if not at_edge:
                errs.append(f"{where}: 破折号只给一堆和被打断的话：{text}")
                break
        if VOTE.search(text):
            errs.append(f"{where}: 票数只有一堆说：{text}")
    else:
        if HAND_VOTE.search(text):
            errs.append(f"{where}: 一堆的票数要写成 {{vote:N}}，不许手写：{text}")
        if "只有四十" in text or "其实四十" in text:
            errs.append(f"{where}: 一堆不许说破四十：{text}")
    if "  " in text or "\n" in text:
        warns.append(f"{where}: 文字里有换行或连着的空格")


def votes(text):
    return [int(x) for x in VOTE.findall(text)]
