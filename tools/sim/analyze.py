"""把实验结果算成报告里的数，并和警戒线比。只读 bench 存下的结果，不打仗。"""
import math
from collections import Counter, defaultdict

from bench import POS_NAMES

# 警戒线。改它要在报告「警戒线」一节写理由。
LINES = {
    "边际": 8,              # 换白板差多少个百分点以内算合格（契约一第 3 节第 5 道）
    "位置": 1.5,            # 任何一种最合算的位置，不超过它按格数应占份额的几倍（00-decision B，统筹 12-26 定的口径）
    "通吃": 40,             # 一件物品出现在某天强阵容里的比例上限
    "联动": 20,             # 挨着的两件，超额联动的百分点上限
    "族倍数": 1.8,          # 某族在强阵容里占格 ÷ 在池子里占格，超过就是偏强（统筹 12-26 收到 1.8）
    "族倍数下": 0.6,        # 低于这个就是偏弱
    "有效打法": 6,          # 强阵容按主力两族分类，有效类数不少于
    "中位秒": (16, 24),
    "九成五秒": 34,
    "断过数": 40,           # 至少几成对局断过数
    "领先者输": (20, 40),
    "大件撑": 55,           # 终局压力里最大一件占比的中位上限
}


def item_margins(marg, ids):
    """{物品: (平均边际, {天: 边际}, 位置计数)}，边际单位是百分点。"""
    out = {}
    for item_id in ids:
        by_day = marg.get(item_id)
        if not by_day:
            continue
        days, pos = {}, Counter()
        for day, rows in by_day.items():
            days[int(day)] = 100 * sum(v for v, _ in rows) / len(rows)
            pos.update(p for _, p in rows)
        out[item_id] = (sum(days.values()) / len(days), days, pos)
    return out


def item_positions(pos_data, ids):
    """{物品: Counter(位置类)}，来自挪位置实验。"""
    out = {}
    for item_id in ids:
        rows = [p for day_rows in (pos_data.get(item_id) or {}).values() for p in day_rows]
        if rows:
            out[item_id] = Counter(rows)
    return out


POS_CELLS = (1, 2, 3, 2, 1)      # 九格架子上五类各占几格：乱放时应占的份额按这个折


def position_fair():
    return [100 * c / sum(POS_CELLS) for c in POS_CELLS]


def position_share(by_item):
    """每件取它最常见的最合算位置，全池各类占几成。"""
    count = Counter()
    for pos in by_item.values():
        if pos:
            count[pos.most_common(1)[0][0]] += 1
    n = sum(count.values()) or 1
    return {POS_NAMES[k]: round(100 * count[k] / n, 1) for k in range(len(POS_NAMES))}


def fam_cells(genes, catalog):
    """一套阵容各族占几格，桥件两族各算一半。"""
    got = Counter()
    for item_id, _ in genes:
        it = catalog.items[item_id]
        if it.get("fam2"):
            got[it["fam"]] += it["cells"] / 2
            got[it["fam2"]] += it["cells"] / 2
        else:
            got[it["fam"]] += it["cells"]
    return got


def fam_share(strong_by_day, catalog, ids):
    pool = Counter()
    for item_id in ids:
        pool.update(fam_cells([(item_id, 0)], catalog))
    total_pool = sum(pool.values())
    seen = Counter()
    for runs in strong_by_day.values():
        for run in runs:
            for g in run:
                seen.update(fam_cells(g, catalog))
    total = sum(seen.values()) or 1
    return {fam: (100 * seen[fam] / total, 100 * pool[fam] / total_pool) for fam in pool}


def build_label(genes, catalog):
    got = fam_cells(genes, catalog).most_common(2)
    return "+".join(sorted(f for f, _ in got))


def effective_builds(strong_by_day, catalog):
    """每套强阵容按占格最多的两族贴标签，有效类数 = 1 ÷ Σ占比²。"""
    labels, per_day = Counter(), {}
    for day, runs in strong_by_day.items():
        day_labels = Counter(build_label(g, catalog) for run in runs for g in run)
        labels.update(day_labels)
        per_day[day] = _inv_simpson(day_labels)
    return _inv_simpson(labels), per_day, labels


def _inv_simpson(counter):
    n = sum(counter.values())
    return round(1 / sum((v / n) ** 2 for v in counter.values()), 1) if n else 0


def item_presence(strong_by_day):
    """{天: Counter(物品 → 出现在几成强阵容)}"""
    out = {}
    for day, runs in strong_by_day.items():
        lineups = [g for run in runs for g in run]
        got = Counter()
        for g in lineups:
            got.update({i for i, _ in g})
        out[day] = {i: 100 * c / len(lineups) for i, c in got.items()} if lineups else {}
    return out


def effective_items(strong_by_day):
    seen = Counter()
    for runs in strong_by_day.values():
        for run in runs:
            for g in run:
                seen.update({i for i, _ in g})
    return _inv_simpson(seen), len(seen)


def synergy_top(rows, n=12):
    merged = defaultdict(list)
    for r in rows:
        merged[tuple(sorted((r["a"], r["b"])))].append(r["extra"])
    avg = {k: 100 * sum(v) / len(v) for k, v in merged.items()}
    return sorted(avg.items(), key=lambda kv: -kv[1])[:n]


def entropy_bits(counter):
    n = sum(counter.values())
    return -sum(v / n * math.log2(v / n) for v in counter.values() if v)
