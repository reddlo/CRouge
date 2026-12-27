"""居民的名字（统筹 12-27）：外号不再当名字用，显示的名字在 data/story/roles.json 的 show。

两条：
1. 给玩家看的字里不许再拿旧外号当名字（「撑着说」「漏网的商店」）；
   当动词、当量词用的照常（「先押着」「别晃我」「最重一堆」「没拆开」）。
2. show 不许重名：二十位之间不重，也不许跟物品、木板、配件、强化、缺陷的名字一样。
"""
import json
import os
import re

OLD = ["一堆", "晒两天", "一肚子", "响得很", "隔代", "撑着", "拿着呢", "沾光", "漏网", "别晃",
       "两片", "挨个儿", "先押着", "过堂", "没拆", "封口",
       "胶棒", "木斗", "澄水瓶", "放账的", "郎中"]  # 统筹 12-27：沾光的叫法胶棒改刷子、隔代的木斗改木盒，旧叫法也不许再出

# 这些写法里的旧外号不是名字
NOT_NAME = re.compile("|".join([
    r"最重的?那?一堆", r"[那这哪每某同]一堆", r"成一堆", r"一大堆", r"一堆一堆", r"多一堆", r"一堆[块圆方泥气球东钱水沙土石软]",
    r"封口坛", r"封口葫芦", r"封口[的了住上]?[盖泥条罐]",
    r"一肚子[气话火水]",
    r"晒两天[就的]", r"这儿晒两天",
    r"[你我它他她别还硬在要都谁]撑着", r"撑着[点呢些住不]",
    r"别晃[我它了啊着，]", r"[，。]别晃", r"^别晃",
    r"[我你它]拿着呢",
    r"没拆[开封过的，]", r"[我你它]没拆",
    r"[的就是，。]先押着", r"^先押着", r"先押着[吧的。]",
    r"沾[点了]光", r"漏网之", r"那两片", r"两片[儿叶]", r"挨个儿[地]",
]))

# 不是给玩家看的字段（键、条件、注释、设计备注）
KEY_FIELDS = {"who", "id", "key", "to", "from", "host", "by", "keeper", "name", "people", "speaker", "last", "bind",
              "need", "when", "do", "after", "until", "fill", "filter", "history", "kind", "group", "pic", "tag", "seen",
              "flag", "flags", "set", "if", "unless", "mod", "pay", "reward", "note", "cast", "help", "idea", "settle",
              "about", "place", "foe", "unflag", "old", "here", "flags_any", "flags_all", "flags_none", "people_here",
              "away_at", "_说明"}
SKIP_FILES = {"roles.json", "terms.json", "quest_ids.json"}


def is_name_use(text, start, n):
    """text[start:start+len(n)] 是旧外号；落在 NOT_NAME 某个匹配里就不算名字。"""
    end = start + len(n)
    for m in NOT_NAME.finditer(text):
        if m.start() < end and start < m.end():
            return False
    return True


def name_uses(text):
    out = []
    for n in OLD:
        for m in re.finditer(re.escape(n), text):
            if is_name_use(text, m.start(), n):
                out.append(n)
    return out


def _walk(node, path, hits):
    if isinstance(node, dict):
        pairs = node.items()
    elif isinstance(node, list):
        pairs = enumerate(node)
    else:
        return
    for k, v in pairs:
        if isinstance(k, str) and k in KEY_FIELDS:
            continue
        p = f"{path}.{k}" if isinstance(k, str) else f"{path}[{k}]"
        if isinstance(v, str):
            for n in name_uses(v):
                hits.append((p, n, v))
            if "记账的的" in v:
                hits.append((p, "记账的的", v))
        else:
            _walk(v, p, hits)


def _foes_rows(root, load, rep):
    d = os.path.join(root, "data", "foes")
    for fname in sorted(os.listdir(d)) if os.path.isdir(d) else []:
        if fname.endswith(".json"):
            for row in load(os.path.join(d, fname), rep) or []:
                yield f"foes/{fname}:{row.get('id')}", {"line": row.get("line", ""), "trick": row.get("trick", "")}


def check_old_names(root, rep, load):
    story = os.path.join(root, "data", "story")
    for dirpath, _dirs, files in os.walk(story):
        for fname in sorted(files):
            if not fname.endswith(".json") or fname in SKIP_FILES:
                continue
            f = os.path.join(dirpath, fname)
            hits = []
            _walk(load(f, rep), "", hits)
            rel = os.path.relpath(f, story).replace("\\", "/")
            for p, n, v in hits:
                rep.errs.append(f"{rel}{p}: 旧外号「{n}」当名字用了，换成 roles.json 的 show：{v[:40]}")
    for where, row in _foes_rows(root, load, rep):
        hits = []
        _walk(row, "", hits)
        for p, n, v in hits:
            rep.errs.append(f"{where}{p}: 旧外号「{n}」当名字用了：{v[:40]}")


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
    check_old_names(root, rep, load)
    check_shows(root, rep, load)
