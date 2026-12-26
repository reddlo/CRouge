"""审查 break 的九套坏组合，按第二轮规则重跑；另加几套对照（同样的痕不换口、同钱白板）。
  py -3 -X utf8 tests/systems/break_lab/rerun.py   （RB_FOES 缺省 foes_head.json）
"""
import os
os.environ.setdefault("RB_FOES", "foes_head.json")
from bench import *
from r6 import head, D3
def extra():
    return [
     combo("5 对照 痕不换口", 5, [I("gundan",1), I("yacangshi",1,d=D3), I("yacangshi",1,d=D3), I("gundan",0), I("gundan",0)]),
     combo("5b 对照 痕不换口", 3, [I("yacangshi",1,d=["daiqi","furuan","daixiao"]), I("yacangshi",0,d=["daiqi","furuan","daixiao"]), I("gundan",0)]),
     combo("4 对照 白板×9", 5, [I("blank1",1) for _ in range(9)]),
     combo("2 对照 实压舱不换", 5, [None]*6+[I("yacangshi",2)]),
     combo("2b 天8 托付按新编号", 8, [None]*6+[I("yacangshi",3,m="k22",l="c20",q="shitou",since=3)]),
    ]
if __name__ == "__main__":
    P = Pool(3, init); init()
    evaluate(head() + extra(), P)
