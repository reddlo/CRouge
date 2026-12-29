"""文字闸（英文版，docs/design/22-english.md 第 1 节）：残留中文、标点、忌讳词、句子长短、票数、名字写法。"""
import json
import os
import re

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

CJK = re.compile(r"[\u3000-\u303f\u3400-\u9fff\uff00-\uffef]")
# 22 号第 1 节第 5 条：不用的标点
BAD_PUNCT = [
    (re.compile(r"[‘’“”]"), "弯引号（用直引号 ' \"）"),
    (re.compile(r"[—–]"), "长横（拆成两句）"),
    (re.compile(r"…"), "省略号字符（要停顿写三个点 ...）"),
    (re.compile(r";"), "分号（拆成两句）"),
    (re.compile(r"!\s*!|!\?|\?!"), "感叹号连着用"),
]

# 忌讳词（整词，不分大小写）。出处写在每组前面。
BANNED_WORDS = [
    # 22 第 1 节第 2 条：像说话，但不用这些缩写
    "gonna", "wanna", "gotta", "ain't", "kinda", "sorta", "dunno", "lemme", "gimme",
    # 第 4 条：中文味的词
    "elder", "elders", "honorable", "honor", "fate", "destiny", "tea ceremony", "jade", "bamboo", "ancestor", "ancestors",
    "humble", "lose face", "save face", "saving face", "losing face", "give face",
    # 第 5 条：生僻俚语、脏话、网络梗
    "damn", "hell", "crap", "heck", "lol", "omg", "bro", "dude", "yolo", "sus", "cringe", "vibe", "vibes",
    # 第 6 条：美式拼写
    "colour", "favourite", "neighbour", "neighbours", "grey", "centre", "metre", "realise", "apologise",
    # 第 9 条：世界里没有的东西
    "person", "people", "human", "humans", "man", "woman", "men", "women", "boy", "girl", "guy", "guys",
    "electric", "electricity", "engine", "motor", "phone", "city", "cities", "clock", "o'clock",
    "hour", "hours", "minute", "minutes", "week", "weeks", "month", "months", "year", "years",
    "sun", "moon", "star", "stars", "sunrise", "sunset", "sunlight",
    # 他们没有的身体部位（06 第 10 节，世界设定照旧）
    "eye", "eyes", "ear", "ears", "nose", "smile", "smiles", "smiled", "finger", "fingers", "fist", "knee", "knees",
    "heartbeat", "frown", "frowns",
    # 难词：初中课本以外、一看就是书面语的（第 1 条）
    "perhaps", "however", "therefore", "thus", "indeed", "shall", "whom", "merely", "furthermore", "moreover",
    "nevertheless", "regarding", "utilize", "commence", "purchase", "inquire", "obtain", "sufficient", "approximately",
    "immediately", "assist", "request", "require", "remain", "depart", "arrive", "observe", "attempt",
    # 界面的词、规则词表以外的旧叫法（第 2 节）
    "damage", "attack", "defense", "enemy", "enemies", "opponent", "opponents", "gold", "money", "bucks", "cash",
    "battle", "resident", "residents", "villager", "villagers", "quest", "quests", "buff", "debuff", "stun",
]
BANNED_RE = re.compile(r"(?<![A-Za-z'])(" + "|".join(re.escape(w) for w in sorted(BANNED_WORDS, key=len, reverse=True)) + r")(?![A-Za-z])", re.I)

# 封口（Jar）嘴里不许有的词：它只说满，不说重，不说怕
FENGKOU_BANNED = re.compile(r"\b(heavy|heavier|heaviest|scared|afraid|fear|fears|worried)\b", re.I)

PATTERNS = [
    (re.compile(r"\b(?:an? |the )?(\w{3,}) is (?:an? |the )?\1\b(?!')", re.I), "「X is X」这种对仗"),
    (re.compile(r"\bit is said\b|\bas the saying goes\b|\bold saying\b|\bthey say that\b", re.I), "老话、谚语"),
    (re.compile(r"\b(it|they) (feel|feels|felt) (a little |a bit |very |so )?(sad|happy|lonely|scared|nervous|moved)\b", re.I), "旁白替角色报心情"),
    (re.compile(r"\bnot only\b.*\bbut also\b", re.I), "not only ... but also"),
]

SENTENCE_WORDS = 22   # 22 第 1 节第 2、10 条：长短句换着来，但一句超过 22 个词就拆
# 第 6 条：居民说话和旁白里一到十写单词。规则词（Night 8、level 4、fight 1、3-slot、x2）和选项、价钱除外
SMALL_DIGIT = re.compile(r"(?<![\w.+\-x])(?<!Night )(?<!night )(?<!level )(?<!Level )(?<!fight )(?<!Difficulty )(?<!Day )(?<!day )([1-9]|10)(?![\w%]|-slot|\.\d)")
# 第 10 条：别写成电报。五句以上、句句不超过四个词，就是太碎（Jar、Little One 的口气本来就短，不查）
TERSE_OK = {"封口", "小的", "全场"}
HAND_VOTE = re.compile(r"\b\d+ to \d+\b")
VOTE = re.compile(r"\{vote:(\d+)\}")
PLACEHOLDER = re.compile(r"\{([^{}]+)\}")

PLACES_EN = ["Main Street", "Above Main Street", "High Street", "The Bottom", "The Yard", "The Waterside", "Under the Planks"]
PEOPLE_EN = ["Mat", "Beans", "Flip", "Fixer Flip", "Drip", "Jar", "Pole", "Balloon", "Bell", "Boxes", "Sack", "Stump", "Brush",
             "Net", "Bottle", "Thin", "Thick", "Hoop", "Pawn", "Pipe", "Parcel", "Doc", "Little One", "Old Handle"]


def render(text, total=40):
    """把占位换成大致的长度，用来量字数。"""
    def sub(m):
        key = m.group(1)
        if key.startswith("vote:"):
            n = 40 if key[5:] == "all" else int(key[5:])
            return f"{n} to {max(total - n, 0)}"
        if key in ("dianzi_n", "fengkou_n"):
            return "2009"
        return "Xxxxxxx"
    return PLACEHOLDER.sub(sub, text)


def elen(text):
    """英文的长度：占位填上以后，不算空格的字符数。"""
    return len(re.sub(r"\s", "", render(text or "")))


def sentences(text):
    return [s for s in re.split(r"(?<=[.!?])[\"')]*\s+", text.strip()) if s.strip(" .!?\"'")]


_names = {}


def official_names():
    """两个词以上的正式名字：物品、委托、地点、居民。用来查大小写和连写。"""
    if _names:
        return _names
    out = set(PLACES_EN) | {"Fixer Flip", "Little One", "Old Handle"}
    d = os.path.join(ROOT, "data", "items")
    for f in sorted(os.listdir(d)) if os.path.isdir(d) else []:
        if f.endswith(".json"):
            with open(os.path.join(d, f), encoding="utf-8") as fh:
                rows = json.load(fh)
            for it in rows if isinstance(rows, list) else rows.get("items", []):
                if isinstance(it, dict) and it.get("name"):
                    out.add(it["name"])
    for n in out:
        words = n.split()
        if len(words) >= 2 and not CJK.search(n) and words[0] not in ("A", "An", "The") or n in PLACES_EN:
            core = n[4:] if n.startswith("The ") else n
            _names[core] = re.compile(r"(?<![A-Za-z])" + r"[\s-]?".join(re.escape(w) for w in core.split()) + r"(?![A-Za-z])", re.I)
    return _names


# 这些正式名字的小写写法是平常话，不算写错
COMMON = {"Little One", "Old Handle", "Bottom", "Yard", "Waterside", "Under the Planks"}


_strip = []


def strip_names(text):
    """物品、木板、配件、强化、缺陷、委托的名字先摘掉再查忌讳词（Cash Box 里的 Cash 不算），统筹 12-29。"""
    if not _strip:
        names = set()

        def walk(o):
            if isinstance(o, dict):
                for k, v in o.items():
                    if k == "name" and isinstance(v, str) and v and not CJK.search(v):
                        names.add(v)
                    walk(v)
            elif isinstance(o, list):
                for v in o:
                    walk(v)
        data = os.path.join(ROOT, "data")
        for base, _dirs, files in os.walk(data):
            rel = os.path.relpath(base, data).replace("\\", "/")
            if rel.split("/")[0] == "foes":
                continue
            for f in files:
                if f.endswith(".json"):
                    try:
                        with open(os.path.join(base, f), encoding="utf-8") as fh:
                            walk(json.load(fh))
                    except (OSError, ValueError):
                        pass
        _strip.extend(sorted(names, key=len, reverse=True) or [""])
    for n in _strip:
        if n and n in text:
            text = text.replace(n, "X")
    return text


def check_names(text, where, errs):
    for name, pat in official_names().items():
        for m in pat.finditer(text):
            got = m.group(0)
            if got == name:
                continue
            if name in COMMON and got == got.lower():
                continue
            if got.lower() == name.lower() and got == got.lower() and len(name.split()) == 2 and name.split()[0].lower() in ("old", "big", "little", "small", "long", "half", "empty", "broken", "wet", "thick"):
                continue   # old shoe、big door 这类平常话
            errs.append(f"{where}: 名字要写成「{name}」，现在是「{got}」：{text}")


def check_text(text, who, where, errs, warns, digits=False):
    """查一段文字。who 是说话的人（旁白为 None；编号还是中文那一套）。"""
    if not isinstance(text, str):
        errs.append(f"{where}: 文字不是字符串")
        return
    if CJK.search(text):
        errs.append(f"{where}: 残留中文或中文标点：{text}")
        return
    for pat, name in BAD_PUNCT:
        if pat.search(text):
            errs.append(f"{where}: 不用{name}：{text}")
    if text.count("...") > 1:
        errs.append(f"{where}: 一段里最多一处三个点：{text}")
    bare = PLACEHOLDER.sub("X", text)
    for m in BANNED_RE.finditer(strip_names(bare)):
        errs.append(f"{where}: 忌讳词「{m.group(1)}」：{text}")
    for pat, name in PATTERNS:
        if pat.search(bare):
            errs.append(f"{where}: 退回句式 {name}：{text}")
    for s in sentences(bare):
        n = len(s.split())
        if n > SENTENCE_WORDS:
            errs.append(f"{where}: 一句 {n} 个词，拆开（最多 {SENTENCE_WORDS}）：{s}")
    if not digits:
        m = SMALL_DIGIT.search(bare)
        if m:
            errs.append(f"{where}: 说话和旁白里一到十写单词（{m.group(1)}）：{text}")
    ss = sentences(bare)
    if who not in TERSE_OK and len(ss) >= 5 and all(len(x.split()) <= 4 for x in ss):
        warns.append(f"{where}: 太碎，像电报，用 and、so、but 连起来：{text}")
    if who == "封口":
        m = FENGKOU_BANNED.search(bare)
        if m:
            errs.append(f"{where}: Jar 不说「{m.group(1)}」（只说 full）：{text}")
    if who != "一堆":
        if VOTE.search(text):
            errs.append(f"{where}: 票数只有 Beans 说：{text}")
    else:
        if HAND_VOTE.search(text):
            errs.append(f"{where}: Beans 的票数要写成 {{vote:N}}，不许手写：{text}")
        if re.search(r"\b(only|just|really|actually) (40|forty)\b", text, re.I):
            errs.append(f"{where}: Beans 不许说破四十：{text}")
    check_names(text, where, errs)
    if "  " in text or "\n" in text:
        warns.append(f"{where}: 文字里有换行或连着的空格")


def votes(text):
    return [int(x) for x in VOTE.findall(text)]
