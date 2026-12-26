"""把检查和实验结果写成一份中文报告（docs/reports/）。只读结果，不打仗。"""
import datetime
from collections import Counter

import analyze as A
from bench import load, strong_of

TIERS = "薄厚实沉"


def _name(catalog, item_id):
    it = catalog.items.get(item_id)
    return it["name"] if it else item_id


def _flag(bad):
    return "**超线**" if bad else "在线内"


def gate_section(findings, summary):
    out = ["## 一、入库检查", ""]
    out.append(f"共 {summary['件数']} 件；错 {findings.count('错')} 条，提醒 {findings.count('提醒')} 条，"
               f"待收编 {summary['待收编件数']} 件。")
    out.append("")
    out.append("主动作占比：" + "、".join(f"{k} {v}%" for k, v in sorted(summary["主动作"].items(), key=lambda kv: -kv[1])))
    out.append("")
    out.append("各族件数：" + "、".join(f"{k} {v}" for k, v in summary["族"].items()))
    out.append("")
    errs = [r for r in findings.rows if r[0] == "错"]
    if errs:
        out += ["### 必须改的", "", "| 闸 | 位置 | 问题 |", "|---|---|---|"]
        out += [f"| {g} | {w} | {t} |" for _, g, w, t in errs]
        out.append("")
    warns = [r for r in findings.rows if r[0] == "提醒"]
    if warns:
        kinds = {}
        for _, g, w, t in warns:
            kinds.setdefault(t.split("（")[0].split("，")[0].split("：")[0][:18], []).append(w.split(" ")[-1])
        out += ["### 提醒（同类合并）", "", "| 问题 | 件数 | 例子 |", "|---|---|---|"]
        for t, ws in sorted(kinds.items(), key=lambda kv: -len(kv[1])):
            out.append(f"| {t} | {len(ws)} | {'、'.join(ws[:6])}{' …' if len(ws) > 6 else ''} |")
        out.append("")
    return out


def margin_section(catalog, margins):
    line = A.LINES["边际"]
    rows = sorted(margins.items(), key=lambda kv: -kv[1][0])
    high = [r for r in rows if r[1][0] > line]
    low = [r for r in rows if r[1][0] < -line]
    out = ["## 二、边际胜率（换成同大小同档白板件）", ""]
    out.append(f"量了 {len(rows)} 件。警戒线 ±{line} 个百分点：偏强 {len(high)} 件，偏弱 {len(low)} 件，"
               f"线内 {len(rows) - len(high) - len(low)} 件。")
    out.append("")

    def table(title, part):
        if not part:
            return []
        t = [f"### {title}", "", "| 物品 | 族 | 格 | 平均 | 各天 | 最合算的位置 |", "|---|---|---|---|---|---|"]
        for item_id, (avg, days, pos) in part:
            it = catalog.items[item_id]
            d = " ".join(f"{k}天{v:+.0f}" for k, v in sorted(days.items()))
            p = A.POS_NAMES[pos.most_common(1)[0][0]] if pos else ""
            t.append(f"| {it['name']} | {it['fam']}{'×' + it['fam2'] if it.get('fam2') else ''} | {it['cells']} | "
                     f"{avg:+.1f} | {d} | {p} |")
        return t + [""]
    out += table("偏强", high)
    out += table("偏弱", low)
    by_fam = {}
    for item_id, (avg, _, _) in margins.items():
        by_fam.setdefault(catalog.items[item_id]["fam"], []).append(avg)
    out += ["### 各族平均边际", "", "| 族 | 件数 | 平均 | 超线件数 |", "|---|---|---|---|"]
    for fam, vals in sorted(by_fam.items(), key=lambda kv: -sum(kv[1]) / len(kv[1])):
        out.append(f"| {fam} | {len(vals)} | {sum(vals) / len(vals):+.1f} | {sum(abs(v) > line for v in vals)} |")
    return out + [""]


def position_section(catalog, by_item):
    share = A.position_share(by_item)
    fair = A.position_fair()
    ratio = [share[n] / f for n, f in zip(share, fair)]
    worst = max(ratio)
    out = ["## 三、最合算的位置", "",
           "同一套贪心底子里，把这件依次挪到每个位置，胜率最高的那一类就是它最合算的位置（并列随机挑）；"
           "每件在 12 套底子里取最常见的一类。五类不等宽，乱放时应占 11/22/33/22/11%。"
           f"警戒线：任何一类不超过应占份额的 {A.LINES['位置']} 倍。现在最高 {worst:.2f} 倍，{_flag(worst > A.LINES['位置'])}。", "",
           "| | " + " | ".join(share) + " |", "|---|" + "---|" * len(share),
           "| 占全池 | " + " | ".join(f"{v}%" for v in share.values()) + " |",
           "| 应占 | " + " | ".join(f"{f:.0f}%" for f in fair) + " |",
           "| 倍数 | " + " | ".join(f"**{r:.2f}**" if r > A.LINES['位置'] else f"{r:.2f}" for r in ratio) + " |", ""]
    by_fam = {}
    for item_id, pos in by_item.items():
        by_fam.setdefault(catalog.items[item_id]["fam"], Counter()).update(pos)
    out += ["各族物品最合算的位置（次数）：", "", "| 族 | " + " | ".join(A.POS_NAMES) + " |",
            "|---|" + "---|" * len(A.POS_NAMES)]
    for fam, c in sorted(by_fam.items()):
        out.append(f"| {fam} | " + " | ".join(str(c[k]) for k in range(len(A.POS_NAMES))) + " |")
    return out + [""]


def strong_section(catalog, strong_by_day, scored, ids):
    out = ["## 四、演化强阵容", ""]
    for day, rows in sorted(scored.items()):
        out.append(f"### 第 {day} 天")
        out.append("")
        out.append("| 胜率 | 阵容（从里到外） | 换白板掉得最多的 |")
        out.append("|---|---|---|")
        for r in rows:
            genes = r["genes"]
            desc = "｜".join(f"{_name(catalog, i)}{TIERS[t]}" for i, t in genes)
            k = max(range(len(genes)), key=lambda j: r["drops"][j])
            out.append(f"| {100 * r['win']:.0f}% | {desc} | {_name(catalog, genes[k][0])} {100 * r['drops'][k]:+.0f} |")
        out.append("")
    presence = A.item_presence(strong_by_day)
    line = A.LINES["通吃"]
    out += ["### 老出现的物品", "", f"警戒线：一件物品在某天强阵容里出现超过 {line}%。", ""]
    for day, got in sorted(presence.items()):
        top = sorted(got.items(), key=lambda kv: -kv[1])[:6]
        flags = [f"**{_name(catalog, i)} {v:.0f}%**" if v > line else f"{_name(catalog, i)} {v:.0f}%" for i, v in top]
        out.append(f"- 第 {day} 天：" + "、".join(flags))
    eff, seen = A.effective_items(strong_by_day)
    out += ["", f"强阵容里一共出现过 {seen} 件（池子 {len(ids)} 件），有效件数 {eff}。", ""]
    return out


def fam_section(catalog, strong_by_day, ids):
    share = A.fam_share(strong_by_day, catalog, ids)
    eff, per_day, labels = A.effective_builds(strong_by_day, catalog)
    out = ["## 五、各族占比和有效打法数", "",
           f"强阵容里各族占格的比例，和池子里的比例对照（桥件两族各算一半）。警戒线：倍数超过 {A.LINES['族倍数']} 或低于 {A.LINES['族倍数下']}。", "",
           "| 族 | 强阵容占格 | 池子占格 | 倍数 |", "|---|---|---|---|"]
    for fam, (got, pool) in sorted(share.items(), key=lambda kv: -kv[1][0] / max(kv[1][1], 0.1)):
        ratio = got / pool if pool else 0
        mark = f"**{ratio:.2f}**" if not A.LINES["族倍数下"] <= ratio <= A.LINES["族倍数"] else f"{ratio:.2f}"
        out.append(f"| {fam} | {got:.1f}% | {pool:.1f}% | {mark} |")
    out += ["", f"每套强阵容按占格最多的两族贴标签。有效打法数（1 ÷ Σ占比²）全部合起来 **{eff}**，"
                f"警戒线不少于 {A.LINES['有效打法']}，{_flag(eff < A.LINES['有效打法'])}。"
                "各天：" + "、".join(f"第{d}天 {v}" for d, v in sorted(per_day.items())), "",
            "最常见的标签：" + "、".join(f"{k} {v}" for k, v in labels.most_common(10)), ""]
    return out


def synergy_section(catalog, syn_by_day):
    line = A.LINES["联动"]
    out = ["## 六、超额联动", "",
           "强阵容里挨着的两件：两件一起的好处，减去各自单独换白板时的好处。正得多说明捆在一起超额。"
           f"警戒线 +{line} 个百分点。", "", "| 天 | 两件 | 超额 |", "|---|---|---|"]
    for day, rows in sorted(syn_by_day.items()):
        for (a, b), v in A.synergy_top(rows, 5):
            mark = f"**{v:+.0f}**" if v > line else f"{v:+.0f}"
            out.append(f"| {day} | {_name(catalog, a)}＋{_name(catalog, b)} | {mark} |")
    return out + [""]


def days_section(table, carry_by_day):
    lo, hi = A.LINES["中位秒"]
    lead_lo, lead_hi = A.LINES["领先者输"]
    out = ["## 七、时长、断数、领先者输", "",
           f"警戒线：中位 {lo}–{hi} 秒，九成五不超过 {A.LINES['九成五秒']} 秒，断过数的对局不少于 {A.LINES['断过数']}%，"
           f"第 8–12 秒领先的一方最后输 {lead_lo}%–{lead_hi}%。", "",
           "| 天 | 对手 | 中位秒 | 九成五秒 | 超34秒 | 断过数 | 断在二声 | 领先者输 | 雨停 | 超线 |",
           "|---|---|---|---|---|---|---|---|---|---|"]
    for key, r in sorted(table.items(), key=lambda kv: (int(kv[0].split("|")[0]), kv[0])):
        day, who = key.split("|")
        bad = []
        if not lo <= r["中位秒"] <= hi:
            bad.append("中位")
        if r["p95秒"] > A.LINES["九成五秒"]:
            bad.append("九成五")
        if r["断过数%"] < A.LINES["断过数"]:
            bad.append("断数")
        if not lead_lo <= r["领先者输%"] <= lead_hi:
            bad.append("领先者")
        out.append(f"| {day} | {who} | {r['中位秒']} | {r['p95秒']} | {r['超34秒%']}% | {r['断过数%']}% | "
                   f"{r['断在二声%']}% | {r['领先者输%']}% | {r['雨停%']}% | {'、'.join(bad) or '—'} |")
    if carry_by_day:
        out += ["", f"强阵容终局压力里最大的一件占多少（警戒线中位 {A.LINES['大件撑']}%）：", ""]
        for day, c in sorted(carry_by_day.items()):
            if c:
                out.append(f"- 第 {day} 天：中位 {100 * c['中位']:.0f}%，九成 {100 * c['九成']:.0f}%；"
                           f"最贵的一件挂在 {c['最贵的挂在']}")
    return out + [""]


def write(path, catalog, ids, gate, header_notes, days):
    findings, summary = gate
    marg = load("marginal") or {}
    margins = A.item_margins(marg, ids)
    strong = {d: strong_of(d, catalog) for d in days}
    strong = {d: r for d, r in strong.items() if r}
    scored = {int(k): v for k, v in (load("strong_scores") or {}).items() if int(k) in strong}
    syn = {int(k): v for k, v in (load("synergy") or {}).items() if int(k) in strong}
    table = load("days") or {}
    carry_by_day = {int(k): v for k, v in (load("carry") or {}).items()}
    lines = [f"# 模拟台报告 {datetime.date.today().isoformat()}", ""] + header_notes + [""]
    lines += gate_section(findings, summary)
    if margins:
        lines += margin_section(catalog, margins)
    by_pos = A.item_positions(load("positions") or {}, ids)
    if by_pos:
        lines += position_section(catalog, by_pos)
    if strong:
        lines += strong_section(catalog, strong, scored, ids) + fam_section(catalog, strong, ids)
    if syn:
        lines += synergy_section(catalog, syn)
    if table:
        lines += days_section(table, carry_by_day)
    lines += ["## 警戒线", "", "| 项 | 线 |", "|---|---|"] + [f"| {k} | {v} |" for k, v in A.LINES.items()] + [""]
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    return path
