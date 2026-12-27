"""住户阵容的两句话（data/foes/d*.json 的 line 和 trick）。

line：住户的主意，按性子说；同一位住户各套阵容不许重样，至少四种。
trick：战前那一句，人话，不超过 28 字，没有阿拉伯数字和冒号；
提到的物品必须在这套阵容里，而且至少点名一件。
"""
import json
import os
import re

import gate
from schema import RESIDENTS, LIMITS

TRICK_MAX = 28
ROOT_HINT = [os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))]
# 数目：几件、几格、几秒、第几、半格……一律不写
COUNT = re.compile(r"(第[一二三四五六七八九十]|[两二三四五六七八九十半]+[件格秒回次声拍成]|一[件格秒回声拍]|(?<!触发)一次)")
PREFIX = re.compile(r"^(小的|薄的|厚的)：")


def _items(root):
    names = {}
    d = os.path.join(root, "data", "items")
    for fname in os.listdir(d) if os.path.isdir(d) else []:
        if fname.endswith(".json"):
            with open(os.path.join(d, fname), encoding="utf-8") as f:
                for it in json.load(f):
                    names[it["id"]] = it.get("name", "")
    return names


_ROWS = {}


def _item_rows(root):
    if not _ROWS:
        d = os.path.join(root, "data", "items")
        for fname in os.listdir(d) if os.path.isdir(d) else []:
            if fname.endswith(".json"):
                with open(os.path.join(d, fname), encoding="utf-8") as f:
                    for it in json.load(f):
                        _ROWS[it["name"]] = it
    return _ROWS


OPP_WHO = {"front", "opp_fast1", "opp_fast2", "opp_fast3", "opp_full", "opp_outer"}
OPP_ANY = {"cut", "rush_opp", "arm_down"}


def _touches_opp(it, tier):
    """这件在这一档（到★档换成★那套）有没有冲着对面的动作。"""
    st = it.get("star") or {}
    abil = st["abil"] if st.get("abil") and tier >= int(st.get("tier", 3)) else it.get("abil", [])
    for ab in abil:
        for x in ab.get("do", []):
            pile = x.get("pile")
            side = pile.get("side") if isinstance(pile, dict) else pile
            if side == "opp" or x.get("who") in OPP_WHO or x.get("side") == "opp" or x.get("a") in OPP_ANY:
                return True
    return False


def _named(text, all_names, lineup=()):
    """文字里点到的物品名：短名被长名包住的不算；一个字的名字只认阵容里的。"""
    hits = [n for n in set(all_names) if (len(n) >= 2 or n in lineup) and n and n in text]
    return [n for n in hits if not any(n != m and n in m for m in hits)]


def _check_line_promise(f, where, rep):
    """压完以后没人接着说，住户的话里别许「压完再说」这类下文（14-playtest3 第 15 条）。"""
    m = re.search(r"压完再说|压完给你|压完我", str(f.get("line", "")))
    if m:
        rep.errs.append(f"{where}.line: 许了「{m.group(0)}」没有下文：{f.get('line')}")


def _check_line(f, where, rep):
    for seg in str(f.get("line", "")).split("／"):
        m = PREFIX.match(seg)
        who = m.group(1) if m else f["who"]
        text = seg[m.end():] if m else seg
        if len(gate.render(text)) > LIMITS["line"]:
            rep.errs.append(f"{where}.line: {len(text)} 字，上限 {LIMITS['line']}")
        gate.check_text(text, who, where + ".line", rep.errs, rep.warns)


def _lineup(f):
    """住户是 items；野物是各天的 by_day 加 loot。"""
    if "items" in f:
        return f["items"]
    out = list(f.get("loot", []))
    for arr in f.get("by_day", {}).values():
        out += arr
    return out


IDIOM = {"半桶水", "吹牛皮", "救命稻草", "落井石", "拖油瓶", "香蕉皮", "撑腰棍", "挡箭牌", "顶梁柱",
         "铁公鸡", "软柿子", "压箱底", "滚蛋", "冷板凳", "墙头草", "心头石", "闷葫芦", "竹篮打水"}


def _tricky(name):
    """容易读错的物品名：带你我它的、四个字以上的、像俗话的。"""
    return any(c in name for c in "的你我它") or len(name) >= 4 or name in IDIOM


def _tiers(f, names):
    out = {}
    for i in _lineup(f):
        n = names.get(i["id"], "")
        out[n] = max(out.get(n, -1), int(i.get("tier", 0)))
    return out


def _check_line_items(f, where, names, rep):
    """住户的话里提到的物品要在这套阵容里（14-playtest3 第 14 条）。"""
    lineup = set(_tiers(f, names))
    text = str(f.get("line", ""))
    for n in _named(text, names.values(), lineup):
        if n not in lineup:
            rep.errs.append(f"{where}.line: 提到的“{n}”不在这套阵容里：{text}")


def _check_trick(f, where, names, rep):
    t = f.get("trick")
    if t is None:
        return
    rows, tiers = _item_rows(ROOT_HINT[0]), _tiers(f, names)
    if "不碰你" in t:
        for n in _named(t, names.values(), set(tiers)):
            if n in rows and n in tiers and _touches_opp(rows[n], tiers[n]):
                rep.errs.append(f"{where}.trick: 「{n}」在这一档会冲着你来，不能写不碰你：{t}")
    if len(t) > TRICK_MAX:
        rep.errs.append(f"{where}.trick: {len(t)} 字，上限 {TRICK_MAX}：{t}")
    if re.search(r"[0-9：:]", t) or COUNT.search(t):
        rep.errs.append(f"{where}.trick: 不许数字、件数和冒号：{t}")
    lineup = {names.get(i["id"], "") for i in _lineup(f)}
    named = _named(t, names.values(), lineup)
    for n in named:
        if n not in lineup:
            rep.errs.append(f"{where}.trick: 提到的“{n}”不在这套阵容里")
    if not named:
        rep.errs.append(f"{where}.trick: 没点名阵容里的哪一件：{t}")
    for n in named:
        if _tricky(n) and f"「{n}」" not in t:
            rep.errs.append(f"{where}.trick: “{n}”容易读错，要加「」")
    gate.check_text(t, None, where + ".trick", rep.errs, rep.warns)


def check_foes(root, rep, load):
    d = os.path.join(root, "data", "foes")
    if not os.path.isdir(d):
        return
    names = _items(root)
    lines = {}
    for fname in sorted(os.listdir(d)):
        if not re.fullmatch(r"d\d\.json", fname):
            continue
        for f in load(os.path.join(d, fname), rep) or []:
            where = f"foes/{f.get('id')}"
            if f.get("who") not in RESIDENTS:
                rep.errs.append(f"{where}: 住户不认得：{f.get('who')}")
                continue
            _check_line(f, where, rep)
            _check_line_items(f, where, names, rep)
            _check_line_promise(f, where, rep)
            _check_trick(f, where, names, rep)
            seen = lines.setdefault(f["who"], {})
            if f.get("line") in seen:
                rep.errs.append(f"{where}.line: 和 {seen[f['line']]} 重样")
            seen[f.get("line")] = where
    check_wild(d, names, rep, load)
    for who, seen in lines.items():
        if len(seen) < 4:
            rep.errs.append(f"foes: {who} 的主意只有 {len(seen)} 种，至少四种")


def check_wild(d, names, rep, load):
    """野物：没有说话的人，line 当旁白查；trick 同住户的规矩。"""
    p = os.path.join(d, "wild.json")
    if not os.path.exists(p):
        return
    seen = {}
    for w in load(p, rep) or []:
        where = f"foes/wild/{w.get('id')}"
        gate.check_text(str(w.get("line", "")), None, where + ".line", rep.errs, rep.warns)
        _check_trick(w, where, names, rep)
        if w.get("trick") in seen:
            rep.warns.append(f"{where}.trick: 和 {seen[w['trick']]} 一样（同一件关键物品）")
        seen[w.get("trick")] = where
