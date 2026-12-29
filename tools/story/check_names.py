"""居民的名字：显示的名字在 data/story/roles.json 的 show（英文名见 22-english 第 3 节）。
show 不许重名：二十位之间不重，也不许跟物品、木板、配件、强化、缺陷的名字一样。
旧外号是中文，给玩家看的字里再出现就是残留中文，归 gate.py 查。
"""
import json
import os
import re

# 旧外号（中文）现在一律算残留中文，由 gate.py 查；这里留着名单只为了 show 不许再用它们
OLD = ["一堆", "晒两天", "一肚子", "响得很", "隔代", "撑着", "拿着呢", "沾光", "漏网", "别晃",
       "两片", "挨个儿", "先押着", "过堂", "没拆", "封口"]


def _all_names(root, load, rep):
    """物品、木板、配件、强化、缺陷……data 底下（除了剧情、对手、居民表）所有 name。"""
    names = {}

    def walk(o, f):
        if isinstance(o, dict):
            for k, v in o.items():
                if k == "name" and isinstance(v, str):
                    names.setdefault(v, f)
                walk(v, f)
        elif isinstance(o, list):
            for v in o:
                walk(v, f)

    data = os.path.join(root, "data")
    for dirpath, _dirs, files in os.walk(data):
        rel = os.path.relpath(dirpath, data).replace("\\", "/")
        if rel.split("/")[0] in ("story", "foes"):
            continue
        for fname in files:
            if fname.endswith(".json") and not (rel == "run" and fname == "people.json"):
                walk(load(os.path.join(dirpath, fname), rep), f"{rel}/{fname}")
    return names


def check_shows(root, rep, load):
    roles = (load(os.path.join(root, "data", "story", "roles.json"), rep) or {}).get("people", {})
    names = _all_names(root, load, rep)
    seen = {}
    for who, v in roles.items():
        show = str(v.get("show", ""))
        if not show:
            rep.errs.append(f"roles.{who}: 没有 show")
            continue
        if show in seen:
            rep.errs.append(f"roles.{who}: show「{show}」和 {seen[show]} 重名")
        seen[show] = who
        if show in names:
            rep.errs.append(f"roles.{who}: show「{show}」和 {names[show]} 里的名字重了")
        if show in OLD and show != who:
            rep.errs.append(f"roles.{who}: show 不能用旧外号「{show}」")
        role = v.get("role")
        if role and who not in ("倒倒", "浅浅", "掂掂"):
            rep.errs.append(f"roles.{who}: role 只留给倒倒、浅浅、掂掂")


def run(root, rep, load):
    check_shows(root, rep, load)
