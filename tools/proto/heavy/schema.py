"""物品写法的白名单（审查 3）：每个动作认哪些键、键认哪些值，读的是 data/parts/schema.json，和 GDScript 那份同一张表。
不认识的键或值一律算物品表错误，不许静默走默认。"""
from .rules import PRICES, load_json

SCHEMA = load_json("parts/schema.json")
PARTS = load_json("parts/actions.json")
TAG_CHARS = "方圆软气沿尖盖嘴招容滑"


def _int(v):
    return isinstance(v, int) and not isinstance(v, bool)


def _num_or_tiers(v):
    return _int(v) or (isinstance(v, list) and len(v) == 4 and all(_int(x) for x in v))


def _check_pile(v):
    if v == "ev":
        return ""
    if not isinstance(v, dict):
        return f"pile 写法不认得：{v}"
    for k, x in v.items():
        table = SCHEMA["enum"].get("pile_" + k)
        if table is None:
            return f"pile 里不认识的键 {k}"
        if x not in table:
            return f"pile 的 {k} 不认识 {x}"
    return ""


def _check_value(kind, key, rule, v):
    enum = SCHEMA["enum"]
    if rule is True:
        return "" if v in (1, True) else f"{kind} 的 {key} 只能写 1"
    if rule == "int":
        return "" if _int(v) else f"{kind} 的 {key} 要整数"
    if rule == "who":
        return "" if v in enum["who"] else f"{kind} 的 {key} 不认识 {v}"
    if rule == "pile":
        return _check_pile(v)
    if rule == "tag":
        return "" if isinstance(v, str) and v and all(c in TAG_CHARS for c in v) else f"{kind} 的 tag 不认识 {v}"
    if isinstance(rule, list):
        return "" if v in rule else f"{kind} 的 {key} 不认识 {v}"
    return f"{kind} 的 {key} 写法表里没定"


def check_act(act):
    kind = act.get("a")
    rules = SCHEMA["actions"].get(kind)
    if rules is None:
        return f"不认识的动作 {kind}"
    for key, v in act.items():
        if key in rules:
            bad = _check_value(kind, key, rules[key], v)
        elif key not in SCHEMA["common"]:
            bad = f"{kind} 不认识的键 {key}"
        elif key == "per":
            bad = "" if v in SCHEMA["enum"]["per"] else f"{kind} 的 per 不认识 {v}"
        elif key == "price":
            bad = "" if v in PRICES["weight"] or "weight" in PARTS.get(v, {}) else f"{kind} 的 price 不认识 {v}"
        elif key in ("share", "k_share", "top_share", "odds", "split", "per_max", "k10"):
            bad = "" if _int(v) else f"{kind} 的 {key} 要整数"
        elif key in ("v", "take_pct"):
            bad = "" if _num_or_tiers(v) else f"{kind} 的 {key} 要整数或四档的数组"
        else:
            bad = ""
        if bad:
            return bad
    return ""


def check_ability(ab):
    for key in ab:
        if key not in SCHEMA["ability"]:
            return f"口里不认识的键 {key}"
    mod = ab.get("mod")
    if mod is not None:
        if not (isinstance(mod, list) and len(mod) == 2 and all(_int(x) for x in mod) and mod[0] >= 1
                and 0 <= mod[1] <= mod[0]):
            return f"mod 要写 [每几次, 第几次]，第几次在 0 到每几次之间：{mod}"
    for act in ab.get("do", []):
        bad = check_act(act)
        if bad:
            return bad
    return ""


def check_item(item):
    """返回第一处错，没错返回空串。"""
    abils = list(item.get("abil", [])) + list((item.get("star") or {}).get("abil", []))
    for k, ab in enumerate(abils):
        bad = check_ability(ab)
        if bad:
            return f"{item.get('id')} 第 {k + 1} 个口：{bad}"
    return ""
