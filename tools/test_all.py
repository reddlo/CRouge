"""全套测试，拆开并行跑（同时最多 4 个，低优先级），每组一份日志，最后报哪组没过。

    py -3 tools/test_all.py            # 全部
    py -3 tools/test_all.py rules items   # 只跑名字里带这些字的组

Godot 路径读环境变量 CROUGE_GODOT_CONSOLE，没有就用 F:/Tools/Godot 下的 4.8。日志写在 .scratch/test_all/。
"""
import os
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.getenv("CROUGE_GODOT_CONSOLE") or "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe"
LOGS = ROOT / ".scratch" / "test_all"


def gd(script, *args):
    cmd = [GODOT, "--headless", "--path", str(ROOT), "--script", script]
    return cmd + (["--", *args] if args else [])


GROUPS = [
    ("rules-题和样本", gd("res://tests/rules/run.gd", "--only=quiz,fixtures,errors,speed,grow")),
    ("rules-两份实现", gd("res://tests/rules/run.gd", "--only=cross")),
    ("rules-卡面", gd("res://tests/rules/run.gd", "--only=phrase,logread,cards,piao,review2,english,fire")),
    ("run-骨架", gd("res://tests/run/run_tests.gd")),
    ("systems-功能", gd("res://tests/systems/run_tests.gd")),
    ("shell-外壳", gd("res://tests/shell/run.gd", "--skip=guide")),
    ("shell-开场小课和提示", gd("res://tests/shell/run.gd", "--only=guide")),
    ("items-卡面闸", gd("res://tests/items/run_cards.gd")),
    ("items-解锁保留", gd("res://tests/items/star_keeps.gd")),
    ("items-解锁不弱", gd("res://tests/items/star_scan.gd")),
    ("items-逐件真打", gd("res://tests/items/fight_cards.gd")),
    ("items-随机阵容真打", gd("res://tests/items/fight_all.gd")),
    ("story-文字闸", [sys.executable, "-X", "utf8", str(ROOT / "tools/story/test_gate.py")]),
    ("story-审查二", [sys.executable, "-X", "utf8", str(ROOT / "tools/story/test_review2.py")]),
    ("proto-原型全检", [sys.executable, "-X", "utf8", "run.py"], ROOT / "tools/proto"),   # 物品检查（快进不超肚量九成）在这里
]


def run(name, cmd, cwd=ROOT):
    LOGS.mkdir(parents=True, exist_ok=True)
    log = LOGS / (name + ".log")
    t0 = time.time()
    flags = 0x00004000 if os.name == "nt" else 0          # BELOW_NORMAL_PRIORITY_CLASS
    with open(log, "w", encoding="utf-8", errors="replace") as f:
        code = subprocess.call(cmd, cwd=cwd, stdout=f, stderr=subprocess.STDOUT, creationflags=flags,
                               preexec_fn=None if os.name == "nt" else (lambda: os.nice(10)))
    return name, code, time.time() - t0, log


def main():
    pick = sys.argv[1:]
    groups = [g for g in GROUPS if not pick or any(p in g[0] for p in pick)]
    bad = []
    with ThreadPoolExecutor(max_workers=4) as pool:
        for name, code, secs, log in pool.map(lambda g: run(*g), groups):
            print("%s  %-14s %5.0f 秒  %s" % ("过" if code == 0 else "没过", name, secs, log.relative_to(ROOT)))
            if code != 0:
                bad.append(name)
    print("全部通过" if not bad else "没过：" + "、".join(bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
