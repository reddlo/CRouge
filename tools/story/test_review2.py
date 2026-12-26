"""第二轮审查（docs/reports/2026-12-26-code-review-2.json「剧情接入与跨局」）的数据部分自测。

    py -3 -X utf8 tools/story/test_review2.py

每条对一条审查编号；先写成会失败的，再改数据。只读 data/ 和 src/，不改。
"""
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
STORY = os.path.join(ROOT, "data", "story")
TESTS = []


def test(fn):
    TESTS.append(fn)
    return fn


def load(*parts):
    with open(os.path.join(ROOT, *parts), encoding="utf-8") as f:
        return json.load(f)


def scenes():
    d = os.path.join(STORY, "scenes")
    return [load("data", "story", "scenes", f) for f in sorted(os.listdir(d)) if f.endswith(".json")]


def quests():
    d = os.path.join(STORY, "quests")
    return [load("data", "story", "quests", f) for f in sorted(os.listdir(d)) if f.endswith(".json")]


def src_text():
    out = []
    for base, _, files in os.walk(os.path.join(ROOT, "src")):
        for f in files:
            if f.endswith(".gd"):
                with open(os.path.join(base, f), encoding="utf-8") as fh:
                    out.append(fh.read())
    return "\n".join(out)


def flags_set_by_data():
    out = set()

    def walk(node):
        if isinstance(node, dict):
            for k, v in node.items():
                if k in ("flag", "flag_ever") and isinstance(v, str):
                    out.add(v)
                walk(v)
        elif isinstance(node, list):
            for v in node:
                walk(v)
    for s in scenes():
        walk(s.get("choices", []))
    for q in quests():
        walk(q.get("on_deliver", []))
        walk(q.get("on_expire", []))
    return out


# ---------- 第 3 条：解锁读的 flag 没人设 ----------

@test
def t3_shutiao_sets_ransom_flag():
    q = load("data", "story", "quests", "shutiao.json")
    flags = [x.get("flag") for x in q.get("on_deliver", []) if isinstance(x, dict)]
    assert "提手.赎回" in flags, f"shutiao 交货要设「提手.赎回」（run_end 读它解第六种弯法），现在只设 {flags}"
    assert "先押着.放了提手" in flags, "原来那条「先押着.放了提手」要留着"


@test
def t3_flags_read_by_code_are_set_somewhere():
    src = src_text()
    read = set(re.findall(r'flags"\]\.has\("([^"]+)"\)', src))
    set_in_code = set(re.findall(r'flags"\]\["([^"]+)"\]\s*=', src))
    missing = sorted(read - flags_set_by_data() - set_in_code)
    assert not missing, f"代码读这些 flag，数据和代码都没人设：{missing}"


def main():
    only = sys.argv[1:]
    bad = 0
    for fn in TESTS:
        if only and not any(fn.__name__.startswith(o) for o in only):
            continue
        try:
            fn()
            print(f"过  {fn.__name__}")
        except AssertionError as e:
            bad += 1
            print(f"败  {fn.__name__}：{e}")
    print(f"失败 {bad}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
