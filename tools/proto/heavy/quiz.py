"""规则题：细则文末那十个局面。want 是手算的，不是引擎吐出来的；对不上就是有一边错了。"""
from .engine import run_battle
from .formula import Catalog
from .rules import FIXTURES, RULES, load_json

SKIP = {"开场", "水", "压"}


def _full_item(item):
    return {"tags": "", "secs": 1, **item}


def battle_of(quiz, log=True):
    catalog = Catalog([_full_item(i) for i in quiz["items"]])
    rules = RULES.but(end_tick=min(quiz["until"], RULES.end_tick), call_ramp=(), call_ramp_late=())   # 题是按一桶一秒手算的
    return run_battle(quiz["me"], quiz["foe"], quiz["line"], catalog, rules,
                      nails=quiz.get("nails", 0), log=log)


def short_line(ev):
    """题目里用的短写法：拍 种类 谁 对谁 多少 差。"""
    return f"{ev['t']} {ev['k']} {ev['s']} {ev['o'] or '-'} {ev['n']} {ev.get('d', '-')}"


def got_lines(quiz):
    result = battle_of(quiz)
    lines = [short_line(ev) for ev in result.events if ev["k"] not in SKIP]
    if quiz["until"] < RULES.end_tick and lines and lines[-1].split()[1] == "完":
        lines.pop()                 # 题目提前截断，最后那条「完」不算
    return lines


def load_quiz():
    """细则第 21 节的十道，加上收新零件时补的（tests/rules/quiz_parts.json）。"""
    extra = FIXTURES.parent / "rules"
    more = load_json("quiz_parts.json", extra)["quiz"] if (extra / "quiz_parts.json").exists() else []
    return load_json("quiz.json", FIXTURES)["quiz"] + more


def check_all():
    """返回 [(题号, 标题, 差异清单)]，差异为空就是对上了。"""
    report = []
    for quiz in load_quiz():
        want, got = quiz["want"], got_lines(quiz)
        diffs = [(i, w, g) for i, (w, g) in enumerate(zip(want + ["—"] * len(got), got + ["—"] * len(want)))
                 if w != g]
        report.append((quiz["no"], quiz["title"], diffs))
    return report


# ---------- 印成细则第 21 节 ----------

WHAT = {
    "fall": "落{shape} {n}", "gas": "往对面{seg}顶气 {n}", "push": "把对面中段或梢段最重一堆往里推，至多 {n}",
    "crack": "把对面最重一堆裂开，至多 {n}", "turn": "把对面中段或梢段最重的方变成圆，至多 {n}",
    "gather": "归堆，至多 {n}", "swap": "对换，至多 {n}", "swallow": "吞自己近段最重一堆，至多 {n}",
    "dump": "把肚里的倒成方块，落在{seg}", "pour": "灌 {n} 滴给外侧邻居", "stash": "肚里攒 {n}",
    "goo": "糊住对面最快的一件 {n} 拍", "lid": "盖住对面最快的一件 {n} 拍", "open": "让里侧邻居敞开 {n} 拍",
    "nail": "钉住自己梢段的圆，至多 {n}", "rush": "抢声 {n} 拍", "cut": "断声 {n} 拍",
}
WHEN = {"full": "接满", "start": "开场", "tick2": "每两秒，肚里有东西时", "in_fall": "里侧邻居落块",
        "out_fall": "外侧邻居落块", "call_me": "数我第 {nth} 声", "call_opp": "对面被数到第 {nth} 声"}
SEG = {"near": "近段", "mid": "中段", "tip": "梢段", "here": "开口那段"}


def _say(item):
    parts = []
    for ab in item["abil"]:
        acts = []
        for act in ab["do"]:
            seg = SEG.get(act.get("seg", ""), "")
            text = WHAT[act["a"]].format(shape=act.get("shape", ""), n=act.get("v", ""), seg=seg)
            acts.append(text + (f"（{seg}）" if act["a"] == "fall" and seg else ""))
        once = "，每场一次" if ab.get("max") == 1 else ""
        parts.append(f"{WHEN[ab['on']].format(nth=ab.get('nth', ''))}{once}：{'，再'.join(acts)}")
    rain = "不接雨" if item.get("rain") == "none" else f"{item['secs']} 秒"
    tags = f"，带{item['tags']}" if item.get("tags") else ""
    return f"**{item['name']}** `{item['id']}`（{item['cells']} 格，{rain}{tags}）{'；'.join(parts)}"


def markdown():
    out = []
    for quiz in load_quiz():
        names = {i["id"]: i["name"] for i in quiz["items"]}
        cells = {i["id"]: i["cells"] for i in quiz["items"]}
        out.append(f"### 第 {quiz['no']} 题　{quiz['title']}\n")
        nails = f"，封口 {quiz['nails']} 根钉" if quiz.get("nails") else ""
        out.append(f"离水值 {quiz['line']}{nails}。看到第 {quiz['until']} 拍为止。\n")
        out += [f"- {_say(item)}" for item in quiz["items"]]
        for key, who in (("me", "我"), ("foe", "对面")):
            row = [f"第 {p['cell']}{'–' + str(p['cell'] + cells[p['id']] - 1) if cells[p['id']] > 1 else ''} 格 {names[p['id']]}"
                   for p in quiz[key]["items"]]
            out.append(f"- {who}（{quiz[key]['cells']} 格架子）：{'，'.join(row) or '空架子'}")
        out.append("\n| 拍 | 种类 | 谁 | 对谁 | 多少 | 压力差 |\n|---|---|---|---|---|---|")
        events = [ev for ev in battle_of(quiz).events if ev["k"] not in SKIP]
        for line, ev in zip(quiz["want"], events):      # 自测保证两边一一对上；去处和缘由从日志补
            t, kind, who, to, n, diff = line.split()
            x = ev.get("x", {})
            to += f" → {x['to']}" if "to" in x else ""
            kind += f"（{x.get('why') or x.get('how') or x.get('was')}）" if {"why", "how", "was"} & set(x) else ""
            out.append(f"| {t} | {kind} | {who} | {to} | {n} | {diff} |".replace("| - ", "| "))
        out.append(f"\n{quiz['why']}\n")
    return "\n".join(out)
