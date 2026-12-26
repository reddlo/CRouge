"""场面、托付用到的键和取值，对着代码认得的名单查（契约七第六节）。

名单 data/run/story_keys.json 由功能系统线从代码常量导出，骨架线补 need、do、after、until。
取值写法：null 不查；数组是允许的取值；"int" "bool" "str" 查类型；对象按子键再查一层；
after 里冒号结尾的是前缀。

need、do、after、until 骨架线还在补（2026-12-26），这四类先报提醒；补完把 SOFT 清空。
"""
import json
import os
import re

KEYS_FILE = os.path.join("data", "run", "story_keys.json")
SOFT = {"need", "do", "after", "until"}
TEXT_REF = re.compile(r"\{([A-Za-z_][\w.]*(?::\d+)?)\}")


def load_keys(root):
    p = os.path.join(root, KEYS_FILE)
    if not os.path.exists(p):
        return None
    with open(p, encoding="utf-8") as f:
        return json.load(f)


class _Out:
    def __init__(self, rep, where):
        self.rep, self.where = rep, where

    def bad(self, kind, msg):
        (self.rep.warns if kind in SOFT else self.rep.errs).append(f"{self.where}: {msg}")


def value_ok(spec, v):
    if spec is None:
        return True
    if isinstance(spec, list):
        return v in spec
    if spec == "int":
        return isinstance(v, int) and not isinstance(v, bool)
    if spec == "bool":
        return isinstance(v, bool)
    if spec == "str":
        return isinstance(v, str)
    if isinstance(spec, dict):
        return isinstance(v, dict) and all(k not in spec or value_ok(spec[k], x) for k, x in v.items())
    return True


def _table(keys, kind, out, table_name, d):
    table = keys.get(table_name, {})
    for k, v in d.items():
        if k not in table:
            out.bad(kind, f"{table_name} 的键代码不认得：{k}")
        elif not value_ok(table[k], v):
            out.bad(kind, f"{table_name}.{k} 的取值代码不认得：{json.dumps(v, ensure_ascii=False)}")


def _filters(keys, out, s):
    looks = [c.get("count", {}) for c in s.get("when", {}).get("shelf", [])]
    looks += [b.get("filter", {}) for b in (s.get("bind") or {}).values() if isinstance(b, dict)]
    for ch in s.get("choices", []):
        looks += [n["has"] for n in ch.get("need", []) if isinstance(n, dict) and isinstance(n.get("has"), dict)]
    for f in looks:
        _table(keys, "filter", out, "filter", f)


def _bind(keys, out, s):
    b = keys.get("bind", {})
    for name, spec in (s.get("bind") or {}).items():
        if spec.get("pick") not in b.get("pick", []):
            out.bad("bind", f"bind.{name}.pick 代码不认得：{spec.get('pick')}")
        if "from" in spec and spec["from"] not in b.get("from", []):
            out.bad("bind", f"bind.{name}.from 代码不认得：{spec['from']}")


def _verbs(keys, out, items, kind):
    table = keys.get(kind, {})
    for it in items or []:
        if not isinstance(it, dict) or len(it) != 1:
            continue
        verb, arg = next(iter(it.items()))
        if verb not in table:
            out.bad(kind, f"{kind} 的动词代码不认得：{verb}")
        elif not value_ok(table[verb], arg):
            out.bad(kind, f"{kind}.{verb} 的取值代码不认得：{json.dumps(arg, ensure_ascii=False)}")
        if verb == "away" and isinstance(arg, dict):
            _verbs(keys, out, arg.get("back", []), "do")


def _after_ok(keys, a):
    for k in keys.get("after", []):
        if a == k or (k.endswith(":") and a.startswith(k) and len(a) > len(k)):
            return True
    return False


def _later(keys, out, items):
    for e in items or []:
        a = str(e.get("after", ""))
        if not _after_ok(keys, a):
            out.bad("after", f"later.after 代码不认得：{a}")
        u = str(e.get("until", "once"))
        if u not in keys.get("until", []) and not any(x.endswith(":") and u.startswith(x) for x in keys.get("until", [])):
            out.bad("until", f"later.until 代码不认得：{u}")
        _verbs(keys, out, e.get("do", []), "do")


def _texts(s):
    out = [s.get("stage", ""), (s.get("seen_again") or {}).get("stage", "")]
    out += [ln.get("text", "") for ln in s.get("lines", []) + s.get("pleas", [])]
    for ch in s.get("choices", []):
        out.append(ch.get("text", ""))
        r = ch.get("reply") or {}
        out += [r.get("text", ""), r.get("aside", "") or ""]
        out += [(e.get("say") or {}).get("text", "") for e in ch.get("later", [])]
    for v in s.get("again", []) or []:
        out.append(v.get("stage", ""))
        out += [ln.get("text", "") for ln in v.get("lines", [])]
    return out


def _fill(keys, out, s):
    fill = keys.get("fill", [])
    binds = set((s.get("bind") or {}).keys())
    for t in _texts(s):
        for ref in TEXT_REF.findall(t or ""):
            if ref in fill or ref in binds:
                continue
            if any(f.endswith(":") and ref.startswith(f) for f in fill):
                continue
            out.bad("fill", f"占位符 {{{ref}}} 代码填不了（不在 fill 名单，也不是 bind 的变量）")


def check_scene(s, where, keys, rep):
    out = _Out(rep, where)
    when = dict(s.get("when", {}))
    _table(keys, "when", out, "when", when)
    hist = when.get("history")
    if isinstance(hist, dict):
        _table(keys, "history", out, "history", hist)
    _filters(keys, out, s)
    _bind(keys, out, s)
    for ch in s.get("choices", []):
        _verbs(keys, out, ch.get("need", []), "need")
        _verbs(keys, out, ch.get("now", []), "do")
        _later(keys, out, ch.get("later", []))
    _fill(keys, out, s)


def check_quest(q, where, keys, rep):
    out = _Out(rep, where)
    _verbs(keys, out, q.get("on_deliver", []), "do")
    _verbs(keys, out, q.get("on_expire", []), "do")


def run_all(root, story, rep, load):
    keys = load_keys(root)
    if keys is None:
        rep.warns.append(f"{KEYS_FILE} 还没有（系统线导出），键名没对着代码查")
        return
    d = os.path.join(story, "scenes")
    for fname in sorted(os.listdir(d)):
        if fname.endswith(".json"):
            s = load(os.path.join(d, fname), rep)
            if s and s.get("kind") != "ending":
                check_scene(s, f"scenes/{fname}", keys, rep)
    qd = os.path.join(story, "quests")
    for fname in sorted(os.listdir(qd)) if os.path.isdir(qd) else []:
        if fname.endswith(".json"):
            q = load(os.path.join(qd, fname), rep)
            if q:
                check_quest(q, f"quests/{fname}", keys, rep)
