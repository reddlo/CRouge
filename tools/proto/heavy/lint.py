"""物品入库前能自动查的那几道闸（总纲第 7 节）。"""
from collections import Counter, defaultdict

from .actions import ACTIONS
from .formula import POUR_MAX_PCT
from .triggers import CONDITIONS, TRIGGERS

QUOTA = {"落块": ("至多", 40), "动块": ("至少", 17), "动水": ("至少", 15),
         "数板": ("至少", 9), "肚邻": ("至少", 9), "钱日": ("至少", 10)}


def _abilities(item):
    return item["abil"] + item.get("star", {}).get("abil", [])


def fingerprint(item):
    """去掉数字以后的一句话。"""
    parts = []
    for ab in item["abil"]:
        acts = "+".join(f"{a['a']}:{a.get('shape', '')}{a.get('to', '')}{a.get('who', '')}{a.get('dir', '')}"
                        f"{a.get('pile', '')}{a.get('seg', '')}{a.get('per', '')}" for a in ab["do"])
        parts.append(f"{ab['on']}{ab.get('nth', '')}|{ab.get('if', '')}|{acts}|{ab.get('max', '')}{ab.get('mod', '')}")
    special = "".join(sorted(set(item["tags"]) & set("沿尖盖嘴招容")))
    return " & ".join(parts) + special


def check(catalog):
    """返回问题清单，空的就是全过。"""
    items = [it for it in catalog.items.values() if it.get("main") != "白板"]
    bad = list(getattr(catalog, "errors", []))
    count = Counter(it["main"] for it in items)
    for main, (word, pct) in QUOTA.items():
        got = 100 * count[main] / len(items)
        if (word == "至多" and got > pct) or (word == "至少" and got < pct):
            bad.append(f"主动作「{main}」占 {got:.1f}%，规定{word} {pct}%")
    same = defaultdict(list)
    for it in items:
        same[fingerprint(it)].append(it)
        for ab in _abilities(it):
            if ab["on"] != "full" and ab["on"] not in TRIGGERS:
                bad.append(f"{it['name']}：不认识的触发 {ab['on']}")
            conds = ab.get("if", [])
            for name in conds if isinstance(conds, list) else [conds]:
                if name not in CONDITIONS:
                    bad.append(f"{it['name']}：不认识的条件 {name}")
            for act in ab["do"]:
                if act["a"] not in ACTIONS:
                    bad.append(f"{it['name']}：不认识的动作 {act['a']}")
        from .lineups import known
        if not known(it):
            continue
        for tier in range(4):
            comp = catalog.get(it["id"], tier)
            for ab in comp.abils:
                poured = sum(a["n"] * (3 if a.get("who") == "outs3" else 1) for a in ab.acts if a["a"] == "pour")
                if comp.cap and poured > comp.cap * POUR_MAX_PCT // 100:
                    bad.append(f"{it['name']}：灌出去 {poured} 超过肚量九成")
    for group in same.values():
        if len(group) > 2:
            bad.append("主句一模一样：" + "、".join(it["name"] for it in group))
        elif len(group) == 2 and (group[0]["cells"] == group[1]["cells"] or group[0]["tags"] == group[1]["tags"]):
            bad.append("主句一样，格数或标签没岔开：" + "、".join(it["name"] for it in group))
    return bad, {k: round(100 * v / len(items), 1) for k, v in count.items()}, len(items)
