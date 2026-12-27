"""托付、招呼、引导、词条的检查。"""
import json
import os
import re

import gate
from schema import RESIDENTS, SPEAKERS, LIMITS, QUOTA, QUEST_IDS, BARK_KINDS

QUEST_MOMENTS = ["accept", "carry", "deliver", "expire"]


def _text_lines(node):
    """一个时刻可以是一句 {who,text}，也可以是几句的数组。"""
    if isinstance(node, dict):
        return [node]
    if isinstance(node, list):
        return [x for x in node if isinstance(x, dict)]
    return []


def _check_deliver(q, where, rep):
    """交到那一下：收的人做了什么（旁白）加他的话，再说清拿到什么。"""
    dl = _text_lines(q.get("deliver"))
    if len(dl) < 2 or not any(ln.get("who") is None for ln in dl):
        rep.errs.append(f"{where}: 交到时至少两句，要有一句旁白写收的人做了什么")
    if "{money}" not in q.get("gain", ""):
        rep.errs.append(f"{where}: 少 gain（交到时说清拿到什么）")


NEXT_DAY = re.compile(r"第二天|那天夜里|那天早上|那晚")


def _check_deliver_time(q, where, rep):
    """交到那一下只说当下；隔天的事写进 later（next_morning），14-playtest3 第 16 条。"""
    lines = list(q.get("deliver", [])) + [ln for e in q.get("to_else", []) for ln in e.get("deliver", [])]
    for ln in lines:
        if NEXT_DAY.search(ln.get("text", "")):
            rep.errs.append(f"{where}.deliver: 隔天的事放进 later 第二天清早说：{ln.get('text')}")
    for i, e in enumerate(q.get("later", [])):
        if e.get("after") not in ("next_morning", "now", "next_step") or not e.get("say"):
            rep.errs.append(f"{where}.later[{i}]: 交到以后的下文写 after next_morning 加 say")
            continue
        say = e["say"]
        if len(gate.render(say.get("text", ""))) > LIMITS["quest_line"]:
            rep.errs.append(f"{where}.later[{i}]: 超过 {LIMITS['quest_line']} 字")
        gate.check_text(say.get("text", ""), say.get("who"), f"{where}.later[{i}]", rep.errs, rep.warns)


def _dent_ids():
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "systems", "dents.json")
    with open(p, encoding="utf-8") as f:
        return {r["id"] for r in json.load(f)}


def _check_to_else(q, where, rep):
    """收件人这局不在时改给谁（契约七第三节）：每位要在名单里、带自己的 deliver。"""
    for i, e in enumerate(q.get("to_else", [])):
        w = f"{where}.to_else[{i}]"
        if not isinstance(e, dict) or e.get("to") not in SPEAKERS:
            rep.errs.append(f"{w}: to 不认得：{e}")
            continue
        _check_deliver({"deliver": e.get("deliver"), "gain": "{money}"}, w, rep)
        for j, ln in enumerate(_text_lines(e.get("deliver"))):
            who, text = ln.get("who"), ln.get("text", "")
            if who is not None and who not in SPEAKERS:
                rep.errs.append(f"{w}.deliver[{j}]: 人不认得：{who}")
            if len(gate.render(text)) > LIMITS["quest_line"]:
                rep.errs.append(f"{w}.deliver[{j}]: {len(text)} 字，上限 {LIMITS['quest_line']}")
            gate.check_text(text, who, f"{w}.deliver[{j}]", rep.errs, rep.warns)


def check_quests(story, verbs, rep, load):
    d = os.path.join(story, "quests")
    if not os.path.isdir(d):
        rep.quota("data/story/quests 还没有")
        return
    seen = set()
    for fname in sorted(os.listdir(d)):
        if not fname.endswith(".json"):
            continue
        q = load(os.path.join(d, fname), rep)
        if q is None:
            continue
        where = f"quests/{fname}"
        qid = q.get("id")
        if qid not in QUEST_IDS:
            rep.errs.append(f"{where}: 托付编号不认得：{qid}")
            continue
        if q.get("no") != QUEST_IDS[qid]:
            rep.errs.append(f"{where}: no 要是 {QUEST_IDS[qid]}")
        seen.add(qid)
        for k in ("name", "from", "to", "days"):
            if k not in q:
                rep.errs.append(f"{where}: 少字段 {k}")
        for who in (q.get("from"), q.get("to")):
            if who and who not in SPEAKERS and who not in ("任选", "$old.quest_to"):
                rep.errs.append(f"{where}: 人不认得：{who}")
        _check_to_else(q, where, rep)
        if q.get("dent") and not str(q["dent"]).startswith("$") and q["dent"] not in _dent_ids():
            rep.errs.append(f"{where}: 强化要按编号引用（名字会改）：{q['dent']}")
        for m in QUEST_MOMENTS:
            lines = _text_lines(q.get(m))
            if not lines:
                rep.errs.append(f"{where}: 少了“{m}”这个时刻的话")
            if len(lines) > 3:
                rep.errs.append(f"{where}.{m}: 一小段至多三句")
            for i, ln in enumerate(lines):
                who, text = ln.get("who"), ln.get("text", "")
                if who is not None and who not in SPEAKERS:
                    rep.errs.append(f"{where}.{m}[{i}]: 人不认得：{who}")
                if len(gate.render(text)) > LIMITS["quest_line"]:
                    rep.errs.append(f"{where}.{m}[{i}]: {len(text)} 字，上限 {LIMITS['quest_line']}")
                gate.check_text(text, who, f"{where}.{m}[{i}]", rep.errs, rep.warns)
                if ln.get("who") == "一堆":
                    for n in gate.votes(text):
                        if n == 0 or n >= 39:
                            rep.errs.append(f"{where}.{m}[{i}]: 全票只许场面 7 用")
        _check_deliver(q, where, rep)
        _check_deliver_time(q, where, rep)
    if len(seen) < QUOTA["quests"]:
        miss = sorted(set(QUEST_IDS) - seen, key=lambda k: QUEST_IDS[k])
        rep.quota(f"托付 {len(seen)} 件，要 48 件；缺 {','.join(miss[:12])}{'…' if len(miss) > 12 else ''}")


def check_barks(story, verbs, rep, load):
    p = os.path.join(story, "barks.json")
    if not os.path.exists(p):
        rep.quota("data/story/barks.json 还没有")
        return
    b = load(p, rep)
    if b is None:
        return
    people = b.get("people", {})
    allowed_when = set(b.get("when_keys", {}).keys())
    seen_text = {}
    for who in RESIDENTS:
        entry = people.get(who)
        if entry is None:
            rep.quota(f"barks: {who} 没有")
            continue
        for kind in BARK_KINDS:
            arr = entry.get(kind, [])
            if len(arr) < QUOTA["barks_each"]:
                rep.quota(f"barks: {who}.{kind} 只有 {len(arr)} 句，要 {QUOTA['barks_each']} 句")
            lim = LIMITS["stall"] if kind == "stall" else LIMITS["bark"]
            for i, it in enumerate(arr):
                where = f"barks.{who}.{kind}[{i}]"
                text = it.get("text", "") if isinstance(it, dict) else ""
                spk = it.get("who", who) if isinstance(it, dict) else who
                if len(gate.render(text)) > lim:
                    rep.errs.append(f"{where}: {len(gate.render(text))} 字，上限 {lim}：{text}")
                gate.check_text(text, spk if spk in SPEAKERS else who, where, rep.errs, rep.warns)
                w = it.get("when") or {}
                for k in w:
                    if k not in allowed_when:
                        rep.errs.append(f"{where}: when 的键不认得：{k}")
                bark_when_types(w, where, rep)
                if text in seen_text:
                    rep.errs.append(f"{where}: 和 {seen_text[text]} 一字不差")
                seen_text[text] = where
    for who in people:
        if who not in RESIDENTS:
            rep.errs.append(f"barks: 不认得的人 {who}")


def bark_when_types(w, where, rep):
    """招呼条件的值（src/run/words.gd 的 _when 照这个判断，统筹 12-27 写作线第 3 条）。"""
    for k in ("flags_all", "flags_none"):
        if k in w and (not isinstance(w[k], list) or any(not isinstance(f, str) or not f for f in w[k])):
            rep.errs.append(f"{where}: when.{k} 要是标记名的列表")
    if "flaw" in w and not isinstance(w["flaw"], bool):
        rep.errs.append(f"{where}: when.flaw 只能写 true 或 false")
    if "runs_min" in w and (isinstance(w["runs_min"], bool) or not isinstance(w["runs_min"], int) or w["runs_min"] < 1):
        rep.errs.append(f"{where}: when.runs_min 要是从 1 起的整数")
    if "got" in w:
        g = w["got"] if isinstance(w["got"], list) else [w["got"]]
        if not g or any(isinstance(x, bool) or not isinstance(x, (int, str)) for x in g):
            rep.errs.append(f"{where}: when.got 写托付编号或 id，可以写一串")


def check_guide(story, verbs, rep, load):
    p = os.path.join(story, "guide.json")
    if not os.path.exists(p):
        rep.quota("data/story/guide.json 还没有")
        return
    g = load(p, rep)
    if g is None:
        return
    ids = set()
    per_day = {}
    for it in g.get("steps", []):
        per_day.setdefault(it.get("day"), set()).add(it.get("phase"))
    taught = g.get("days", {})
    for day in per_day:
        if str(day) not in taught:
            rep.errs.append(f"guide: 第 {day} 天没写教哪一样（days）")
    for i, it in enumerate(g.get("steps", [])):
        where = f"guide.steps[{i}]"
        if it.get("id") in ids:
            rep.errs.append(f"{where}: id 重复")
        ids.add(it.get("id"))
        t = it.get("text", "")
        if len(t) > LIMITS["guide"]:
            rep.errs.append(f"{where}: {len(t)} 字，上限 {LIMITS['guide']}：{t}")
        if it.get("day") not in range(1, 9):
            rep.errs.append(f"{where}: day 要是 1 到 8")
        if not it.get("done"):
            rep.errs.append(f"{where}: 要写做对了什么就不再说（done）")
        gate.check_text(t, None, where, rep.errs, rep.warns)


def check_glossary(story, verbs, rep, load):
    p = os.path.join(story, "glossary.json")
    if not os.path.exists(p):
        rep.quota("data/story/glossary.json 还没有")
        return
    g = load(p, rep)
    if g is None:
        return
    for term, it in g.get("terms", {}).items():
        where = f"glossary.{term}"
        t = it.get("text", "") if isinstance(it, dict) else ""
        who = it.get("who") if isinstance(it, dict) else None
        if not t:
            rep.errs.append(f"{where}: 空的")
        if len(gate.sentences(t)) > 1:
            rep.errs.append(f"{where}: 每条一句：{t}")
        if len(t) > LIMITS["gloss"]:
            rep.errs.append(f"{where}: {len(t)} 字，上限 {LIMITS['gloss']}")
        if who and who not in SPEAKERS:
            rep.errs.append(f"{where}: 人不认得：{who}")
        gate.check_text(t, who, where, rep.errs, rep.warns)


def run_all(story, verbs, rep, load):
    check_quests(story, verbs, rep, load)
    check_barks(story, verbs, rep, load)
    check_guide(story, verbs, rep, load)
    check_glossary(story, verbs, rep, load)
    check_item_refs(os.path.dirname(os.path.dirname(story)), story, rep, load)
    check_flaws(story, rep, load)
    check_stalls(story, rep, load)
    check_endings_lines(os.path.dirname(os.path.dirname(story)), story, rep, load)
    check_opening(story, rep, load)
    check_terms(story, rep, load)
    check_teach_handover(story, rep, load)
    import check_foes
    check_foes.check_foes(os.path.dirname(os.path.dirname(story)), rep, load)
    import check_names
    check_names.run(os.path.dirname(os.path.dirname(story)), rep, load)


# ---------- 写死的物品 ----------

def load_items(root, rep, load):
    """data/items/*.json 里全部物品：{编号: 名字}。物品线交新名单后这里自动跟上。"""
    d = os.path.join(root, "data", "items")
    items = {}
    if not os.path.isdir(d):
        return items
    for fname in sorted(os.listdir(d)):
        if not fname.endswith(".json"):
            continue
        data = load(os.path.join(d, fname), rep)
        rows = data if isinstance(data, list) else (data or {}).get("items", [])
        for it in rows:
            if isinstance(it, dict) and it.get("id"):
                items[it["id"]] = it.get("name", "")
    return items


def _ids_in(node):
    if isinstance(node, dict):
        for k, v in node.items():
            if k == "id" and isinstance(v, str):
                yield v
            else:
                yield from _ids_in(v)
    elif isinstance(node, list):
        for v in node:
            yield from _ids_in(v)


def check_item_refs(root, story, rep, load):
    """看架子的场面、引导里写死的物品，要在物品表里还在。"""
    items = load_items(root, rep, load)
    if not items:
        rep.warns.append("data/items 里没读到物品，写死物品的检查跳过")
        return
    names = {n: i for i, n in items.items() if len(n) >= 2}
    d = os.path.join(story, "scenes")
    for fname in sorted(os.listdir(d)):
        s = load(os.path.join(d, fname), rep) or {}
        where = f"scenes/{fname}"
        refs = list(_ids_in(s.get("when", {}).get("shelf", []))) + list(_ids_in(s.get("bind", {})))
        for ref in refs:
            if ref not in items:
                rep.errs.append(f"{where}: 写死的物品 {ref} 物品表里没有了")
        if s.get("group") != "shelf":
            continue
        text = json.dumps({k: s.get(k) for k in ("stage", "lines", "choices", "seen_again")}, ensure_ascii=False)
        for n, i in names.items():
            if n in text and n not in s.get("not_items", []):
                rep.errs.append(f"{where}: 文字里写死了物品名“{n}”（{i}）。真是写死的就在 when.shelf 里写 id；不是指物品就加进 not_items")
    g = load(os.path.join(story, "guide.json"), rep) or {}
    for st in g.get("steps", []):
        pt = st.get("point", "")
        if pt.startswith("shelf.item:") and pt.split(":", 1)[1] not in items:
            rep.errs.append(f"guide {st.get('id')}: 指的物品 {pt.split(':', 1)[1]} 物品表里没有了")


def check_flaws(story, rep, load):
    """毛病诨名：14 条齐、诨名不重、倒倒那句用诨名说。"""
    p = os.path.join(story, "flaws.json")
    if not os.path.exists(p):
        rep.quota("data/story/flaws.json 还没有")
        return
    f = load(p, rep) or {}
    rows = f.get("list", [])
    if sorted(r.get("n") for r in rows) != list(range(1, 15)):
        rep.errs.append("flaws: 要 1 到 14 号各一条")
    nicks = [r.get("nick", "") for r in rows]
    if len(set(nicks)) != len(nicks):
        rep.errs.append("flaws: 诨名重了")
    for r in rows:
        where = f"flaws.{r.get('n')}"
        line = r.get("daodao") or {}
        text = line.get("text", "")
        if r.get("nick", "") not in text:
            rep.errs.append(f"{where}: 倒倒那句要用诨名“{r.get('nick')}”说")
        if len(text) > LIMITS["quest_line"]:
            rep.errs.append(f"{where}: {len(text)} 字，上限 {LIMITS['quest_line']}")
        gate.check_text(text, "倒倒", where, rep.errs, rep.warns)


def check_stalls(story, rep, load):
    """摊主开口：每位认得出是谁，不许共用一句，不许“随便看”。"""
    p = os.path.join(story, "stalls.json")
    if not os.path.exists(p):
        rep.quota("data/story/stalls.json 还没有")
        return
    d = load(p, rep) or {}
    seen = {}
    for who, v in d.get("people", {}).items():
        if who not in RESIDENTS:
            rep.errs.append(f"stalls: 不认得的人 {who}")
        if "map" in v:
            rep.errs.append(f"stalls.{who}.map: 路口卡片上的店铺说明由骨架给，这里不写（统筹 12-27）")
        for kind in ("open",):
            arr = v.get(kind, [])
            if len(arr) < 3:
                rep.errs.append(f"stalls.{who}.open: 至少三句")
            for it in arr:
                if re.search(r"[一两三四五六七八九十贵便宜多]块(?!儿)|一口一块", it.get("text", "")):
                    rep.errs.append(f"stalls.{who}.open: 钱写「金币」，不写「块」：{it.get('text')}")
            for i, it in enumerate(arr):
                where = f"stalls.{who}.{kind}[{i}]"
                text = it.get("text", "")
                spk = it.get("who", who)
                if len(gate.render(text)) > LIMITS["stall"]:
                    rep.errs.append(f"{where}: {len(text)} 字，上限 {LIMITS['stall']}：{text}")
                if "随便看" in text or "今早漂过来的几样" in text:
                    rep.errs.append(f"{where}: 这句是几位共用的，换掉：{text}")
                if text in seen:
                    rep.errs.append(f"{where}: 和 {seen[text]} 一字不差")
                seen[text] = where
                gate.check_text(text, spk, where, rep.errs, rep.warns)


FAMS = {"滚", "摞", "粘", "顶", "溢", "憋", "套", "捎", "攒", "晃", "捞"}


def check_endings_lines(root, story, rep, load):
    """结局按那件换的句子：被换的句子要真在结局里，物品编号要还在。"""
    p = os.path.join(story, "ending_lines.json")
    if not os.path.exists(p):
        rep.quota("data/story/ending_lines.json 还没有")
        return
    d = load(p, rep) or {}
    items = load_items(root, rep, load)
    for eid, e in d.get("endings", {}).items():
        where = f"ending_lines.{eid}"
        end = load(os.path.join(story, "scenes", eid + ".json"), rep) or {}
        if e.get("replace", "") not in "".join(end.get("frames", [])):
            rep.errs.append(f"{where}: 要换的那句在结局里找不到")
        for kind in ("by_id", "by_fam", "by_size"):
            for key, text in e.get(kind, {}).items():
                w = f"{where}.{kind}.{key}"
                if kind == "by_id" and items and key not in items:
                    rep.errs.append(f"{w}: 物品 {key} 物品表里没有了")
                if kind == "by_fam" and key not in FAMS:
                    rep.errs.append(f"{w}: 族不认得")
                full = e.get("prefix", "") + text
                if len(gate.render(full)) > LIMITS["quest_line"] + 15:
                    rep.errs.append(f"{w}: 太长：{full}")
                gate.check_text(full, None, w, rep.errs, rep.warns)
        if len(e.get("by_size", {})) != 3:
            rep.errs.append(f"{where}: by_size 要一、二、三格各一句")


def check_opening(story, rep, load):
    p = os.path.join(story, "opening.json")
    if not os.path.exists(p):
        rep.quota("data/story/opening.json 还没有")
        return
    d = load(p, rep) or {}
    lines = d.get("first_screen", [])
    if len(lines) != 3:
        rep.errs.append("opening: 第一屏要三句")
    for i, t in enumerate(lines):
        gate.check_text(t, None, f"opening[{i}]", rep.errs, rep.warns)


_CN = "零一二三四五六七八九"


def _cn(n):
    """0..99 的中文，返回可接受的几种写法（二和两都认）。"""
    if n < 10:
        s = _CN[n]
    else:
        tens, ones = divmod(n, 10)
        s = ("" if tens == 1 else _CN[tens]) + "十" + (_CN[ones] if ones else "")
    out = {s}
    if s.startswith("二"):
        out.add("两" + s[1:])
    return out


def _say(v, unit):
    """规则里的数按单位换成词表的说法，返回几种都算对的写法（中文数字和阿拉伯数字都认）。"""
    out = _say_cn(v, unit)
    if unit == "数":
        out |= {str(v)}
    elif unit == "倍":
        out |= {f"×{v}", f"{v} 倍", f"{v}倍"}
    elif unit == "秒" and v % 10 == 0:
        out |= {f"{v // 10} 秒", f"{v // 10}秒"}
    elif unit in ("成", "多出"):
        out |= {f"{v}%"}
    elif unit == "倍百":
        out |= {f"{v / 100:g} 倍", f"×{v / 100:g}"}
    return out


def _say_cn(v, unit):
    if unit == "数":
        return _cn(v)
    if unit == "倍":
        return {c + "倍" for c in _cn(v)}
    if unit == "秒":
        return _cn(v // 10) if v % 10 == 0 else set()
    if unit in ("成", "倍百", "多出"):
        if unit == "倍百":
            whole, rest = divmod(v, 100)
            return {c + "倍" + ("半" if rest == 50 else "") for c in _cn(whole)} if rest in (0, 50) else set()
        if unit == "多出" and v in (50, 100):
            return {"一半"} if v == 50 else {"一倍"}
        whole, rest = divmod(v, 10)
        if rest not in (0, 5):
            return set()
        if whole == 0:
            return {"半成"}
        return {c + "成" + ("半" if rest else "") for c in _cn(whole)}
    return set()


def _rule_value(rules, key, unit):
    if "/" in key:
        a, b = (_rule_value(rules, k, "") for k in key.split("/"))
        if a is None or not b:
            return None
        return a * 100 // b - (100 if unit == "多出" else 0)
    name, _, idx = key.partition(".")
    v = rules.get(name)
    if idx and isinstance(v, list):
        i = int(idx)
        v = v[i] if -len(v) <= i < len(v) else None
    return v if isinstance(v, int) and not isinstance(v, bool) else None


def check_term_numbers(terms, rules, rep):
    """词表带数的条目写 rules:[[规则键, 单位]]，数从 data/rules.json 取，换成说法后要在 text 里。"""
    for k, v in terms.items():
        for key, unit in v.get("rules", []):
            val = _rule_value(rules, key, unit)
            if val is None:
                rep.errs.append(f"terms.{k}: data/rules.json 里没有 {key}")
                continue
            says = _say(val, unit)
            if not any(s in v.get("text", "") for s in says):
                want = "、".join(sorted(says)) or f"{val}（{unit}说不出）"
                rep.errs.append(f"terms.{k}: 规则 {key}={val}，词表该写「{want}」：{v.get('text')}")


def check_teach_handover(story, rep, load):
    """清早教一样（teach.json）、傍晚当面收（handover.json），14-playtest3 第 9、17 条。"""
    p = os.path.join(story, "teach.json")
    for k, v in ((load(p, rep) or {}).get("topics", {}) if os.path.exists(p) else {}).items():
        w = f"teach.{k}"
        if "who" in v:
            rep.errs.append(f"{w}: 清早教学规则直说，前面不写谁说的（统筹 12-27）")
        lim = LIMITS["line"]
        if len(gate.render(v.get("text", ""))) > lim:
            rep.errs.append(f"{w}: 超过 {lim} 字")
        if "——" in v.get("text", "") or "您" in v.get("text", ""):
            rep.errs.append(f"{w}: 不用角色腔调：{v.get('text')}")
        for key in ("text", "try"):
            gate.check_text(v.get(key, ""), None, f"{w}.{key}", rep.errs, rep.warns)
        if not v.get("pic") or not v.get("try"):
            rep.errs.append(f"{w}: 要有小图说明 pic 和马上能试的 try")
    p = os.path.join(story, "handover.json")
    if not os.path.exists(p):
        rep.quota("data/story/handover.json 还没有")
        return
    people = (load(p, rep) or {}).get("people", {})
    for who in RESIDENTS:
        ln = people.get(who)
        if not ln:
            rep.errs.append(f"handover: 少了{who}")
            continue
        if ln.get("who") not in SPEAKERS or SPEAKER_OWNER_OF(ln.get("who")) != who:
            rep.errs.append(f"handover.{who}: 说话的要是它自己：{ln.get('who')}")
        if len(gate.render(ln.get("text", ""))) > 24:
            rep.errs.append(f"handover.{who}: 超过 24 字")
        gate.check_text(ln.get("text", ""), ln.get("who"), f"handover.{who}", rep.errs, rep.warns)


def SPEAKER_OWNER_OF(who):
    from schema import SPEAKER_OWNER
    return SPEAKER_OWNER.get(who, who)


def check_terms(story, rep, load):
    """词表：一词一句，16 字以内，带数的照规则写；glossary 的键都要有。"""
    p = os.path.join(story, "terms.json")
    if not os.path.exists(p):
        rep.quota("data/story/terms.json 还没有")
        return
    terms = (load(p, rep) or {}).get("terms", {})
    for k, v in terms.items():
        t = v.get("text", "")
        if not t or len(t) > 40:     # 统筹 12-27：名词写成通顺的一句，不压成电报
            rep.errs.append(f"terms.{k}: 要一句、40 字以内（15-plain-text 第二节）：{t}")
        if len(gate.sentences(t)) > 1:
            rep.errs.append(f"terms.{k}: 只许一句：{t}")
        gate.check_text(t, None, f"terms.{k}", rep.errs, rep.warns)
    rules = load(os.path.join(story, "..", "rules.json"), rep) or {}
    check_term_numbers(terms, rules, rep)
    on_cards = [k for k, v in terms.items() if v.get("list", "物品说明") == "物品说明"]
    if len(on_cards) > 36:      # 统筹 12-27：分「物品说明里的词」「其他」两组，物品说明那组 36 个以内（第三轮审查后放宽）
        rep.errs.append(f"terms: 物品说明里的词 {len(on_cards)} 个，要压到 36 个以内（15-plain-text 第三节，统筹 12-27）")
    for k, v in terms.items():
        if v.get("list", "物品说明") not in ("物品说明", "其他"):
            rep.errs.append(f"terms.{k}: list 只能是「物品说明」或「其他」")
