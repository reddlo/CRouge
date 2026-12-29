"""第二轮审查（docs/reports/2026-12-26-code-review-2.json「剧情接入与跨局」）的数据部分自测。

    py -3 -X utf8 tools/story/test_review2.py

每条对一条审查编号；先写成会失败的，再改数据。只读 data/ 和 src/，不改。
"""
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
STORY = os.path.join(ROOT, "data", "story")
TESTS = []


def test(fn):
    TESTS.append(fn)
    return fn


def load(*parts):
    with open(os.path.join(ROOT, *parts), encoding="utf-8") as f:
        return json.load(f)


def scenes():
    d = os.path.join(STORY, "scenes")
    return [load("data", "story", "scenes", f) for f in sorted(os.listdir(d)) if f.endswith(".json")]


def quests():
    d = os.path.join(STORY, "quests")
    return [load("data", "story", "quests", f) for f in sorted(os.listdir(d)) if f.endswith(".json")]


def src_text():
    out = []
    for base, _, files in os.walk(os.path.join(ROOT, "src")):
        for f in files:
            if f.endswith(".gd"):
                with open(os.path.join(base, f), encoding="utf-8") as fh:
                    out.append(fh.read())
    return "\n".join(out)


def flags_set_by_data():
    out = set()

    def walk(node):
        if isinstance(node, dict):
            for k, v in node.items():
                if k in ("flag", "flag_ever") and isinstance(v, str):
                    out.add(v)
                walk(v)
        elif isinstance(node, list):
            for v in node:
                walk(v)
    for s in scenes():
        walk(s.get("choices", []))
    for q in quests():
        walk(q.get("on_deliver", []))
        walk(q.get("on_expire", []))
    return out


# ---------- 第 3 条：解锁读的 flag 没人设 ----------

@test
def t3_shutiao_sets_ransom_flag():
    q = load("data", "story", "quests", "shutiao.json")
    flags = [x.get("flag") for x in q.get("on_deliver", []) if isinstance(x, dict)]
    assert "提手.赎回" in flags, f"shutiao 交货要设「提手.赎回」（run_end 读它解第六种弯法），现在只设 {flags}"
    assert "先押着.放了提手" in flags, "原来那条「先押着.放了提手」要留着"


@test
def t3_flags_read_by_code_are_set_somewhere():
    src = src_text()
    read = set(re.findall(r'flags"\]\.has\("([^"]+)"\)', src))
    set_in_code = set(re.findall(r'flags"\]\["([^"]+)"\]\s*=', src))
    missing = sorted(read - flags_set_by_data() - set_in_code)
    assert not missing, f"代码读这些 flag，数据和代码都没人设：{missing}"


def scene(sid):
    return load("data", "story", "scenes", sid + ".json")


def item_tags():
    out = set()
    d = os.path.join(ROOT, "data", "items")
    for f in os.listdir(d):
        if not f.endswith(".json"):
            continue
        data = load("data", "items", f)
        rows = data if isinstance(data, list) else data.get("items", data)
        if isinstance(rows, dict):
            rows = list(rows.values())
        for it in rows:
            if isinstance(it, dict):
                out.update(str(it.get("tags", "")))
    return out


def dent_names():
    out = set()
    with open(os.path.join(ROOT, "data", "systems", "dents.json"), encoding="utf-8") as f:
        text = f.read()
    for row in re.findall(r'\{"id":"([^"]+)","name":"([^"]+)"', text):
        out.update(row)
    return out


def walk_dicts(node):
    if isinstance(node, dict):
        yield node
        for v in node.values():
            yield from walk_dicts(v)
    elif isinstance(node, list):
        for v in node:
            yield from walk_dicts(v)


# ---------- 第 4 条：永远出不来、条件引擎不认 ----------

@test
def t4_shelf_tags_exist_on_items():
    tags = item_tags()
    bad = []
    for s in scenes():
        for d in walk_dicts([s.get("when", {}).get("shelf", []), s.get("bind", {}), [c.get("need") for c in s.get("choices", [])]]):
            if "tag" in d and d["tag"] not in tags:
                bad.append(f"{s['id']}:{d['tag']}")
    assert not bad, f"物品表里没有这些标签，场面永远出不来：{bad}"


@test
def t4_dent_names_exist():
    names = dent_names()
    bad = []
    for s in scenes():
        for d in walk_dicts(s.get("choices", [])):
            if "dent" in d and isinstance(d["dent"], dict):
                if d["dent"].get("dent") not in names:
                    bad.append(f"{s['id']}:{d['dent'].get('dent')}")
    assert not bad, f"凹痕表里没有：{bad}"


@test
def t4_no_dead_belly():
    """过期以后只留痕、肚子空了（run_night），「长死」不再出现。"""
    bad = [s["id"] for s in scenes() if "长死" in json.dumps([s.get("when"), s.get("bind"), [c.get("need") for c in s["choices"]]], ensure_ascii=False)]
    assert not bad, f"还在要「长死」：{bad}"


@test
def t4_terms_late_replaces_terms():
    early = scene("fengkou_terms")["when"].get("history") or {}
    late = scene("fengkou_terms_late")
    assert early.get("runs") == ["<", 5], f"fengkou_terms 要限前五局（第六局起换 late），现在 {early}"
    assert late["when"]["history"].get("runs") == [">=", 5]
    b = late["bind"].get("dead", {})
    assert b.get("optional") is True, "late 那段是主线，手里没有过期的那件也得出：dead 要 optional"
    texts = json.dumps([late["stage"], late["lines"], late["choices"]], ensure_ascii=False)
    assert "长死" not in texts


# ---------- 第 5 条：没挑的变量上了选项 ----------

def choose_binds(s):
    return {k for k, b in (s.get("bind") or {}).items() if isinstance(b, dict) and b.get("pick") == "choose"}


@test
def t5_choose_bind_not_in_choice_text():
    bad = []
    for s in scenes():
        cb = choose_binds(s)
        for c in s.get("choices", []):
            for ref in re.findall(r"\{(\w+)\}", c.get("text", "")):
                if ref in cb:
                    bad.append(f"{s['id']}「{c['text']}」")
    assert not bad, f"选项里用了还没挑的 {{x}}，会读成「挑一件」：{bad}"


# ---------- 第 7 条：收件人 ----------

FIRST_RUN = {"垫子", "一堆", "倒倒", "浅浅", "封口", "晒两天", "响得很", "隔代", "撑着", "漏网", "过堂", "没拆"}


@test
def t7_first_run_mainline_cast_present():
    bad = []
    for s in scenes():
        if s["kind"] != "mainline":
            continue
        h = s["when"].get("history") or {}
        if h.get("runs") and h["runs"][0] in (">=", ">") and h["runs"][1] >= 1:
            continue
        for who in s["cast"]:
            if who not in FIRST_RUN and who not in ("全场", "小的"):
                bad.append(f"{s['id']}:{who}")
    assert not bad, f"第一局也出的主线，里头有第一局不来的人：{bad}"


@test
def t7_quest_recipients_resolvable():
    q = {x["id"]: x for x in quests()}
    assert q["changding"].get("to_else"), "长钉：撑着不在要有去处（to_else）"
    assert any(e.get("to") == "浅浅" for e in q["changding"]["to_else"]), "水口一位都没有时也要有人收"
    assert q["dianbei"].get("to_else"), "垫背：掂掂第一局不在，要有去处"
    assert q["disisheng"]["to"] == "任选", "第四声：交给谁由玩家挑（to=任选）"
    assert q["meishaowan"]["to"] == "$old.quest_to", "44 号：收件人从存档填"
    for e in q["changding"]["to_else"] + q["dianbei"]["to_else"]:
        assert e.get("deliver"), f"改派给 {e.get('to')} 要有他自己的 deliver"


# ---------- 第 10 条：台词说的事要有条件 ----------

RESIDENT_NAMES = ["垫子", "一堆", "倒倒", "浅浅", "封口", "晒两天", "一肚子", "响得很", "隔代", "撑着", "拿着呢",
                  "沾光", "漏网", "别晃", "两片", "挨个儿", "先押着", "过堂", "没拆", "掂掂"]
OWNER = {"小的": "隔代", "薄的": "两片", "厚的": "两片"}
LEAD = {"垫子", "一堆", "倒倒", "浅浅", "封口"}


@test
def t10_cast_others_here():
    bad = []
    for s in scenes():
        if s["kind"] in ("ending", "mainline"):
            continue
        here = set(s["when"].get("people_here", []))
        lead = OWNER.get(s["cast"][0], s["cast"][0])
        for c in s["cast"][1:]:
            who = OWNER.get(c, c)
            if who in RESIDENT_NAMES and who not in LEAD and who != lead and who not in here:
                bad.append(f"{s['id']}:{who}")
    assert not bad, f"配角会开口，when.people_here 里要有：{bad}"


MORNING = ("天刚鼓起来", "一大早")
EVENING = ("天坠到架子顶", "天坠下来")


@test
def t10_time_words_have_step():
    bad = []
    for s in scenes():
        if s["kind"] == "ending":
            continue
        st = s["when"].get("step")
        for w in MORNING:
            if w in s["stage"] and st != 1:
                bad.append(f"{s['id']}:{w}")
        for w in EVENING:
            if w in s["stage"] and st != 3:
                bad.append(f"{s['id']}:{w}")
    assert not bad, f"场面写了时辰却没限第几步：{bad}"


@test
def t10_tomorrow_needs_day():
    bad = []
    for s in scenes():
        if s["kind"] == "ending":
            continue
        text = json.dumps([s["stage"], s["lines"], s["choices"]], ensure_ascii=False)
        top = s["when"]["day"][1]
        if "后晚" in text and top > 6:
            bad.append(f"{s['id']}:后晚")
        elif ("明晚" in text or "明早" in text) and top > 7:
            bad.append(f"{s['id']}:明晚/明早")
    assert not bad, f"第八天没有明晚、第七天起没有后晚：{bad}"


@test
def t10_specific_lines():
    t = json.dumps
    assert "in_days:1" not in t(scene("aige_in_line"), ensure_ascii=False), "挨个儿「明天到期」要按真期限"
    assert "three balls" not in t(scene("louwang_your_ball"), ensure_ascii=False).lower()
    assert scene("louwang_your_ball")["bind"]["round"]["filter"].get("nights_min") == 1
    assert scene("past_dianzi_back")["when"]["history"] == {"last_ending": ["is", "tonight"]}
    assert scene("past_lost_shelf")["when"]["history"] == {"last_ending": ["is", "settle"]}
    assert "last_shelf" in t(scene("past_lost_shelf")["choices"], ensure_ascii=False)
    assert "nine slots" not in t(scene("dianzi_full_shelf"), ensure_ascii=False).lower()
    assert "another neighbor" not in scene("oldhandle_walk")["seen_again"]["stage"].lower(), "seen_again 写成了备注"
    assert "the one from last run" not in t(scene("yidui_lastrun"), ensure_ascii=False).lower()
    assert "Nights off: zero" in t(scene("night8_eve"), ensure_ascii=False), "第 2 条：歇过零场（英文固定写 Nights off: zero）要留着"


# ---------- 第 11 条：又见面了 ----------

AGAIN_TOP = [
    "fengkou_bundle", "dianzi_back", "day1_again", "fengkou_terms", "fengkou_terms_late", "gedai_lowplace",
    "dianzi_rest", "shuikou_deliver", "diandian_air", "qianqian_under_daodao", "louwang_your_ball",
    "louwang_nobody_falls", "guotang_relay", "xianya_not_a_bowl", "xiang_turn_over", "qianqian_debt",
    "liangpian_what", "yidui_eighteen", "qianqian_small_gift", "night8_eve", "meichai_empties",
    "meichai_counting", "guotang_one_coin", "yiduzi_rope", "yidui_notice", "xianya_clapper", "shai_wind",
    "liangpian_pair_sale", "liangpian_neighbor", "fengkou_notice"]


@test
def t11_day1_filler_first_run_only():
    assert scene("day1_filler")["when"]["history"] == {"runs": ["==", 0]}


@test
def t11_again_versions():
    assert len(AGAIN_TOP) == 30
    bad = []
    for sid in AGAIN_TOP:
        s = scene(sid)
        ag = s.get("again")
        n = len(s["choices"])
        if not isinstance(ag, list) or not 1 <= len(ag) <= 2:
            bad.append(f"{sid}: 要 1 到 2 个 again")
            continue
        covered = set()
        for v in ag:
            last = v.get("last", [])
            if not last or any(not isinstance(i, int) or not 0 <= i < n for i in last):
                bad.append(f"{sid}: last 要写上回选的第几项（0 起）")
            if covered & set(last):
                bad.append(f"{sid}: last 有重的")
            covered |= set(last)
            if not v.get("stage") or not 1 <= len(v.get("lines", [])) <= 3:
                bad.append(f"{sid}: again 要有场面和 1 到 3 句")
        if covered != set(range(n)):
            bad.append(f"{sid}: 上回选哪项都得接得上，缺 {sorted(set(range(n)) - covered)}")
    assert not bad, "；".join(bad)


# ---------- check.py 对着代码名单查（契约七第六节） ----------

class _Rep:
    def __init__(self):
        self.errs, self.warns = [], []


KEYS_FIXTURE = {
    "v": 1, "when": {"day": None, "shelf": None, "history": None, "step": [1, 2, 3]},
    "history": {"runs": None}, "filter": {"tag": "str", "size": "int", "belly": ["空", "托付", "套"]},
    "bind": {"pick": ["first", "choose"], "from": ["shelf"]},
    "need": {"money": "int"}, "do": {"money": None, "person": {"key": ["closed", "shy"]}},
    "after": ["next_morning", "meet:"], "until": ["once"], "fill": ["dianzi_n", "vote:"]}

BAD_SCENE = {
    "id": "x", "kind": "once_per_run",
    "when": {"day": [1, 8], "step": 4, "debt": "grown", "history": {"last_ending": ["is", "tonight"]},
             "shelf": [{"count": {"belly": "长死", "nights_min": 1}, "op": ">=", "value": 1}]},
    "bind": {"a": {"pick": "away_item", "from": "away", "filter": {"size": "大"}}},
    "stage": "{dianzi_n}场。{report}。{a}", "lines": [{"who": "垫子", "text": "{vote:20}"}],
    "choices": [{"text": "走", "need": [{"no_debt": True}],
                 "now": [{"repay": True}, {"person": {"who": "垫子", "key": "gone"}}],
                 "later": [{"after": "due_eve:$a", "until": "forever", "say": {"who": "垫子", "text": "嗯"}}]}]}


@test
def tk_check_keys_catches_unknown():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_keys
    rep = _Rep()
    check_keys.check_scene(BAD_SCENE, "x", KEYS_FIXTURE, rep)
    errs, warns = "\n".join(rep.errs), "\n".join(rep.warns)
    for want in ("when 的键代码不认得：debt", "when.step 的取值", "history 的键代码不认得：last_ending",
                 "filter.belly 的取值", "filter 的键代码不认得：nights_min", "filter.size 的取值",
                 "pick 代码不认得：away_item", "from 代码不认得：away", "{report}"):
        assert want in errs, f"该报错没报：{want}\n{errs}"
    for want in ("need 的动词代码不认得：no_debt", "do 的动词代码不认得：repay", "do.person 的取值",
                 "after 代码不认得：due_eve:$a", "until 代码不认得：forever"):
        assert want in errs + warns, f"该报没报：{want}\n{errs}\n{warns}"
    assert "{dianzi_n}" not in errs and "{vote:20}" not in errs and "{a}" not in errs


@test
def tk_check_py_uses_keys():
    with open(os.path.join(ROOT, "tools", "story", "check.py"), encoding="utf-8") as f:
        assert "check_keys" in f.read(), "check.py 要调 check_keys.run_all"



@test
def t11_check_py_checks_again():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check
    rep = _Rep()
    s = {"choices": [{}, {}, {}], "again": [
        {"last": [0], "stage": "Its eyes light up. " + "It is long. " * 20, "lines": [{"who": "封口", "text": "I am heavy."}]},
        {"last": [0, 5], "stage": "Fine.", "lines": []}]}
    check.check_again(s, "x", rep)
    errs = "\n".join(rep.errs)
    for want in ("eyes", "上限", "Jar 不说", "last", "1 到 3 句", "盖满"):
        assert want in errs, f"check_again 该报没报：{want}\n{errs}"



# ---------- 词表的数对规则（统筹 2026-12-26） ----------

@test
def tr_terms_gas_and_room():
    terms = load("data", "story", "terms.json")["terms"]
    on_cards = [k for k, v in terms.items() if v.get("list", "物品说明") == "物品说明"]
    assert len(on_cards) <= 36, len(on_cards)  # 统筹 12-27：只数「物品说明」那组，随 check_more（第三轮审查后放宽到 36）
    assert "5%" in terms["气泡"]["text"], terms["气泡"]["text"]
    assert "150%" in terms["大容量"]["text"], terms["大容量"]["text"]  # 文字归系统线改，这里只看上限数


@test
def tr_check_term_numbers():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_more
    rules = {"gas_leak_pct": 5, "leak_pct": 20, "nested_pct": 50, "nested_room_pct": 75, "nested_max": 150,
             "rate_cap": 250, "arms": [1, 2, 3], "rise_start": 80, "money_max": 20}
    def val(key, unit):
        return check_more._rule_value(rules, key, unit)
    good = {"a": {"text": "It leaks %d%% each second." % val("gas_leak_pct", "成"), "rules": [["gas_leak_pct", "成"]]},
            "b": {"text": "The item inside is %d%% stronger." % val("nested_room_pct/nested_pct", "多出"), "rules": [["nested_room_pct/nested_pct", "多出"]]},
            "c": {"text": "Up to x%g speed." % (val("rate_cap", "倍百") / 100), "rules": [["rate_cap", "倍百"]]},
            "d": {"text": "Weight counts x%d here." % val("arms.2", "倍"), "rules": [["arms.2", "倍"]]},
            "e": {"text": "The water rises after %gs." % (val("rise_start", "秒") / 10), "rules": [["rise_start", "秒"]]},
            "f": {"text": "Counts up to %d coins." % val("money_max", "数"), "rules": [["money_max", "数"]]}}
    rep = _Rep()
    check_more.check_term_numbers(good, rules, rep)
    assert not rep.errs, rep.errs
    bad = {"a": {"text": "It leaks 999% each second.", "rules": [["gas_leak_pct", "成"]]},
           "b": {"text": "Full power.", "rules": [["nested_room_pct/nested_pct", "多出"]]},
           "x": {"text": "What", "rules": [["no_such_key", "数"]]}}
    rep = _Rep()
    check_more.check_term_numbers(bad, rules, rep)
    assert len(rep.errs) == 3, rep.errs



# ---------- 两个数的差用 {dianzi_gap}（契约七第四节） ----------

@test
def tg_gap_not_hardcoded():
    s = scene("day1_again")
    assert "{dianzi_gap}" in s["choices"][1]["reply"]["text"], s["choices"][1]["reply"]
    assert s["when"]["history"].get("dianzi_n") == [">=", 2000], "没歇过（数还在两千往上）才出这一版"
    long = scene("day1_again_long")
    assert long["when"]["history"].get("dianzi_n") == ["<", 2000]
    assert long["kind"] == "mainline" and long["when"]["day"] == [1, 1]
    assert "{dianzi_gap}" in json.dumps(long["choices"], ensure_ascii=False)
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_facts
    rep = _Rep()
    check_facts.check_facts({"kind": "x", "cast": ["垫子"], "when": {"day": [1, 1]}, "stage": "", "lines": [],
                             "choices": [{"text": "数", "reply": {"who": "垫子", "text": "They're off by one. I didn't count."}}]}, "x", rep, ROOT)
    assert any("dianzi_gap" in e for e in rep.errs), rep.errs



# ---------- 第三轮（14-playtest3）第 4、14 条：招按那一档的真效果、话里不提阵容外的东西 ----------

def _foe_rep(rows):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_foes
    rep = _Rep()
    names = check_foes._items(ROOT)
    for f in rows:
        check_foes._check_trick(f, f"foes/{f['id']}", names, rep)
        check_foes._check_line_items(f, f"foes/{f['id']}", names, rep)
    return rep


@test
def p3_4_trick_follows_star():
    bad = {"id": "x", "who": "掂掂", "trick": "Splash Bowl won't touch you. It just throws its own blocks farther out.", "line": "Hm.",
           "items": [{"id": "poshuipen", "tier": 2}]}
    rep = _foe_rep([bad])
    assert any("不能写不碰你" in e for e in rep.errs), rep.errs
    ok = dict(bad, items=[{"id": "poshuipen", "tier": 1}])
    assert not any("不能写不碰你" in e for e in _foe_rep([ok]).errs)


@test
def p3_14_line_items_in_lineup():
    bad = {"id": "x", "who": "拿着呢", "trick": "Rake pulls at the balls in your inner zone.", "line": "The Rake goes far inside, with the Ladder under it.",
           "items": [{"id": "pazi", "tier": 0}]}
    rep = _foe_rep([bad])
    assert any("Ladder" in e for e in rep.errs), rep.errs


@test
def p3_foes_real_data_clean():
    import glob
    rows = []
    for f in sorted(glob.glob(os.path.join(ROOT, "data", "foes", "d*.json"))):
        with open(f, encoding="utf-8") as fh:
            rows += json.load(fh)
    rep = _foe_rep(rows)
    # trick 归卡片线写（check.py --others 单列），这里只看 line
    errs = [e for e in rep.errs if ".trick" not in e]
    assert not errs, "\n".join(errs[:10])



# ---------- 第三轮第 15、16 条：许了下文要有下文，隔天的事隔天说 ----------

@test
def p3_16_menkan_split():
    q = load("data", "story", "quests", "menkan.json")
    dl = json.dumps(q["deliver"], ensure_ascii=False)
    # 按意思查，不写死整句：交到坛子手上那天只说收下，晾衣杆弯过来道谢留到第二天早上
    assert "received" in dl and "next morning" not in dl.lower() and "Pole bends" not in dl, dl
    later = json.dumps(q.get("later", []), ensure_ascii=False)
    assert "Pole bends" in later and "next_morning" in later, later


@test
def p3_16_no_next_day_in_deliver():
    bad = []
    for q in quests():
        for ln in q.get("deliver", []) + [l for e in q.get("to_else", []) for l in e.get("deliver", [])]:
            if re.search(r"\b(the next day|next morning|the day after|later that night)\b", ln["text"], re.I):
                bad.append(f"{q['id']}:{ln['text']}")
    assert not bad, bad
    r = scene("dianzi_rest")["choices"][0]
    slow = re.compile(r"second bucket|bucket (two|2)\b", re.I)  # 扶板子扶慢了那句留到第二天早上才说
    assert not slow.search(r["reply"]["text"]) and slow.search(json.dumps(r["later"], ensure_ascii=False))


PROMISE = [("aige_innermost", 0), ("day1_filler", 2), ("dianzi_report", 1), ("guotang_relay", 0),
           ("louwang_jiaowo", 2), ("louwang_tip", 1), ("qianqian_gift", 0), ("qianqian_gift", 2),
           ("qianqian_overnight_rain", 2), ("shuikou_deliver", 0), ("dianzi_full_shelf", 0), ("dianzi_full_shelf", 1)]


@test
def p3_15_promises_kept():
    bad = []
    for sid, i in PROMISE:
        c = scene(sid)["choices"][i]
        if not any(e.get("say") for e in c.get("later", [])):
            bad.append(f"{sid}#{i}")
    for qid in ("changding", "duoyili"):
        if not load("data", "story", "quests", qid + ".json").get("later"):
            bad.append(qid)
    assert not bad, f"许了下文没下文：{bad}"
    import glob
    for f in glob.glob(os.path.join(ROOT, "data", "foes", "d*.json")):
        with open(f, encoding="utf-8") as fh:
            for r in json.load(fh):
                assert not re.search(r"after the fight,? (I|we)('ll| will)|talk later|tell you later", r["line"], re.I), r["line"]


@test
def p3_15_check_catches():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_facts
    rep = _Rep()
    s = {"kind": "x", "cast": ["垫子"], "when": {"day": [1, 7]}, "stage": "", "lines": [],
         "choices": [{"text": "撤", "reply": {"who": "垫子", "text": "How much? I'll tell you in the morning."}, "later": []}]}
    check_facts.check_facts(s, "x", rep, ROOT)
    assert any("下文" in e for e in rep.errs), rep.errs



# ---------- 第三轮第 20 条：引号统一「」，住户一律「它」 ----------

@test
def p3_20_quotes_and_it():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_quotes
    rep = _Rep()
    check_quotes.run_all(ROOT, rep)
    assert not rep.errs, "\n".join(rep.errs[:10])
    rep = _Rep()
    check_quotes.check_value({"text": "Pipe said all good. Then she left."}, "x", rep)
    assert len(rep.errs) == 1, rep.errs



# ---------- 第三轮第 1 条：肚子第三天开，没开之前居民不提 ----------

BELLY_WORDS = re.compile(r"\b(fits?|sits) inside\b|\bone inside\b|small one in\b|inside another\b|\bnest", re.I)


@test
def p3_1_guide_order():
    g = load("data", "story", "guide.json")
    assert set(g["days"]) == {"1", "2", "3", "4", "5", "8"}, g["days"]   # 教哪一样的名字归卡片线写，这里只看是哪几天
    by = {s["id"]: s["day"] for s in g["steps"]}
    assert by["g16"] == 3 and by["g18"] == 5, by   # g17（套着的那件也触发）是一句知识，23-tutorial 起不单出
    assert not any("长死" in s["text"] or "stuck for good" in s["text"].lower() for s in g["steps"])


@test
def p3_1_no_belly_talk_before_open():
    bad = []
    st = load("data", "story", "stalls.json")["people"]
    for who, d in st.items():
        for k in ("map", "open"):
            for ln in d.get(k, []):
                if BELLY_WORDS.search(ln["text"]) and who != "挨个儿":
                    bad.append(f"stalls.{who}.{k}:{ln['text']}")
    bk = load("data", "story", "barks.json")["people"]
    for who, d in bk.items():
        for kind in ("stall", "fight", "you_win", "you_lose"):
            for ln in d.get(kind, []):
                w = ln.get("when", {})
                if BELLY_WORDS.search(ln["text"]) and w.get("open") not in ("nest", "quest"):
                    bad.append(f"barks.{who}.{kind}:{ln['text']}")
    assert not bad, "\n".join(bad)



# ---------- 第三轮第 9、17 条：清早教一样、傍晚当面收 ----------

@test
def p3_9_teach():
    d = load("data", "story", "teach.json")["topics"]
    assert {"merge", "nest", "plank", "lining", "fam5"} <= set(d), set(d)
    for k, v in d.items():  # 多出来的只能是规则页（统筹 12-28）
        assert k in {"merge", "nest", "plank", "lining", "fam5"} or (v.get("rule") and v.get("name")), k
    for k, v in d.items():
        assert "who" not in v and v["text"] and v["pic"], k  # 统筹 12-27：规则直说，不写谁说的
    # 23-tutorial：清早一页一图一句，怎么做交给逐步提示；不在清早出的规则页（margin、help）没有 day。只有钉子那页照旧带 try
    assert [k for k, v in d.items() if v.get("try")] == ["nails"], [k for k, v in d.items() if v.get("try")]
    assert d["nails"].get("day") == 7 and not d["margin"].get("day") and not d["help"].get("day")
    assert sorted(v["day"] for v in d.values() if v.get("day")) == [2, 3, 4, 5, 7], "每天清早最多一页"
    assert "{fam}" in d["fam5"]["text"]


@test
def p3_17_handover():
    d = load("data", "story", "handover.json")["people"]
    assert set(d) == set(RESIDENT_NAMES), set(RESIDENT_NAMES) - set(d)


@test
def p3_9_17_checked():
    with open(os.path.join(ROOT, "tools", "story", "check_more.py"), encoding="utf-8") as f:
        src = f.read()
    assert "teach.json" in src and "handover.json" in src



# ---------- 主人 12-26：居民带身份 ----------

@test
def own_roles():
    d = load("data", "story", "roles.json")["people"]
    assert set(d) == set(RESIDENT_NAMES), set(RESIDENT_NAMES) ^ set(d)
    for k, v in d.items():
        assert v.get("show"), (k, v)
        if k in ("倒倒", "浅浅", "掂掂"):
            assert len(v.get("role", "").split()) <= 2, (k, v)   # 英文身份至多两个词（Fixer），roles.json 归卡片线写
        else:
            assert "role" not in v, (k, v)


@test
def names_old_nick_not_as_name():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_names as cn
    assert not hasattr(cn, "name_uses"), "旧外号现在算残留中文，归 gate 查"
    import gate
    for t in ["撑着说：来吃。", "Give it to 先押着", "漏网's Shop"]:
        errs = []
        gate.check_text(t, None, "t", errs, [])
        assert any("残留中文" in e for e in errs), t
    for t in ["Sack says, \"Come eat.\"", "Let's keep it here for now.", "Don't shake me."]:
        errs = []
        gate.check_text(t, None, "t", errs, [])
        assert not errs, (t, errs)



# ---------- plain.py 跳过当键用的字符串（统筹 12-27） ----------

@test
def plain_skips_keys_not_display():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import plain
    keys = [
        '\treturn {"kind": "托付", "name": nm}',
        '\tvar ev := {"k": "收托付", "uid": 1}',
        '\tif str(ev.get("k", "")) == "没留痕":',
        '\t\t"摊子":',
        '\t"烂摊子":"lantanzi",',
        '\tconst KIND_SHOP := "摊子"',
        '\tconst FAMS := ["滚", "摞", "捎"]',
        '\tif Cat.check_item(def, "板材") != "":',
        '\t\t\t_term("毛病")',
        '\t"main": "板材", "fam": ""}',
        '\t\terrs.append("%s：写了「托付＋编号」" % where)',
        '\tif body.options[i].kind == "摊子":',
        '\tif d.has("托付"):',
        '\t\t"近段","中段","梢段","段","臂":',
        '\t\t\tvar active: bool = i == ["近段","中段","梢段"].find(key)',
        '\t\t\tarrow(key in ["外侧","按再远一段算"])',
        '\tvar unlock: String = str(op.unlock).replace("（托付 32）","")',
        '\t\tscoop_at["我" if mine else "对面"] = at',
        '\treturn "view.body.options 要有一至 %d 条记录，或给换下来的板材" % maximum',
    ]
    shows = [
        '\tlabel.text = "交出托付"',
        '\twords(Rect2(25,108,129,72),"摊子",43,INK,true)',
        '\tvar fallback := str(dent.get("name","凹痕")) if dent is Dictionary else "凹痕"',
        '\tbtn("卸毛病", _on_flaw)',
        '\t"己方高着":"板歪向对面时", "己方低着":"板歪向我时",',
        '\t\t\tlast = ["","近段","中段","梢段"][analysis.game.planks[ref].seg]',
    ]
    for ln in keys:
        assert not plain.scan_gd_line(ln), f"当键用的也报了：{ln}"
    for ln in shows:
        assert plain.scan_gd_line(ln), f"真要显示的漏了：{ln}"


def main():
    only = sys.argv[1:]
    bad = 0
    for fn in TESTS:
        if only and not any(fn.__name__.startswith(o) for o in only):
            continue
        try:
            fn()
            print(f"过  {fn.__name__}")
        except AssertionError as e:
            bad += 1
            print(f"败  {fn.__name__}：{e}")
    print(f"失败 {bad}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
