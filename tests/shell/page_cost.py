"""换页卡顿逐项计时：真外壳自动玩两局（一个进程，独立桌面、低优先级、--data 临时目录），
把超过 33 毫秒的帧按页面和花在哪一段拆开，出一张表。

    py -3 -X utf8 tests/shell/page_cost.py [--out DIR] [--runs 2] [--seed 31] [--tag before]

各段（毫秒，同一帧里累加；「画页面」包着「写字」「物品控件」「取图」这些）：
收结果（后台算完回主线程：校验、存档、算画面、换页）/ 存档 / 算画面 / 换页 / 建页 / 装战斗 / 画页面 / 写字 / 物品控件 /
取物品图 / 取立绘 / 取场景层 / 取小图标 / 读回像素 / 描轮廓 / 剪纸边 / 站人 / 机器人（自动玩自己想，不算游戏的）；
「其余」= 整帧 - 收结果 - 画页面 - 机器人（引擎排版字形、着色器头一次编译、上传贴图、战斗页逐帧都在这里）；render_cpu、gpu 是渲染线程和显卡。
结果：<out>/<tag>.json、<tag>.md；目标：每种页面头一回最慢一帧 ≤ 100 ms，之后每次换进来 ≤ 33 ms。
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import longplay  # noqa: E402

TOP = ["收结果", "画页面", "机器人", "点按", "逐帧", "战斗逐帧"]   # 最外层的几段（别的都包在它们里面），「其余」= 整帧减它们


def measure(out: Path, runs: int, seed: int, tag: str, extra: list | None = None) -> dict:
    folder = out / tag
    shutil.rmtree(folder, ignore_errors=True)
    data = folder / "data"
    data.mkdir(parents=True)
    plan = folder / "exits.json"
    plan.write_text(json.dumps({"todo": [], "done": {}}), encoding="utf-8")
    r = longplay.launch(folder, data, ["--runs", str(runs), "--seed", str(seed), "--exits", plan.as_posix(), "--title-wait", "5", *(extra or [])], 1800, "game")
    text = Path(r["log"]).read_text(encoding="utf-8", errors="replace")
    frames = r["report"].get("slow_frames", [])
    return {"frames": frames, "pages": r["report"].get("pages", {}), "runs": r["report"].get("runs", []),
            "hitches": r.get("hitches", []), "done": r["done"], "seconds": r["seconds"]}


def table(res: dict, tag: str) -> str:
    lines = [f"# 换页逐项计时（{tag}）", "", "## 每种页面", "", "| 页面 | 头一回最慢 | 之后换进来最慢 | 平均 | 帧数 |", "|---|---|---|---|---|"]
    for page, st in sorted(res["pages"].items()):
        lines.append(f"| {page} | {st['first_max']} ms | {st['switch_max']} ms | {st['avg']} ms | {st['frames']} |")
    # 慢帧拆开：每种页面头一回和之后各取最慢那帧
    lines += ["", "## 慢帧花在哪（每种页面最慢的几帧）", "", "| 页面 | 头一回 | 整帧 | 各段 | 其余 | 渲染 cpu / gpu |", "|---|---|---|---|---|---|"]
    by_page: dict = {}
    for f in res["frames"]:
        by_page.setdefault(f["page"], []).append(f)
    for page, fs in sorted(by_page.items()):
        for f in sorted(fs, key=lambda x: -x["ms"])[:3]:
            parts = f.get("parts", {})
            rest = round(f["ms"] - sum(parts.get(k, 0) for k in TOP), 1)
            shown = "、".join(f"{k} {v}" for k, v in sorted(parts.items(), key=lambda kv: -kv[1]) if v >= 1)
            lines.append(f"| {page} | {'是' if f.get('fresh') else '否'} | {f['ms']} ms | {shown or '—'} | {rest} | {f.get('render_cpu')} / {f.get('gpu')}，引擎 process {f.get('proc')} |")
    # 合计：所有慢帧里各段总共多少
    total: dict = {}
    for f in res["frames"]:
        for k, v in f.get("parts", {}).items():
            total[k] = total.get(k, 0) + v
        total["其余"] = total.get("其余", 0) + f["ms"] - sum(f.get("parts", {}).get(k, 0) for k in TOP)
    lines += ["", "## 所有慢帧里各段合计", "", "| 段 | 毫秒 |", "|---|---|"]
    for k, v in sorted(total.items(), key=lambda kv: -kv[1]):
        lines.append(f"| {k} | {round(v, 1)} |")
    return "\n".join(lines) + "\n"


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="F:/Git/LiWork/tmp-review/page_cost")
    p.add_argument("--runs", type=int, default=2)
    p.add_argument("--seed", type=int, default=31)
    p.add_argument("--tag", default="now")
    p.add_argument("--bot", default="greedy", help="smart 会进事件、挑木板（greedy 这个种子不进事件）")
    p.add_argument("--extra", default="", help="原样交给游戏的参数（空格分开），比如 --no-warm")
    a = p.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    res = measure(out, a.runs, a.seed, a.tag, (["--bot", "smart"] if a.bot == "smart" else []) + a.extra.split())
    (out / f"{a.tag}.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    md = table(res, a.tag)
    (out / f"{a.tag}.md").write_text(md, encoding="utf-8")
    print(md)
    return 0 if res["done"] else 1


if __name__ == "__main__":
    sys.exit(main())
