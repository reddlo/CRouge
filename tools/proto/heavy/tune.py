"""批量校准：只改 items.json 里每件的 tune 系数，别的一个字不动（总纲第 8 节）。

两把尺子轮着用：
  margin  放进贪心阵容最合适的位置，和同大小白板件比，差出 2 到 4 个百分点以内算合格。
          能把「放哪儿都弱」的抬起来，但看不出专门配起来有多凶。
  evolve  演化几轮，看谁在强阵容里老出现，压它。专门治「专门配起来太凶」。
靠别的事引动的物品（不接雨）系数封顶 110：随手放当然弱，抬上去就会在专门的阵容里炸开。
"""
import json
import re
from collections import Counter

from . import lineups as L
from .experiments import exp_margin
from .lab import Lab, evolve
from .rules import DATA

ITEMS = DATA / "items.json"
LOW, TOP, TOP_REACT = 45, 170, 110
AIM = 0.03                    # 物品比白板件好这么多才值得买
DAYS = (3, 5, 7)


def _clamp(item, value):
    top = TOP_REACT if item.get("rain") == "none" else TOP
    return int(max(LOW, min(top, round(value))))


def _set_tune(line, value):
    """改一行物品数据里最前面那个 tune；★ 里的那个是另一回事，不碰。"""
    head, sep, star = line.partition('"star":')
    if re.search(r'"tune":\d+', head):
        head = re.sub(r'"tune":\d+', f'"tune":{value}', head)
    else:
        head = head.replace('"abil":', f'"tune":{value},"abil":', 1)
    return head + sep + star


def write(changes):
    lines = ITEMS.read_text(encoding="utf-8").split("\n")
    out = []
    for line in lines:
        found = re.match(r'\{"id":"(\w+)"', line)
        out.append(_set_tune(line, changes[found.group(1)]) if found and found.group(1) in changes else line)
    text = "\n".join(out)
    json.loads(text)                        # 改坏了就在写盘之前炸
    ITEMS.write_text(text, encoding="utf-8", newline="\n")


def by_margin(days):
    changes = {}
    margins = exp_margin(days)
    items = {it["id"]: it for it in json.loads(ITEMS.read_text(encoding="utf-8"))}
    for item_id, value in margins.items():
        off = value - AIM
        if abs(off) <= 0.02:
            continue
        step = max(-14, min(14, -off * 120))
        old = items[item_id].get("tune", 100)
        new = _clamp(items[item_id], old * (100 + step) / 100)
        if new != old:
            changes[item_id] = new
    return changes


def by_evolution(days, seed=0, runs=4):
    seen, changes = Counter(), {}
    with Lab() as lab:
        ids = L.pool_ids(lab.catalog)
        for day in days:
            strong = [g for s in range(runs)
                      for g in evolve(lab, day, seed=seed * 100 + s, pop=40, gens=14, foes=16)[:8]]
            for item_id in ids:
                seen[item_id] += sum(any(i == item_id for i, _ in g) for g in strong) / len(strong) / len(days)
        for item_id in ids:
            rate, item = seen[item_id], lab.catalog.items[item_id]
            step = -14 if rate > 0.42 else -9 if rate > 0.28 else -5 if rate > 0.2 else (4 if rate == 0 else 0)
            old = item.get("tune", 100)
            new = _clamp(item, old * (100 + step) / 100)
            if new != old:
                changes[item_id] = new
        print("  老出现的：", " ".join(f"{lab.catalog.items[i]['name']}{100 * r:.0f}%" for i, r in seen.most_common(10)))
        total = sum(seen.values())
        print("  从没出现：", sum(seen[i] == 0 for i in ids), "件；有效件数",
              round(1 / sum((r / total) ** 2 for r in seen.values()), 1))
    return changes


def tune(how, rounds=1, seed=0, days=None):
    days = days or DAYS
    for k in range(rounds):
        changes = by_margin(days) if how == "margin" else by_evolution(days, seed + k)
        write(changes)
        print(f"第 {k + 1} 轮 {how}：改了 {len(changes)} 件", flush=True)
