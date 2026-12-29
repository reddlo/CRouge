"""台词说到的事要有对应条件（第二轮审查剧情第 4、5、10 条）。check.py 逐段调 check_facts。

查：
- 配角会开口、或台词当他在场说的，when.people_here 里要有他（五位主角常在，不用写）。
- 场面写了时辰（天刚鼓起来、天坠到架子顶……），when.step 要对得上。
- 说到明晚、明早，最晚第七天；说到后晚，最晚第六天。
- 两个数的差不许写死（写 {dianzi_gap}）。
- 选项文字不许嵌 choose 的变量（还没挑，会读成「挑一件」）。
- when.shelf、bind.filter、need.has 里的形状标签要在物品表里有；dent 的名字要在凹痕表里有。
"""
import json
import os
import re

from schema import LEADS, RESIDENTS, SPEAKER_OWNER

MORNING = ("early in the morning", "Early in the morning", "first thing in the morning", "First thing in the morning")
EVENING = ("late in the day", "Late in the day", "just before night", "Just before night")

_cache = {}


def _items_tags(root):
    if "tags" in _cache:
        return _cache["tags"]
    out = set()
    d = os.path.join(root, "data", "items")
    for f in sorted(os.listdir(d)) if os.path.isdir(d) else []:
        if not f.endswith(".json"):
            continue
        with open(os.path.join(d, f), encoding="utf-8") as fh:
            data = json.load(fh)
        rows = data if isinstance(data, list) else data.get("items", data)
        if isinstance(rows, dict):
            rows = list(rows.values())
        for it in rows:
            if isinstance(it, dict):
                out.update(str(it.get("tags", "")))
    _cache["tags"] = out
    return out


def _dent_names(root):
    if "dents" in _cache:
        return _cache["dents"]
    out = set()
    p = os.path.join(root, "data", "systems", "dents.json")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as fh:
            for row in re.findall(r'"id"\s*:\s*"([^"]+)"\s*,\s*"name"\s*:\s*"([^"]+)"', fh.read()):
                out.update(row)
    _cache["dents"] = out
    return out


def _dent_ids(root):
    if "dent_ids" not in _cache:
        p = os.path.join(root, "data", "systems", "dents.json")
        with open(p, encoding="utf-8") as fh:
            _cache["dent_ids"] = {r["id"] for r in json.load(fh)}
    return _cache["dent_ids"]


def _dicts(node):
    if isinstance(node, dict):
        yield node
        for v in node.values():
            yield from _dicts(v)
    elif isinstance(node, list):
        for v in node:
            yield from _dicts(v)


def _cast_here(s, where, rep):
    here = set(s["when"].get("people_here", []))
    lead = SPEAKER_OWNER.get(s["cast"][0], s["cast"][0]) if s["cast"] else ""
    if s["kind"] == "mainline":
        return
    for c in s["cast"][1:]:
        who = SPEAKER_OWNER.get(c, c)
        if who in RESIDENTS and who not in LEADS and who != lead and who not in here:
            rep.errs.append(f"{where}: {who}在这段开口，when.people_here 里要有{who}")


def _time_words(s, where, rep):
    st = s["when"].get("step")
    for w in MORNING:
        if w in s["stage"] and st != 1:
            rep.errs.append(f"{where}: 场面写了「{w}」，when.step 要是 1")
    for w in EVENING:
        if w in s["stage"] and st != 3:
            rep.errs.append(f"{where}: 场面写了「{w}」，when.step 要是 3")


def _tomorrow(s, where, rep):
    text = json.dumps([s["stage"], s["lines"], s["choices"], s.get("again", [])], ensure_ascii=False)
    top = s["when"].get("day", [1, 8])[-1]
    if re.search(r"night after (tomorrow|next)|in two nights", text, re.I) and top > 6:
        rep.errs.append(f"{where}: 说到后晚，when.day 最晚到 6")
    elif re.search(r"tomorrow night|tomorrow morning|rival tomorrow|tomorrow's (fight|rival)", text, re.I) and top > 7:
        rep.errs.append(f"{where}: 说到明晚或明早，when.day 最晚到 7")


def _choose_in_text(s, where, rep):
    cb = {k for k, b in (s.get("bind") or {}).items() if isinstance(b, dict) and b.get("pick") == "choose"}
    for i, c in enumerate(s["choices"]):
        for ref in re.findall(r"\{(\w+)\}", c.get("text", "")):
            if ref in cb:
                rep.errs.append(f"{where}.choices[{i}]: 选项里嵌了还没挑的 {{{ref}}}，改说「一件……的」")


def _tags_dents(s, where, rep, root):
    tags, dents = _items_tags(root), _dent_names(root)
    looks = [s["when"].get("shelf", []), s.get("bind", {}), [c.get("need", []) for c in s["choices"]]]
    for d in _dicts(looks):
        if "tag" in d and isinstance(d["tag"], str) and tags and d["tag"] not in tags:
            rep.errs.append(f"{where}: 物品表里没有标签「{d['tag']}」，这段永远出不来")
    for d in _dicts([c.get("now", []) for c in s["choices"]] + [c.get("later", []) for c in s["choices"]]):
        dent = d.get("dent")
        if isinstance(dent, dict) and dents and dent.get("dent") not in dents:
            rep.errs.append(f"{where}: 凹痕表里没有「{dent.get('dent')}」")
        elif isinstance(dent, dict) and dent.get("dent") not in _dent_ids(root):
            rep.errs.append(f"{where}: 强化要按编号引用（名字会改）：「{dent.get('dent')}」")


HARD_GAP = re.compile(r"\b(off by|differ by|difference of|gap of|apart by) (\d+|one|two|three|four|five)\b|\b(one|two|three|\d+) apart\b", re.I)


def _strings(node):
    if isinstance(node, str):
        yield node
    elif isinstance(node, dict):
        for v in node.values():
            yield from _strings(v)
    elif isinstance(node, list):
        for v in node:
            yield from _strings(v)


def _hard_gap(s, where, rep):
    """垫子和封口两个数的差由系统算，写 {dianzi_gap}；「差一块」「差一粒」这种带量词的不算。"""
    look = [s.get("stage"), s.get("lines"), s.get("choices"), s.get("again"), s.get("seen_again")]
    for text in _strings(look):
        m = HARD_GAP.search(text)
        if m:
            rep.errs.append(f"{where}: 两个数的差不许写死「{m.group(0)}」，写 {{dianzi_gap}}：{text}")


PROMISE = re.compile(r"tomorrow morning|only for tonight|just for tonight|gone by morning|some other day|another day|I'll tell you (tomorrow|in the morning)", re.I)


def _promises(s, where, rep):
    """回话里许了下文（明早报、今晚就……），这一项要有 later 把下文说出来（14-playtest3 第 15 条）。"""
    for i, c in enumerate(s.get("choices", [])):
        r = c.get("reply") or {}
        text = (r.get("text") or "") + (r.get("aside") or "")
        m = PROMISE.search(text)
        if m and not any(e.get("say") for e in c.get("later", [])):
            rep.errs.append(f"{where}.choices[{i}]: 许了「{m.group(0)}」没有下文，later 里补一句：{text}")


def check_facts(s, where, rep, root):
    if s.get("kind") == "ending":
        return
    _cast_here(s, where, rep)
    _time_words(s, where, rep)
    _tomorrow(s, where, rep)
    _choose_in_text(s, where, rep)
    _tags_dents(s, where, rep, root)
    _hard_gap(s, where, rep)
    _promises(s, where, rep)
