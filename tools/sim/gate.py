"""入库检查：不打仗就能查的那几道闸（总纲第 7 节、契约一）。

查五样：格式、指纹、配额、重名、画得出来的字段。每条问题带文件名和行号。
「错」必须改，「提醒」看情况。带 needs 的物品零件不认得不算错，记成「待收编」。
"""
import re
from collections import Counter, defaultdict

from boot import DATA
from pool import FAM_FILES, FAMS, raw_items

ROLES = {"入门": 44, "主力": 110, "桥": 110, "改规则": 45, "怪东西": 15}
MAINS = {"落块": ("至多", 40), "动块": ("至少", 17), "动水": ("至少", 15),
         "数板": ("至少", 9), "肚邻": ("至少", 9), "钱日": ("至少", 10)}
TAG_CHARS = set("方圆软气沿尖滑嘴招容")      # 「盖」已改叫「滑」（2026-12-26）
FIELDS = ("id", "name", "cells", "secs", "tags", "fam", "fam2", "role", "main", "thing", "flavor",
          "text", "tune", "abil", "swap", "flaw")
COLORS = re.compile(r"[红黄蓝绿紫橙褐棕粉]|黑色|白色|灰色|金色|银色|青色")
ID_RE = re.compile(r"^[a-z][a-z0-9]*$")


class Findings:
    def __init__(self):
        self.rows = []                      # (级别, 闸, 位置, 话)

    def err(self, gate, where, text):
        self.rows.append(("错", gate, where, text))

    def warn(self, gate, where, text):
        self.rows.append(("提醒", gate, where, text))

    def note(self, gate, where, text):
        self.rows.append(("待收编", gate, where, text))

    def count(self, level):
        return sum(r[0] == level for r in self.rows)


def _where(fname, row, it):
    return f"{fname}:{row} {it.get('name', '?')}({it.get('id', '?')})"


def _parts():
    import heavy.actions as A
    import heavy.triggers as T
    from heavy.targets import ITEM_EXT
    import json
    targets = json.loads((DATA / "parts" / "targets.json").read_text(encoding="utf-8"))
    return {"act": set(A.ACTIONS), "on": set(T.TRIGGERS) | {"full"}, "if": set(T.CONDITIONS),
            "who": set(targets["items"]) | set(ITEM_EXT), "seg": set(targets["land"]) | {"any", "away"},
            "per": {k for k in targets["per"] if not k.startswith("_")}}


def _day_verbs():
    import json
    raw = json.loads((DATA / "systems" / "day_verbs.json").read_text(encoding="utf-8"))
    return {v["v"] for v in raw["list"]}


def check_fields(f, where, fname, it):
    for key in FIELDS:
        if key not in it:
            f.err("格式", where, f"缺字段 {key}")
    if not ID_RE.match(str(it.get("id", ""))):
        f.err("格式", where, "id 要全拼小写字母（可带数字）")
    name = str(it.get("name", ""))
    if not 1 <= len(name) <= 5:
        f.err("格式", where, f"名字 {len(name)} 个字，要 1 到 5 个")
    if it.get("cells") not in (1, 2, 3):
        f.err("格式", where, "cells 要 1–3")
    if not isinstance(it.get("secs"), int) or not 2 <= it["secs"] <= 14:
        f.err("格式", where, "secs 要 2–14 的整数")
    if it.get("rain") not in (None, "hold", "none"):
        f.err("格式", where, f"rain 只能省略、hold、none，写的是 {it['rain']}")
    bad_tags = set(it.get("tags", "")) - TAG_CHARS
    if "盖" in bad_tags:
        f.err("格式", where, "标签「盖」已改叫「滑」")
        bad_tags.discard("盖")
    if bad_tags:
        f.err("格式", where, f"不认识的标签 {''.join(sorted(bad_tags))}")
    if it.get("fam") not in FAMS:
        f.err("格式", where, f"族 {it.get('fam')} 不在十一族里")
    fam_of_file = FAM_FILES.get(fname[:-5])
    if fam_of_file and it.get("fam") != fam_of_file:
        f.err("格式", where, f"放在 {fname}，族却写 {it.get('fam')}")
    if it.get("fam2") and it["fam2"] not in FAMS:
        f.err("格式", where, f"fam2 {it['fam2']} 不在十一族里")
    if (it.get("role") == "桥") != bool(it.get("fam2")):
        f.err("格式", where, "桥件要写 fam2，非桥件 fam2 留空")
    if it.get("role") not in ROLES:
        f.err("格式", where, f"role {it.get('role')} 不认识")
    if it.get("main") not in MAINS:
        f.err("格式", where, f"main {it.get('main')} 不认识")
    if it.get("cond", 100) > 240:
        f.err("格式", where, "cond 封顶 240")
    if not set(it.get("swap", [])) <= {"mouth", "bottom"}:
        f.err("格式", where, "swap 只能有 mouth、bottom")
    if re.search(r"\d", str(it.get("text", ""))):
        f.warn("格式", where, "text 里写了数字，数字应由公式算")


def check_abils(f, where, it, parts):
    pending = set(it.get("needs", []))
    star = it.get("star")
    groups = [("", it.get("abil", []))]
    if star:
        if star.get("tier") not in (0, 1, 2, 3) or not star.get("text"):
            f.err("格式", where, "star 要写 tier(0–3)、text")
        if "abil" in star:
            groups.append(("★", star["abil"]))
        elif "day" not in star:
            f.warn("格式", where, "★只有一句话，没写 abil 也没写 day，程序执行不了")
    for label, abils in groups:
        if not isinstance(abils, list) or not abils:
            f.err("格式", where, f"{label}abil 要是非空数组")
            continue
        for ab in abils:
            _check_one(f, where, label, ab, parts, pending)
    if it.get("main") == "钱日" and "day" not in it:
        f.warn("格式", where, "钱日物品没写 day（白天的效果要写进 day，契约一第 2 节）")
    verbs = _day_verbs()
    for d in it.get("day", []) + (star or {}).get("day", []):
        if d.get("v") not in verbs:
            f.err("格式", where, f"day 的动词 {d.get('v')} 不在 data/systems/day_verbs.json 里")


def _check_one(f, where, label, ab, parts, pending):
    def unknown(kind, name):
        if name in pending:
            f.note("零件", where, f"{label}{kind} {name} 还在收编")
        else:
            f.err("零件", where, f"{label}不认识的{kind} {name}（也没写进 needs）")
    if ab.get("on") not in parts["on"]:
        unknown("触发", ab.get("on"))
    conds = ab.get("if", [])
    for c in conds if isinstance(conds, list) else [conds]:
        if c not in parts["if"]:
            unknown("条件", c)
    share = 0
    for act in ab.get("do", []):
        if act.get("a") not in parts["act"]:
            unknown("动作", act.get("a"))
        if isinstance(act.get("who"), str) and act["who"] not in parts["who"]:
            unknown("目标", act["who"])
        if isinstance(act.get("seg"), str) and act["seg"] not in parts["seg"]:
            unknown("落点", act["seg"])
        if act.get("per") and act["per"] not in parts["per"]:
            unknown("按什么算", act["per"])
        share += act.get("share", 0)
    if share > 130:
        f.warn("格式", where, f"一个口的 share 合计过多（>130）：{label}{share}")


def check_drawable(f, where, it):
    thing, flavor = str(it.get("thing", "")), str(it.get("flavor", ""))
    if len(thing) < 10:
        f.err("画得出来", where, f"thing 只有 {len(thing)} 个字，美术画不出来")
    elif len(thing) > 50:
        f.warn("画得出来", where, f"thing {len(thing)} 个字，要 30 字上下")
    hit = COLORS.search(thing)
    if hit:
        f.warn("画得出来", where, f"thing 里写了颜色「{hit.group()}」")
    if not flavor:
        f.err("画得出来", where, "没有 flavor")
    elif len(flavor) > 20:
        f.warn("画得出来", where, f"flavor {len(flavor)} 个字，14 字以内最好")


def check_unique(f, rows):
    for key in ("id", "name"):
        seen = defaultdict(list)
        for fname, row, it in rows:
            seen[it.get(key)].append(f"{fname}:{row}")
        for value, places in seen.items():
            if len(places) > 1:
                f.err("重名", "、".join(places), f"{key} 重了：{value}")


def check_fingerprints(f, rows):
    from heavy.lint import fingerprint
    same = defaultdict(list)
    for fname, row, it in rows:
        try:
            same[fingerprint(it)].append((fname, row, it))
        except (KeyError, TypeError) as err:
            f.err("指纹", _where(fname, row, it), f"算不了指纹：{err!r}")
    for group in same.values():
        names = "、".join(_where(*g) for g in group)
        if len(group) > 2:
            f.err("指纹", names, f"去掉数字后 {len(group)} 件一模一样（至多两件）")
        elif len(group) == 2:
            a, b = group[0][2], group[1][2]
            if a["cells"] == b["cells"] or a["tags"] == b["tags"]:
                f.err("指纹", names, "去掉数字后一样，格数和标签都得岔开")


def check_quota(f, rows):
    items = [it for _, _, it in rows]
    n = len(items)
    mains = Counter(it.get("main") for it in items)
    for main, (word, pct) in MAINS.items():
        got = 100 * mains[main] / n
        if (word == "至多" and got > pct) or (word == "至少" and got < pct):
            f.err("配额", "全池", f"主动作「{main}」占 {got:.1f}%，规定{word} {pct}%")
    roles = Counter(it.get("role") for it in items)
    for role, want in ROLES.items():
        if roles[role] != want:
            f.warn("配额", "全池", f"{role} {roles[role]} 件，总纲定 {want}")
    pairs = Counter(frozenset((it["fam"], it["fam2"])) for it in items if it.get("fam2"))
    for k, a in enumerate(FAMS):
        for b in FAMS[k + 1:]:
            got = pairs[frozenset((a, b))]
            if got != 2:
                f.warn("配额", "桥", f"{a}×{b} 的桥件 {got} 件，该 2 件")
    return {"件数": n, "主动作": {k: round(100 * v / n, 1) for k, v in mains.items()},
            "角色": dict(roles), "族": dict(Counter(it.get("fam") for it in items))}


def check_compile(f, catalog, rows):
    """四档都编得出来；灌出去不超过肚量九成；算出来的数不是 1 就是 0 的提醒一下。"""
    from heavy.formula import POUR_MAX_PCT
    for fname, row, it in rows:
        if it.get("needs") or it["id"] not in catalog.items:
            continue
        where = _where(fname, row, it)
        for tier in range(4):
            try:
                comp = catalog.get(it["id"], tier)
            except Exception as err:            # 报清楚哪件哪档，不吞
                f.err("编译", where, f"第 {tier} 档编不出来：{err!r}")
                break
            for ab in comp.abils:
                poured = sum(a["n"] * (3 if a.get("who") == "outs3" else 1) for a in ab.acts if a["a"] == "pour")
                if comp.cap and poured > comp.cap * POUR_MAX_PCT // 100:
                    f.err("编译", where, f"第 {tier} 档灌出去 {poured} 超过肚量九成")
            if tier == 0 and any(a.get("n") == 1 and "share" in it for ab in comp.abils for a in ab.acts):
                f.warn("编译", where, "薄档有动作算出来只有 1，数太小")


def run_gate(catalog):
    rows = raw_items()
    f, parts = Findings(), _parts()
    for fname, row, it in rows:
        where = _where(fname, row, it)
        check_fields(f, where, fname, it)
        check_abils(f, where, it, parts)
        check_drawable(f, where, it)
    check_unique(f, rows)
    check_fingerprints(f, rows)
    summary = check_quota(f, rows)
    check_compile(f, catalog, rows)
    summary["待收编件数"] = sum(1 for _, _, it in rows if it.get("needs"))
    return f, summary
