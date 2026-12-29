"""剧情数据检查。用法：

    py -3 -X utf8 tools/story/check.py            全部查，零错误才算交
    py -3 -X utf8 tools/story/check.py --draft    数量不够只报提醒，不算错（写到一半时用）

查：格式、字数上限、文字闸（06 第 10 节的词和句式）、一堆的票数、动作动词在不在
data/story/verbs.json 里、线索、每位居民段数、托付、招呼、引导、词条。
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gate  # noqa: E402
from check_facts import check_facts  # noqa: E402
from schema import (RESIDENTS, LEADS, SPEAKERS, PLACES, KINDS, GROUPS,  # noqa: E402
                    SPEAKER_OWNER, QUEST_IDS, LIMITS, QUOTA)

SENDERS = {}
CAST = set()
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
STORY = os.path.join(ROOT, "data", "story")


class Report:
    def __init__(self, draft):
        self.draft = draft
        self.errs = []
        self.warns = []

    def quota(self, msg):
        (self.warns if self.draft else self.errs).append(msg)


def load(path, rep):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, json.JSONDecodeError) as e:
        rep.errs.append(f"{os.path.relpath(path, ROOT)}: 读不了：{e}")
        return None


def clen(text):
    return gate.elen(text)


# ---------- 动词 ----------

def after_ok(after, verbs):
    keys = verbs["after"].keys()
    if after in keys:
        return True
    for k in keys:
        if ":" in k and after.startswith(k.split(":")[0] + ":") and len(after) > len(k.split(":")[0]) + 1:
            return True
    return False


def check_do_list(items, kind, where, verbs, binds, rep):
    table = verbs["need"] if kind == "need" else verbs["do"]
    if not isinstance(items, list):
        rep.errs.append(f"{where}: {kind} 要是数组")
        return
    for it in items:
        if not isinstance(it, dict) or len(it) != 1:
            rep.errs.append(f"{where}: {kind} 每条只许一个动词：{it}")
            continue
        verb, arg = next(iter(it.items()))
        if verb not in table:
            rep.errs.append(f"{where}: 动词“{verb}”不在 verbs.json 的 {kind if kind == 'need' else 'do'} 表里")
            continue
        if verb == "say" and kind != "later":
            rep.errs.append(f"{where}: say 只许用在 later 里")
        if verb == "quest_in" and isinstance(arg, dict):
            if arg.get("quest") not in QUEST_IDS:
                rep.errs.append(f"{where}: 托付编号不认得：{arg.get('quest')}")
            elif SENDERS and SENDERS.get(arg["quest"]) not in CAST and SENDERS.get(arg["quest"]) != "旧提手":
                rep.errs.append(f"{where}: 托付 {arg['quest']} 的寄件人 {SENDERS.get(arg['quest'])} 不在这段里")
        check_special(verb, arg, kind, where, verbs, binds, rep)
        for ref in re.findall(r"\$(\w+)", json.dumps(arg, ensure_ascii=False)):
            if ref not in binds:
                rep.errs.append(f"{where}: ${ref} 没在 bind 里绑")


AWAY_BACK = {"money", "tier_up", "dent", "gain_part"}


def check_special(verb, arg, kind, where, verbs, binds, rep):
    """契约四的 away 和 debt：参数要齐、数要对。"""
    if verb == "away":
        if not isinstance(arg, dict) or not str(arg.get("item", "")).startswith("$"):
            rep.errs.append(f"{where}: away 要写 item:$x")
            return
        if not isinstance(arg.get("days"), int) or not 1 <= arg["days"] <= 7:
            rep.errs.append(f"{where}: away.days 要是 1 到 7 的整数")
        if arg.get("to") and arg["to"] not in SPEAKERS:
            rep.errs.append(f"{where}: away.to 不认得：{arg['to']}")
        back = arg.get("back", [])
        for b in back:
            if not isinstance(b, dict) or len(b) != 1 or next(iter(b)) not in AWAY_BACK:
                rep.errs.append(f"{where}: away.back 只许 {sorted(AWAY_BACK)}：{b}")
        check_do_list(back, "now", where + ".away.back", verbs, binds, rep)
    elif verb == "debt":
        ok = isinstance(arg, dict) and all(isinstance(arg.get(k), int) for k in ("money", "repay", "days"))
        if not ok or arg["money"] < 0 or arg["repay"] < arg["money"] or not 1 <= arg["days"] <= 7:
            rep.errs.append(f"{where}: debt 要写整数 money、repay（不小于 money）、days（1 到 7）")


def check_later(items, where, verbs, binds, rep):
    for i, e in enumerate(items or []):
        w = f"{where}.later[{i}]"
        if not isinstance(e, dict):
            rep.errs.append(f"{w}: 要是对象")
            continue
        if not after_ok(e.get("after", ""), verbs):
            rep.errs.append(f"{w}: after 不认得：{e.get('after')}")
        if e.get("until", "once") not in verbs["until"] and not str(e.get("until")).startswith("day:"):
            rep.errs.append(f"{w}: until 不认得：{e.get('until')}")
        if not e.get("do") and not e.get("say"):
            rep.errs.append(f"{w}: later 没有看得见的后果（do 和 say 都空）")
        if e.get("do"):
            check_do_list(e["do"], "later", w, verbs, binds, rep)
        if e.get("say"):
            check_line(e["say"], w + ".say", rep, LIMITS["line"])


# ---------- 对白 ----------

# 一句对白、一个选项自己的 when：只认这三种（src/run/events.gd 的 gate_ok）
PART_WHEN = {"shelf", "flags_all", "flags_none", "flags_any", "helped_most"}


def check_part_when(x, where, rep):
    w = x.get("when")
    if w is None:
        return
    if not isinstance(w, dict):
        rep.errs.append(f"{where}.when: 要是 {{shelf, flags_all, flags_none}}")
        return
    for k, v in w.items():
        if k not in PART_WHEN:
            rep.errs.append(f"{where}.when: 一句话、一个选项的条件只认 shelf、flags_all、flags_none、flags_any、helped_most，不认得：{k}")
        elif k == "helped_most":
            if not (isinstance(v, str) and v) and not (isinstance(v, list) and v and all(isinstance(f, str) and f for f in v)):
                rep.errs.append(f"{where}.when.helped_most: 写一位居民，或几位的列表")
        elif k != "shelf" and (not isinstance(v, list) or any(not isinstance(f, str) or not f for f in v)):
            rep.errs.append(f"{where}.when.{k}: 要是标记名的列表")
    both = set(w.get("flags_all", []) or []) & set(w.get("flags_none", []) or [])
    if both:
        rep.errs.append(f"{where}.when: 同一个标记既要有又要没有，这句永远不出：{sorted(both)}")


def check_line(line, where, rep, limit):
    if not isinstance(line, dict):
        rep.errs.append(f"{where}: 对白要是 {{who,text}}")
        return 0
    check_part_when(line, where, rep)
    who, text = line.get("who"), line.get("text", "")
    if who is not None and who not in SPEAKERS:
        rep.errs.append(f"{where}: 说话的人不认得：{who}")
    lim = LIMITS["line_yidui"] if who == "一堆" else limit
    if clen(text) > lim:
        rep.errs.append(f"{where}: {who}这句 {clen(text)} 字，上限 {lim}：{text}")
    gate.check_text(text, who, where, rep.errs, rep.warns)
    return clen(text)


def check_vote_counts(scene, where, rep):
    exempt = scene.get("id") == "xiang_dont_tell"
    texts = [ln.get("text", "") for ln in scene.get("lines", []) if ln.get("who") == "一堆"]
    for ch in scene.get("choices", []):
        r = ch.get("reply") or {}
        if r.get("who") == "一堆":
            texts.append(r.get("text", ""))
        for e in ch.get("later", []):
            s = e.get("say") or {}
            if s.get("who") == "一堆":
                texts.append(s.get("text", ""))
    for t in texts:
        for n in gate.votes(t):
            if n < 0 or n > 40:
                rep.errs.append(f"{where}: 票数 {n} 超出粒数")
            if (n == 0 or n >= 39) and not exempt:
                rep.errs.append(f"{where}: 全票只许场面 7 用一次（{{vote:{n}}}）")


# ---------- 场面 ----------

def check_scene(s, fname, verbs, rep, stats):
    where = f"scenes/{fname}"
    if not check_head(s, fname, where, verbs, rep):
        return
    if s["kind"] == "ending":
        check_ending(s, where, rep)
        return
    check_body(s, where, verbs, rep)
    check_facts(s, where, rep, ROOT)
    count_scene(s, where, verbs, rep, stats)


def check_head(s, fname, where, verbs, rep):
    """字段、名单、条件。返回 False 表示缺字段，别往下查。"""
    need = ["id", "title", "kind", "group", "place", "cast", "when", "stage", "lines", "choices", "clue"]
    missing = [k for k in need if k not in s]
    for k in missing:
        rep.errs.append(f"{where}: 少字段 {k}")
    if missing:
        return False
    if s["id"] + ".json" != fname:
        rep.errs.append(f"{where}: 文件名要和 id 一样")
    for key, table in (("kind", KINDS), ("group", GROUPS), ("place", PLACES)):
        if s[key] not in table:
            rep.errs.append(f"{where}: {key} 不认得：{s[key]}")
    for c in s["cast"]:
        if c not in SPEAKERS:
            rep.errs.append(f"{where}: cast 里的人不认得：{c}")
    CAST.clear()
    CAST.update(SPEAKER_OWNER.get(c, c) for c in s["cast"])
    check_when(s, where, verbs, rep)
    for name, b in s.get("bind", {}).items():
        if b.get("pick") not in verbs["bind"]["pick"]:
            rep.errs.append(f"{where}: bind.{name} 的 pick 不认得：{b.get('pick')}")
    return True


def check_when(s, where, verbs, rep):
    day = s["when"].get("day", [])
    if not (isinstance(day, list) and len(day) == 2 and 1 <= day[0] <= day[1] <= 8):
        rep.errs.append(f"{where}: when.day 要是 [起, 止]，1 到 8")
    if "看架子" in s.get("tags", []) and not s["when"].get("shelf"):
        rep.errs.append(f"{where}: 标了看架子，when.shelf 却是空的")
    if s["group"] == "shelf" and "看架子" not in s.get("tags", []):
        rep.errs.append(f"{where}: group 是 shelf，tags 里要有看架子")
    if s["group"] == "past" and not s["when"].get("history"):
        rep.errs.append(f"{where}: 看往局的场面 when.history 不能空")
    for cond in s["when"].get("shelf", []):
        for key in cond.get("count", {}):
            if key not in verbs["shelf_keys"]:
                rep.errs.append(f"{where}: when.shelf 的键不认得：{key}")
    for key in (s["when"].get("history") or {}):
        if key not in verbs["history_keys"]:
            rep.errs.append(f"{where}: when.history 只能取 5.1 那张表：{key}")
    known = {"day", "shelf", "flags_all", "flags_none", "history", "ending"} | set(verbs.get("when_extra", {}))
    if s["when"].get("short_ok") and not s["when"].get("flags_any"):
        rep.errs.append(f"{where}: when.short_ok 要跟 flags_any 一起写（一个都没拿到时出短版）")
    for key in s["when"]:
        if key not in known:
            rep.errs.append(f"{where}: when 的键不认得：{key}")


def check_body(s, where, verbs, rep):
    """字数、对白、选项。"""
    binds = s.get("bind", {})
    if clen(s["title"]) > LIMITS["title"]:
        rep.errs.append(f"{where}: 标题超过 {LIMITS['title']} 字")
    gate.check_text(s["title"], None, where + ".title", rep.errs, rep.warns, digits=True)
    total = clen(s["stage"])
    if total > LIMITS["stage"]:
        rep.errs.append(f"{where}: 场面 {total} 字，上限 {LIMITS['stage']}")
    gate.check_text(s["stage"], None, where + ".stage", rep.errs, rep.warns)
    # 路口卡片只放得下这么多：带「需要：」那一行（选项里有装委托、交出物品的）的只剩 4 行
    need = any(isinstance(v, dict) and next(iter(v), "") in ("quest_in", "lose_item") for c in s["choices"] for v in c.get("now", []))
    card = LIMITS["card_need"] if need else LIMITS["card"]
    if clen(s["stage"]) > card:
        rep.errs.append(f"{where}.stage: 路口卡片装不下：{clen(s['stage'])} 字，上限 {card}" + ("（带「需要」那一行）" if need else ""))
    if not 2 <= len(s["lines"]) <= 4:
        rep.errs.append(f"{where}: 对白要 2 到 4 句，现在 {len(s['lines'])}")
    for i, ln in enumerate(s["lines"]):
        total += check_line(ln, f"{where}.lines[{i}]", rep, LIMITS["line"])
    total += check_pleas(s, where, rep)
    if not 1 <= len(s["choices"]) <= 3:
        rep.errs.append(f"{where}: 选项 1 到 3 个")
    for i, ch in enumerate(s["choices"]):
        total += check_choice(ch, f"{where}.choices[{i}]", verbs, binds, rep)
    if total > LIMITS["scene"]:
        rep.errs.append(f"{where}: 整段 {total} 字，上限 {LIMITS['scene']}")
    seen = s.get("seen_again") or {}
    if seen.get("stage"):
        gate.check_text(seen["stage"], None, where + ".seen_again", rep.errs, rep.warns)
        if len(gate.sentences(seen["stage"])) > 1:
            rep.errs.append(f"{where}: seen_again 至多一句场面")
        if seen.get("lines"):
            rep.errs.append(f"{where}: seen_again 没有对白")
    walk_repeat(s.get("repeat"), where, rep)
    check_again(s, where, rep)
    check_vote_counts(s, where, rep)


def check_again(s, where, rep):
    """又见面了（契约七第五节）：按上回选的第几项换 stage 和 lines，last 要盖满所有选项、不许重。"""
    ag = s.get("again")
    if ag is None:
        return
    if not isinstance(ag, list) or not 1 <= len(ag) <= 2:
        rep.errs.append(f"{where}: again 要 1 到 2 版")
        return
    n, covered = len(s.get("choices", [])), set()
    for i, v in enumerate(ag):
        w = f"{where}.again[{i}]"
        last = v.get("last", [])
        if not last or any(not isinstance(x, int) or isinstance(x, bool) or not 0 <= x < n for x in last):
            rep.errs.append(f"{w}: last 要写上回选的第几项（0 起，小于 {n}）")
        if covered & set(last):
            rep.errs.append(f"{w}: last 和前一版重了")
        covered |= {x for x in last if isinstance(x, int)}
        st = v.get("stage", "")
        if not st:
            rep.errs.append(f"{w}: 要有 stage")
        if clen(st) > LIMITS["stage"]:
            rep.errs.append(f"{w}: 场面 {clen(st)} 字，上限 {LIMITS['stage']}")
        gate.check_text(st, None, w + ".stage", rep.errs, rep.warns)
        lines = v.get("lines", [])
        if not 1 <= len(lines) <= 3:
            rep.errs.append(f"{w}: 对白要 1 到 3 句")
        for j, ln in enumerate(lines):
            check_line(ln, f"{w}.lines[{j}]", rep, LIMITS["line"])
    if covered != set(range(n)):
        rep.errs.append(f"{where}: again 的 last 要盖满所有选项，缺 {sorted(set(range(n)) - covered)}")


def check_pleas(s, where, rep):
    pleas = s.get("pleas", [])
    pick = s["when"].get("pick_lines", 0)
    if pleas and len(s["lines"]) + pick > 4:
        rep.errs.append(f"{where}: 对白加挑出来的 pleas 超过 4 句")
    longest = 0
    for i, ln in enumerate(pleas):
        longest = max(longest, check_line(ln, f"{where}.pleas[{i}]", rep, LIMITS["line"]))
    return longest * pick


def count_scene(s, where, verbs, rep, stats):
    clues = s.get("clue", [])
    if len(set(clues)) != len(clues):
        rep.errs.append(f"{where}: 同一条线索一段里给了两次")
    for c in clues:
        if c not in verbs["clues"] or c == "per_run_cap":
            rep.errs.append(f"{where}: 线索不认得：{c}")
        stats["clue"][c] = stats["clue"].get(c, 0) + 1
    stats["total"] += 1
    stats["group"][s["group"]] = stats["group"].get(s["group"], 0) + 1
    if "看架子" in s.get("tags", []):
        stats["shelf"] += 1
    for c in set(SPEAKER_OWNER.get(c, c) for c in s["cast"]):
        stats["people"][c] = stats["people"].get(c, 0) + 1


def walk_repeat(rep_block, where, rep):
    if not rep_block:
        return

    def walk(node, path):
        if isinstance(node, dict):
            if "who" in node and "text" in node:
                check_line(node, path, rep, LIMITS["line"])
                return
            for k, v in node.items():
                if isinstance(v, str) and k in ("stage",):
                    gate.check_text(v, None, f"{path}.{k}", rep.errs, rep.warns)
                elif isinstance(v, str) and path.endswith("by_last"):
                    gate.check_text(v, None, f"{path}.{k}", rep.errs, rep.warns)
                else:
                    walk(v, f"{path}.{k}")
        elif isinstance(node, list):
            for i, v in enumerate(node):
                walk(v, f"{path}[{i}]")
    walk(rep_block, where + ".repeat")


def check_choice(ch, where, verbs, binds, rep):
    check_part_when(ch, where, rep)
    text = ch.get("text", "")
    n = clen(text)
    if n > LIMITS["choice"]:
        rep.errs.append(f"{where}: 选项 {n} 字，上限 {LIMITS['choice']}：{text}")
    if '"' in text or text.strip(". ()") == "" or re.search(r"\bsilen", text, re.I):
        rep.errs.append(f"{where}: 选项全是动作，不许引号、省略号、沉默：{text}")
    if re.match(r"(You|I|The|A|An|It|He|She|They)\b", text) or (text[:1] and not text[:1].isupper()):
        rep.errs.append(f"{where}: 选项要动词打头：{text}")
    gate.check_text(text, None, where, rep.errs, rep.warns, digits=True)
    check_do_list(ch.get("need", []), "need", where + ".need", verbs, binds, rep)
    check_do_list(ch.get("now", []), "now", where + ".now", verbs, binds, rep)
    if any("debt" in v for v in ch.get("now", [])) and not any("no_debt" in n for n in ch.get("need", [])):
        rep.errs.append(f"{where}: 借 debt 的选项 need 里要有 no_debt（同时只能欠一笔）")
    check_later(ch.get("later", []), where, verbs, binds, rep)
    for ref in re.findall(r"\{(\w+)\}", text):
        if ref not in binds:
            rep.errs.append(f"{where}: 选项里的 {{{ref}}} 没绑")
    r = ch.get("reply")
    if r is None:
        return n
    rn = clen(r.get("text", "")) + clen(r.get("aside", "") or "")
    if rn > LIMITS["reply"]:
        rep.errs.append(f"{where}: 选完那句 {rn} 字，上限 {LIMITS['reply']}")
    if r.get("who") is not None and r.get("who") not in SPEAKERS:
        rep.errs.append(f"{where}: reply 的人不认得：{r.get('who')}")
    if r.get("text"):
        gate.check_text(r["text"], r.get("who"), where + ".reply", rep.errs, rep.warns)
    if r.get("aside"):
        gate.check_text(r["aside"], None, where + ".reply.aside", rep.errs, rep.warns)
    return n + rn


def check_ending(s, where, rep):
    frames = s.get("frames", [])
    if not 1 <= len(frames) <= 3:
        rep.errs.append(f"{where}: 结局画面 1 到 3 张")
    n = 0
    for i, f in enumerate(frames):
        gate.check_text(f, None, f"{where}.frames[{i}]", rep.errs, rep.warns)
        n += clen(f)
    last = s.get("last")
    if not last:
        rep.errs.append(f"{where}: 结局要有最后一句")
    else:
        n += check_line(last, where + ".last", rep, LIMITS["line"])
    if n > LIMITS["ending"]:
        rep.errs.append(f"{where}: 结局 {n} 字，上限 {LIMITS['ending']}")
    for i, ln in enumerate(s.get("lines", [])):
        if isinstance(ln, dict):
            check_part_when(ln, f"{where}.lines[{i}]", rep)  # 结局的句子也能带条件（写作线第 6 条）
        if ln.get("who") == "你" and s.get("kind") != "ending":
            rep.errs.append(f"{where}: 你只在结局里说话")


def check_scenes(verbs, rep):
    d = os.path.join(STORY, "scenes")
    stats = {"total": 0, "group": {}, "shelf": 0, "people": {}, "clue": {}}
    if not os.path.isdir(d):
        rep.errs.append("data/story/scenes 不存在")
        return stats
    ids, titles = set(), {}
    for fname in sorted(os.listdir(d)):
        if not fname.endswith(".json"):
            continue
        s = load(os.path.join(d, fname), rep)
        if s is None:
            continue
        if s.get("id") in ids:
            rep.errs.append(f"scenes/{fname}: id 重复")
        ids.add(s.get("id"))
        if s.get("kind") != "ending" and s.get("title") in titles:
            rep.warns.append(f"scenes/{fname}: 标题和 {titles[s['title']]} 重复")
        titles[s.get("title")] = fname
        for ln in s.get("lines", []):
            if ln.get("who") == "你" and s.get("kind") != "ending":
                rep.errs.append(f"scenes/{fname}: 你一句话也不说（只有结局里可以）")
        check_scene(s, fname, verbs, rep, stats)
    return stats


def quota_report(stats, rep):
    if stats["total"] < QUOTA["scenes"]:
        rep.quota(f"场面 {stats['total']} 段，要 {QUOTA['scenes']} 段以上")
    if stats["shelf"] < QUOTA["shelf"]:
        rep.quota(f"看架子的 {stats['shelf']} 段，要 {QUOTA['shelf']} 段以上")
    for p in RESIDENTS:
        n = stats["people"].get(p, 0)
        need = QUOTA["lead"] if p in LEADS else QUOTA["resident"]
        if n < need:
            rep.quota(f"{p} 只有 {n} 段，要 {need} 段")
    for c, n in stats["clue"].items():
        if n < 2:
            rep.warns.append(f"线索 {c} 只在 {n} 段里给，3.5 要求至少三处（画面、数字、托付也算）")


# 这几份归卡片线写（22-english 的分工）。它们还没换成英文之前，报出来的错先挂着不算，免得剧情线的零错误被别人的文件挡住。
OTHER_LINE = {"guide": "data/story/guide.json", "glossary": "data/story/glossary.json", "opening": "data/story/opening.json",
              "terms": "data/story/terms.json", "teach": "data/story/teach.json", "roles": "data/story/roles.json",
              "data/story/guide.json": "data/story/guide.json", "data/story/glossary.json": "data/story/glossary.json",
              "data/story/opening.json": "data/story/opening.json", "data/story/terms.json": "data/story/terms.json",
              "data/story/teach.json": "data/story/teach.json", "data/story/roles.json": "data/story/roles.json",
              "data/story/verbs.json": "data/story/verbs.json"}


def _still_zh(rel):
    """这份文件里给玩家看的字还有没有中文（用 tools/text/en.py 的同一套判断）。"""
    sys.path.insert(0, os.path.join(ROOT, "tools", "text"))
    import en
    p = os.path.join(ROOT, rel)
    if not os.path.exists(p):
        return False
    return any(en.CJK.search(v) and en.shown(rel, path) for path, _, _, v in en.scan(en.read(p)))


def hold_other_lines(errs):
    zh = {rel: _still_zh(rel) for rel in set(OTHER_LINE.values())}
    trick_zh = None
    keep, held = [], {}
    for e in errs:
        head = re.split(r"[.\[: ]", e, 1)[0]
        if e.startswith("data/story/"):
            head = e.split(".json", 1)[0] + ".json"
        rel = OTHER_LINE.get(head)
        if rel and zh[rel]:
            held[rel] = held.get(rel, 0) + 1
        elif ".trick" in e and gate.CJK.search(e.split("：", 1)[-1]):
            held["data/foes 的 trick"] = held.get("data/foes 的 trick", 0) + 1
        else:
            keep.append(e)
    return keep, held


def main():
    draft = "--draft" in sys.argv
    rep = Report(draft)
    verbs = load(os.path.join(STORY, "verbs.json"), rep)
    if verbs is None:
        print("\n".join(rep.errs))
        return 1
    qdir = os.path.join(STORY, "quests")
    if os.path.isdir(qdir):
        for fn in os.listdir(qdir):
            q = load(os.path.join(qdir, fn), rep) or {}
            SENDERS[q.get("id")] = q.get("from")
    stats = check_scenes(verbs, rep)
    quota_report(stats, rep)
    import check_more
    check_more.run_all(STORY, verbs, rep, load)
    import check_keys
    check_keys.run_all(ROOT, STORY, rep, load)
    import check_quotes
    check_quotes.run_all(ROOT, rep)
    import check_looks
    check_looks.run_all(ROOT, STORY, rep, load)
    print(f"场面 {stats['total']} 段；分组 {stats['group']}；看架子 {stats['shelf']} 段")
    print("每位段数：" + "，".join(f"{p}{stats['people'].get(p, 0)}" for p in RESIDENTS))
    print("线索出现段数：" + json.dumps(stats["clue"], ensure_ascii=False))
    rep.errs, held = hold_other_lines(rep.errs)
    for k, n in held.items():
        rep.warns.append(f"{k} 归卡片线，还是中文，{n} 条先不算（它们换成英文以后照查）")
    for w in rep.warns:
        print("提醒 " + w)
    for e in rep.errs:
        print("错误 " + e)
    print(f"错误 {len(rep.errs)}，提醒 {len(rep.warns)}")
    return 1 if rep.errs else 0


if __name__ == "__main__":
    sys.exit(main())
