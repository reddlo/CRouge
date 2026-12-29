"""剧情数据里写死的名单和上限，出处是 06-world-and-story.md。"""

LEADS = ["垫子", "一堆", "倒倒", "浅浅", "封口"]
OTHERS = ["晒两天", "一肚子", "响得很", "隔代", "撑着", "拿着呢", "沾光", "漏网", "别晃", "两片",
          "挨个儿", "先押着", "过堂", "没拆", "掂掂"]
RESIDENTS = LEADS + OTHERS

# 不是居民本人、但会开口的：隔代肚里的小的、两片的两张、旧提手、一群人、结局里的你
SPEAKER_OWNER = {"小的": "隔代", "薄的": "两片", "厚的": "两片"}
SPEAKERS = set(RESIDENTS) | set(SPEAKER_OWNER) | {"旧提手", "全场", "你"}

PLACES = {"晒场", "当中", "水口", "板缝", "封口家门口", "最低处", "板底下", "盖子上"}
KINDS = {"once_ever", "once_per_run", "mainline", "ending"}
# main 主线；person 居民各自的线；shelf 看架子；past 看往局；aside 打岔的、好笑的
GROUPS = {"main", "person", "shelf", "past", "aside", "ending"}

# 原来的中文字数上限。英文按 22-english.md：不算空格的字符数 ≤ 中文上限 × 2.2（英文字母大约半个汉字宽）
ZH_LIMITS = {"title": 8, "stage": 60, "line": 45, "line_yidui": 70, "choice": 14, "reply": 36,
             "scene": 240, "ending": 160, "stall": 16, "bark": 24, "guide": 12,
             "quest_line": 45, "gloss": 60, "handover": 24, "term": 40, "trick": 28, "ending_line": 60,
             "card": 44, "card_need": 33}  # 路口卡片：开头最多 5 行，带「需要：」那一行的只剩 4 行（统筹 12-27）
EN_PER_ZH = 2.2
LIMITS = {k: int(v * EN_PER_ZH) for k, v in ZH_LIMITS.items()}
LIMITS["guide"] = 40   # 统筹 12-29：引导那一句放得下 40 个字母（不算空格）

QUOTA = {"scenes": 150, "shelf": 40, "resident": 6, "lead": 10, "quests": 48, "barks_each": 6}

QUEST_IDS = {
    "changding": 1, "disisheng": 2, "shengtou": 3, "dianbei": 4, "man": 5, "geyeyu": 6,
    "menkan": 7, "duoyili": 8, "shibali": 9, "xunqishi": 10, "maoming": 11, "laosangai": 12,
    "douhao": 13, "chicun": 14, "huili": 15, "zhanzuo": 16, "cuitiao": 17, "shitou": 18,
    "baode": 19, "houde": 20, "youyudi": 21, "xiaoli": 22, "huleqian": 23, "jiuqi": 24,
    "duibuzhu": 25, "dangshe": 26, "xiaosheng": 27, "zuilitou": 28, "huanzhang": 29,
    "xinquan": 30, "zizou": 31, "shutiao": 32, "banjuhua": 33, "zhaojiu": 34, "qingshui": 35,
    "dini": 36, "jiaowo": 37, "heli": 38, "wuguan": 39, "shengfan": 40, "guajiao": 41,
    "zhaoshui": 42, "sijie": 43, "meishaowan": 44, "shuansheng": 45, "xiaode": 46,
    "tiantou": 47, "yiyejiao": 48,
}

BARK_KINDS = ["stall", "fight", "you_win", "you_lose"]
