"""自测：规则题、日志重放、开关日志不影响结果、左右对调、物品检查。全过返回 0。"""
import random

from . import lineups as L
from .engine import run_battle
from .lab import ctx, random_set
from .lint import check as lint_check
from .log import KINDS, canon_text
from .quiz import check_all
from .replay import check as replay_check

BATTLES = 400


def test_quiz():
    failed = 0
    for no, title, diffs in check_all():
        print(f"  第 {no} 题 {title}：{'对上了' if not diffs else '对不上'}")
        for line, want, got in diffs[:4]:
            print(f"    第 {line + 1} 条  该是 {want}  实际 {got}")
        failed += bool(diffs)
    return failed == 0


def _spice(rng, side, catalog):
    """随机拨几个留给别的系统的开关，让自测也走到这些分支。"""
    small = [i for i in L.pool_ids(catalog) if catalog.items[i]["cells"] == 1]
    items = []
    for placed in side["items"]:
        extra = {}
        if catalog.items[placed["id"]]["cells"] > 1 and rng.random() < 0.5:
            extra["inner"] = {"id": rng.choice(small), "tier": 0}
        for key, value in (("nailed", True), ("split", True), ("start_water", "full"),
                           ("belly", 130), ("pct", 15), ("speed", 20)):
            if rng.random() < 0.12:
                extra[key] = value
        items.append({**placed, **extra})
    return {**side, "items": items, "calls_need": rng.choice((3, 3, 3, 4))}


def test_battles():
    rules, catalog = ctx()
    rng, bad, mirrored, cut = random.Random(2026), [], 0, 0
    for k in range(BATTLES):
        day = rng.randrange(1, 9)
        a, b = (L.to_side(g, day, rules, catalog) for g in random_set(k, day, 2, catalog, rules))
        if k % 2:
            a, b = _spice(rng, a, catalog), _spice(rng, b, catalog)
        kw = {"nails": 4} if k % 7 == 0 else {}
        line = rules.water_line[day - 1]
        logged = run_battle(a, b, line, catalog, rules, log=True, **kw)
        again = run_battle(a, b, line, catalog, rules, log=True, **kw)
        plain = run_battle(a, b, line, catalog, rules, **kw)
        if canon_text(logged.events) != canon_text(again.events):
            bad.append((k, "同一局跑两遍日志不同"))
        if (logged.winner, logged.ticks, logged.breaks) != (plain.winner, plain.ticks, plain.breaks):
            bad.append((k, "开不开日志结果不同"))
        wrong = replay_check(logged.events)
        if wrong:
            bad.append((k, "日志重放对不上", wrong[0]))
        if any(ev["k"] not in KINDS or ev["c"] >= ev["i"] for ev in logged.events):
            bad.append((k, "事件种类或因果序号不对"))
        if logged.ticks > rules.end_tick:
            bad.append((k, "超过雨停还没结束"))
        cut += any(ev["k"] == "到头" and ev["x"]["why"] == "三层" for ev in logged.events)
        if not kw:
            swapped = run_battle(b, a, line, catalog, rules)
            want = {0: 1, 1: 0, -1: -1}[plain.winner]
            mirrored += (swapped.winner, swapped.ticks) != (want, plain.ticks)
    for item in bad[:5]:
        print("  ", item)
    print(f"  {BATTLES} 场：错 {len(bad)}；左右对调后结果不同 {mirrored} 场；碰到三层上限 {cut} 场")
    return not bad and mirrored <= BATTLES // 40


def test_items():
    _, catalog = ctx()
    bad, quota, n = lint_check(catalog)
    print(f"  {n} 件，主动作占比 {quota}")
    for line in bad:
        print("  ", line)
    return not bad


def test_frozen():
    """tests/rules/frozen/：物品定义内嵌成 def 的老样本，规则不变就该一字不差。"""
    import json
    from .rules import FIXTURES
    rules, catalog = ctx()
    bad = 0
    for path in sorted((FIXTURES.parent / "rules" / "frozen").glob("*.json")):
        fx = json.loads(path.read_text(encoding="utf-8"))
        r = run_battle(fx["me"], fx["foe"], fx["line"], catalog, rules, nails=fx.get("nails", 0), log=True)
        same = canon_text(r.events) == canon_text(fx["log"])
        bad += not same
        print(f"  {path.name}：{'一字不差' if same else '对不上'}")
    return bad == 0


def test_schema():
    """写法白名单（审查 1、3）：落点、多余的键、mod 写错都要拦下。"""
    from .schema import check_item
    bad = [{"on": "full", "do": [{"a": "fall", "shape": "方", "seg": "heavy", "v": 5}]}],
    cases = [
        ([{"on": "full", "do": [{"a": "fall", "shape": "方", "seg": "heavy", "v": 5}]}], "seg 不认识"),
        ([{"on": "full", "do": [{"a": "fall", "shape": "方", "v": 5, "seat": 1}]}], "不认识的键"),
        ([{"on": "full", "mod": [3, 4], "do": [{"a": "fall", "shape": "方", "v": 5}]}], "mod"),
    ]
    ok = True
    for abil, want in cases:
        got = check_item({"id": "x", "abil": abil})
        print(f"  {want}：{got or '没拦住'}")
        ok &= want in got
    return ok and bool(bad)


def main():
    ok = True
    for name, fn in (("规则题", test_quiz), ("写法白名单", test_schema), ("冻住的样本", test_frozen),
                     ("对局", test_battles), ("物品", test_items)):
        print(f"【{name}】")
        passed = fn()
        print("  通过" if passed else "  没过")
        ok &= passed
    return 0 if ok else 1
