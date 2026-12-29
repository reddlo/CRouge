"""一句对白、一个选项自己的 when 自测：py -3 -X utf8 tools/story/test_part_when.py"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check  # noqa: E402


class Rep:
    def __init__(self):
        self.errs, self.warns = [], []


CASES = [
    ({"when": {"flags_none": ["隔代.送走小的"]}}, 0),
    ({"when": {"flags_all": ["a.b"], "flags_none": ["c.d"]}}, 0),
    ({"when": {"shelf": [{"count": {"size": 1}, "op": ">=", "v": 1}]}}, 0),
    ({}, 0),
    ({"when": {"flag_none": ["a.b"]}}, 1),           # 键写错
    ({"when": {"flags_none": "a.b"}}, 1),             # 不是列表
    ({"when": {"flags_all": ["a.b"], "flags_none": ["a.b"]}}, 1),  # 永远不出
    ({"when": ["a.b"]}, 1),
    ({"when": {"flags_any": ["a.b", "c.d"]}}, 0),
    ({"when": {"helped_most": "撑着"}}, 0),
    ({"when": {"helped_most": ["撑着", "浅浅"]}}, 0),
    ({"when": {"helped_most": 3}}, 1),
]

bad = 0
for x, n in CASES:
    r = Rep()
    check.check_part_when(x, "t", r)
    if len(r.errs) != n:
        bad += 1
        print("✗", x, r.errs)
print("失败", bad)
sys.exit(1 if bad else 0)
