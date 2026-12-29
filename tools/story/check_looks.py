"""居民改了样子以后，对白里不许再出现旧样子的词（统筹 12-27：当铺改成带锁的木柜台，记账的改成挂木牌的铁箍）。

查的范围：场面（cast 里有它的）、委托（from/to 是它的）、招呼和摊子（按 who 分的那一块）、data/run/quests.json（from/to 是它的）。
旧词只在跟它有关的文字里查，别的居民（晾衣杆的杆子、浅浅的盘底）不管。
"""
import json
import os
import re

OLD_LOOK = {
    "先押着": re.compile(r"\bbasin\b|\bupside[- ]down bowl\b|\brim of (its|the) bowl\b|\bstone chip\b", re.I),
    "挨个儿": re.compile(r"\blong pole\b|\b(its|the) pole\b|\brod\b|\bnew ring\b|\brings? on (its|the) pole\b", re.I),
}


def _texts(x):
    if isinstance(x, str):
        yield x
    elif isinstance(x, dict):
        for k, v in x.items():
            if k in ("id", "note", "about", "effect_from", "deliver_note", "gain", "idea", "flag", "unflag", "flags_all", "flags_none", "need"):
                continue
            yield from _texts(v)
    elif isinstance(x, list):
        for v in x:
            yield from _texts(v)


def _hit(rep, where, who, obj):
    pat = OLD_LOOK[who]
    for t in _texts(obj):
        m = pat.search(t)
        if m:
            rep.errs.append(f"{where}: {who}改了样子，对白里还有旧词「{m.group(0)}」：{t[:40]}")


def run_all(root, story, rep, load):
    sdir = os.path.join(story, "scenes")
    for fn in sorted(os.listdir(sdir)):
        s = load(os.path.join(sdir, fn), rep) or {}
        for who in OLD_LOOK:
            if who in s.get("cast", []):
                _hit(rep, f"scenes/{fn}", who, {k: v for k, v in s.items() if k not in ("when", "bind")})
    qdir = os.path.join(story, "quests")
    for fn in sorted(os.listdir(qdir)):
        q = load(os.path.join(qdir, fn), rep) or {}
        for who in OLD_LOOK:
            if who in (q.get("from"), q.get("to")):
                _hit(rep, f"quests/{fn}", who, q)
    for name in ("barks.json", "stalls.json"):
        d = load(os.path.join(story, name), rep) or {}
        for who in OLD_LOOK:
            if who in d.get("people", {}):
                _hit(rep, name, who, d["people"][who])
    rq = load(os.path.join(root, "data", "run", "quests.json"), rep) or []
    for q in rq if isinstance(rq, list) else []:
        for who in OLD_LOOK:
            if who in (q.get("from"), q.get("to")):
                _hit(rep, "data/run/quests.json", who, {"name": q.get("name"), "story": q.get("story")})
