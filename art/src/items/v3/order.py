"""铺图次序：并行跑 src/cli/art_order.gd，合并后写 docs/design/items/art/order.md。

    py -3 -B art/src/items/v3/order.py [--runs 400] [--procs 5] [--cut 0.10]

Godot 进程低优先级（BELOW_NORMAL），同时不超过 5 个。--cut 是「算头三天」的门槛：第一局头三天里
至少这么多局见到过的物品。
"""

import argparse
import json
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
GODOT = os.environ.get("GODOT", "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe")
DOC = ROOT / "docs/design/items/art/order.md"
FAM = {"gun": "滚球", "luo": "堆叠", "zhan": "粘", "ding": "气泡", "yi": "溢", "bie": "蓄力",
       "tao": "套娃", "shao": "跑腿", "zan": "攒", "huang": "摇摆", "lao": "打捞"}
CN = {"滚": "gun", "摞": "luo", "粘": "zhan", "顶": "ding", "溢": "yi", "憋": "bie",
      "套": "tao", "捎": "shao", "攒": "zan", "晃": "huang", "捞": "lao"}


def items():
    out = {}
    for path in sorted((ROOT / "data/items").glob("*.json")):
        for it in json.loads(path.read_text("utf8")):
            out[it["id"]] = dict(it, file=path.stem)
    return out


def run(runs, procs):
    per = -(-runs // procs)
    flags = 0x00004000 if os.name == "nt" else 0  # BELOW_NORMAL_PRIORITY_CLASS
    with tempfile.TemporaryDirectory(dir=ROOT / ".scratch") as tmp:
        jobs = []
        for p in range(procs):
            out = Path(tmp) / f"{p}.json"
            cmd = [GODOT, "--headless", "--path", str(ROOT), "-s", "src/cli/art_order.gd", "--",
                   "--seed", str(1 + p * per), "--runs", str(per), "--out", str(out)]
            jobs.append((subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                          creationflags=flags), out))
        total, counts = 0, {}
        for proc, out in jobs:
            proc.wait(timeout=900)
            data = json.loads(out.read_text("utf8"))
            total += data["runs"]
            for k, v in data["counts"].items():
                counts[k] = counts.get(k, 0) + v
    return total, counts


def family(it):
    if it["file"] in FAM:
        return FAM[it["file"]]
    return "桥：" + "、".join(FAM[CN[c]] for c in (it.get("fam", ""), it.get("fam2", "")) if c in CN)


def write(total, counts, cut):
    table = items()
    rows = sorted(table.values(), key=lambda it: (-counts.get(it["id"], 0), it["file"], it["id"]))
    early = [it for it in rows if counts.get(it["id"], 0) >= cut * total]
    lines = [
        "# 物品图铺图次序",
        "",
        f"全部 {len(rows)} 件，按「第一局头三天见到的机会」从高到低排。由 `art/src/items/v3/order.py` 生成，"
        f"它并行跑 `src/cli/art_order.gd`：用真的开局、地图、商店、事件、对手抽取代码，随机、贪心、专精三种自动玩家"
        f"轮流打第一局到第三天结束，共 {total} 局。商店货、路边战斗奖励、事件和挑选里给的、对手架上的，"
        "只要出现在画面上就算见到，同一局只算一次。",
        "",
        f"**算头三天的：{len(early)} 件**，即至少 {cut:.0%} 的局在头三天见到过的（表里机会一栏 ≥ {cut:.0%}）。"
        "其余按同一个次序往下画。物品改了、货池改了，重跑一遍。",
        "",
        "| 次序 | 编号 | 名字 | 格 | 类 | 机会 | 头三天 |",
        "|---|---|---|---|---|---|---|",
    ]
    for n, it in enumerate(rows, 1):
        share = counts.get(it["id"], 0) / max(1, total)
        mark = "是" if it in early else ""
        lines.append(f"| {n} | `{it['id']}` | {it['name']} | {it['cells']} | {family(it)} | {share:.1%} | {mark} |")
    DOC.write_text("\n".join(lines) + "\n", encoding="utf8", newline="\n")
    print(f"{total} 局，头三天 {len(early)} 件，写入 {DOC}")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--runs", type=int, default=400)
    parser.add_argument("--procs", type=int, default=5)
    parser.add_argument("--cut", type=float, default=0.10)
    args = parser.parse_args()
    total, counts = run(args.runs, min(5, args.procs))
    write(total, counts, args.cut)


if __name__ == "__main__":
    main()
