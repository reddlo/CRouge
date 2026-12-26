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


def _named(text, all_names):
    """文字里点到的物品名：短名被长名包住的不算。"""
    hits = [n for n in set(all_names) if len(n) >= 2 and n in text]
    return [n for n in hits if not any(n != m and n in m for m in hits)]


def _check_line(f, where, rep):
    for seg in str(f.get("line", "")).split("／"):
        m = PREFIX.match(seg)
        who = m.group(1) if m else f["who"]
        text = seg[m.end():] if m else seg
        if len(gate.render(text)) > LIMITS["line"]:
            rep.errs.append(f"{where}.line: {len(text)} 字，上限 {LIMITS['line']}")
        gate.check_text(text, who, where + ".line", rep.errs, rep.warns)


def _check_trick(f, where, names, rep):
    t = f.get("trick")
    if t is None:
        return
    if len(t) > TRICK_MAX:
        rep.errs.append(f"{where}.trick: {len(t)} 字，上限 {TRICK_MAX}：{t}")
    if re.search(r"[0-9：:]", t):
        rep.errs.append(f"{where}.trick: 不许数字和冒号：{t}")
    lineup = {names.get(i["id"], "") for i in f.get("items", [])}
    named = _named(t, names.values())
    for n in named:
        if n not in lineup:
            rep.errs.append(f"{where}.trick: 提到的“{n}”不在这套阵容里")
    if not named:
        rep.errs.append(f"{where}.trick: 没点名阵容里的哪一件：{t}")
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
            _check_trick(f, where, names, rep)
            seen = lines.setdefault(f["who"], {})
            if f.get("line") in seen:
                rep.errs.append(f"{where}.line: 和 {seen[f['line']]} 重样")
            seen[f.get("line")] = where
    for who, seen in lines.items():
        if len(seen) < 4:
            rep.errs.append(f"foes: {who} 的主意只有 {len(seen)} 种，至少四种")
