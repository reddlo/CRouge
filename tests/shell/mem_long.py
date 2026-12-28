"""内存长跑：一个进程连打很多局（默认 200 局，约两小时），每局收场记一次内存，看会不会一直涨。
    py -3 -X utf8 tests/shell/mem_long.py [--runs 200] [--out DIR]
独立桌面、低优先级、--data 临时目录。结果 <out>/mem_long.json、mem_long.md（每局内存、前后对比、每 20 局的涨幅）。"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import longplay  # noqa: E402


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--runs", type=int, default=200)
    p.add_argument("--out", default="F:/Git/LiWork/tmp-review/mem_long")
    p.add_argument("--root", default="", help="换一份工作树量（比改前）")
    a = p.parse_args()
    out = Path(a.out)
    shutil.rmtree(out, ignore_errors=True)
    data = out / "data"
    data.mkdir(parents=True)
    plan = out / "exits.json"
    plan.write_text(json.dumps({"todo": [], "done": {}}), encoding="utf-8")
    r = longplay.launch(out, data, ["--runs", str(a.runs), "--seed", "41", "--exits", plan.as_posix(), "--lean-probe"], 4 * 3600, "game")
    runs = r["report"].get("runs", [])
    (out / "mem_long.json").write_text(json.dumps({"runs": runs, "done": r["done"], "seconds": r["seconds"],
                                                    "peak_ws_mib": r["info"].get("peak_mib")}, ensure_ascii=False, indent=1), encoding="utf-8")
    lines = ["# 内存长跑", "", f"打了 {len(runs)} 局，用时 {r['seconds']} 秒，进程工作集峰值 {r['info'].get('peak_mib')} MiB", "",
             "| 局 | 内存 MiB | 显存 MiB | 用时 秒 |", "|---|---|---|---|"]
    for x in runs:
        if x["run"] <= 3 or x["run"] % 20 == 0 or x is runs[-1]:
            lines.append(f"| {x['run']} | {x['static_mib']} | {x['video_mib']} | {x['secs']} |")
    (out / "mem_long.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 0 if r["done"] else 1


if __name__ == "__main__":
    sys.exit(main())
