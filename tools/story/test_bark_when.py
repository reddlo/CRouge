"""招呼条件的值自测：py -3 -X utf8 tools/story/test_bark_when.py"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_more  # noqa: E402


class Rep:
    def __init__(self):
        self.errs = []


CASES = [({"flaw": True}, 0), ({"flaw": "yes"}, 1), ({"runs_min": 2}, 0), ({"runs_min": 0}, 1),
         ({"got": "man"}, 0), ({"got": [1, "x"]}, 0), ({"got": True}, 1), ({"flags_none": ["a"]}, 0), ({"flags_none": "a"}, 1)]
bad = 0
for w, n in CASES:
    r = Rep()
    check_more.bark_when_types(w, "t", r)
    if len(r.errs) != n:
        bad += 1
        print("✗", w, r.errs)
print("失败", bad)
sys.exit(1 if bad else 0)
