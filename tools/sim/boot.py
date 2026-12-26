"""把战斗原型 tools/proto/heavy 接进模拟台。

原型的 heavy/__init__ 一加载就读 ext/*.py，名字和 heavy 里已有的重了就退出。规则引擎线收编零件以后，
物品线的 ext 文件常常还没删，原型就整个起不来。模拟台不改别人的目录，这里换一种加载法：
已经收进 heavy 的同名零件以 heavy 为准，ext 里那份跳过，记进 SKIPPED，报告里照实写。
"""
import importlib.util
import sys
import types
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROTO = ROOT / "tools" / "proto"
DATA = ROOT / "data"
REPORTS = ROOT / "docs" / "reports"
SIM = Path(__file__).resolve().parent
OUT = SIM / "out"                      # 中间结果，不进库
SKIPPED = []                           # (文件, 种类, 名字)


def _bare_package():
    """先放一个不执行 __init__ 的 heavy 包，好在加载 ext 之前打补丁。"""
    if "heavy" in sys.modules:
        return
    pkg = types.ModuleType("heavy")
    pkg.__path__ = [str(PROTO / "heavy")]
    pkg.__file__ = str(PROTO / "heavy" / "__init__.py")
    sys.modules["heavy"] = pkg


def _tolerant_merge(target, extra, what, src):
    for key, value in extra.items():
        if key in target and target[key] is not value:
            SKIPPED.append((src, what, key))
            continue
        target[key] = value


def excluded_ids():
    """这次不量的物品：带 needs 的（零件还在收编），id 跨文件重复的（等物品线改名）。

    环境变量 SIM_WITH_NEEDS=1 时带 needs 的也量。
    """
    import json
    import os
    seen, dup, needs = set(), set(), set()
    for path in sorted((DATA / "items").glob("*.json")):
        for it in json.loads(path.read_text(encoding="utf-8")):
            (dup if it["id"] in seen else seen).add(it["id"])
            if it.get("needs"):
                needs.add(it["id"])
    return dup | (set() if os.environ.get("SIM_WITH_NEEDS") == "1" else needs), dup, needs


EXCLUDED, DUPLICATED, NEEDS = set(), set(), set()


def _patch_pool():
    from heavy import lineups
    original = lineups.pool_ids

    def pool_ids(catalog, only=None):
        return [i for i in original(catalog, only) if i not in EXCLUDED]

    lineups.pool_ids = pool_ids
    import heavy.lab
    import heavy.experiments
    heavy.lab.L.pool_ids = pool_ids       # 同一个模块对象，保险起见


def low_priority():
    """主人在这台机器上干活：模拟台的进程一律低优先级，子进程跟着继承。"""
    import os
    if os.name != "nt":
        return
    import ctypes
    BELOW_NORMAL = 0x4000
    ctypes.windll.kernel32.SetPriorityClass(ctypes.windll.kernel32.GetCurrentProcess(), BELOW_NORMAL)


MAX_PROCS = 5          # 这条线同时至多几个进程（统筹 12-26 定）


def boot():
    low_priority()
    if str(PROTO) not in sys.path:
        sys.path.insert(0, str(PROTO))
    if "heavy.ext" in sys.modules and getattr(sys.modules["heavy.ext"], "_sim_booted", False):
        return
    _bare_package()
    from heavy import ext
    ext._merge = _tolerant_merge
    ext._sim_booted = True
    ext.load_all()
    ex, dup, needs = excluded_ids()
    EXCLUDED.update(ex)
    DUPLICATED.update(dup)
    NEEDS.update(needs)
    _patch_pool()


boot()
