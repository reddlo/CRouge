"""第 3 到第 6 晚的预制住户：每套带一手动玩家架子或板的招，而且真的逼人换摆法（12-playtest1 第一节）。

  py -3 -X utf8 tools/sim/tricks.py make --days 3,4,5,6     生成 → data/foes/d<天>.json（整天覆盖）
  py -3 -X utf8 tools/sim/tricks.py audit                   量 data/foes 里第 3–6 晚每套的换摆法收益和强度

三把尺子：
  招        阵容里至少一件，编译后带冲着对面的动作（见 ATTACK）。战前那句话从这件写。
  换摆法    「会摆的玩家替身」：当天贪心阵容 12 套（满格满份额），先对一组普通对手试 24 种摆法挑出惯用摆法；
            再对这套住户试同样 24 种摆法。收益 = 最好那种的胜率 − 惯用摆法的胜率。要 ≥ GAIN_LINE。
            对照：把住户里带招的件换成同大小同档白板（去招的孪生），同样量一遍。
            招的贡献 = 收益 − 孪生的收益，要 ≥ TRICK_LINE，说明逼人换摆法的是这一手招，不是强度。
  强度      住户对「为它重摆过」的替身的胜率。弱 15–28%、中 28–42%、强 42–60%。
住户摆满当天格数（会摆的玩家也是满格），份额不受 economy.json 的 foe_fill_pct、foe_tier_pct 管：按档给 tier_points 的 95%、105%、115%，记在 pts_pct。
"""
import argparse
import json
import random
import sys

import boot  # noqa: F401
import bench as B
from foes import FOES_DIR, cost, fill, write_day, position_word, theme_pool, mutate
from foes_text import RESIDENTS
from heavy import lineups as L
from heavy.lab import ctx, job_score

DAYS = (3, 4, 5, 6)
PER_DAY = 15
GAIN_LINE = 0.15
TRICK_LINE = 0.08
PERMS = 24
PLAYERS = 12
BANDS = {"弱": (0.15, 0.28), "中": (0.28, 0.42), "强": (0.42, 0.60)}
PTS = {"弱": 95, "中": 105, "强": 115}
BAND_CYCLE = ("弱", "中", "强", "中", "弱", "强", "中", "强", "弱", "中", "强", "中", "弱", "强", "中")
ROTATION = ("晒两天", "一肚子", "响得很", "隔代", "撑着", "拿着呢", "沾光", "漏网", "别晃",
            "两片", "挨个儿", "先押着", "过堂", "没拆", "掂掂", "一堆", "倒倒", "浅浅")

OPP_WHO = {"front", "opp_fast1", "opp_fast2", "opp_fast3", "opp_full", "opp_outer"}
ATTACK = {   # 动作 → (怎么算冲着对面, 战前那句话里的说法)
    "push": ("pile", "把你的块推开"), "knock": ("pile", "敲掉你的块"), "crack": ("pile", "把你的块敲裂"),
    "swallow": ("pile", "吞掉你的块"), "turn": ("pile", "把你的块换了形"),
    "goo": ("who", "糊住你的件"), "lid": ("who", "盖住你的件"), "weaken": ("who", "削你的件"),
    "cut": ("any", "断你的声"), "rush": ("any", "抢在你前头数声"), "arm_down": ("any", "让你少算一臂"),
    "tide": ("any", "动水面"),
}


# ---------- 招 ----------

def attack_of(item_id, tier, catalog):
    """这件在这一档的招：[(动作, 说法)]，没有就空。"""
    comp = catalog.get(item_id, tier)
    out = []
    for ab in comp.abils:
        for act in ab.acts:
            kind = act["a"]
            if kind not in ATTACK:
                continue
            how, word = ATTACK[kind]
            pile = act.get("pile")
            side = pile.get("side") if isinstance(pile, dict) else pile
            if how == "any" or (how == "pile" and side == "opp") or (how == "who" and act.get("who") in OPP_WHO):
                out.append((kind, word))
    return out


def attack_items(ids, catalog):
    return [i for i in ids if any(attack_of(i, t, catalog) for t in range(4))]


# ---------- 会摆的玩家替身 ----------

def perms_of(genes, seed):
    rng = random.Random(seed)
    out = [list(genes)]
    for _ in range(PERMS - 1):
        g = list(genes)
        rng.shuffle(g)
        out.append(g)
    return out


def job_arrange(job):
    """(替身的各种摆法, 对手们, 天) → 每种摆法的平均胜率。"""
    perms, foes, day = job
    return [job_score((p, foes, day)) for p in perms]


def players(lab, day):
    """[(各种摆法, 惯用摆法的序号)]。惯用摆法 = 对一组普通对手最好的那种。"""
    from foes import player_panel
    base = B.greedy(lab, day, 24, seed=day * 100)[:PLAYERS]
    plain = player_panel(lab, day)
    perms = [perms_of(g, f"{day}-{k}") for k, g in enumerate(base)]
    got = lab.map(job_arrange, [(p, plain, day) for p in perms], 1)
    return [(p, max(range(len(s)), key=lambda j: s[j])) for p, s in zip(perms, got)]


def job_measure(job):
    """(住户, 替身们, 天) → (惯用摆法平均胜率, 重摆以后平均胜率)，都是替身的胜率。"""
    foe, people, day = job
    habit, adapt = [], []
    for perms, h in people:
        scores = [job_score((p, [foe], day)) for p in perms]
        habit.append(scores[h])
        adapt.append(max(scores))
    return sum(habit) / len(habit), sum(adapt) / len(adapt)


def twin_of(foe, catalog):
    """去招的孪生：带招的件换成同大小同档白板。"""
    return [(f"blank{catalog.items[i]['cells']}", t) if attack_of(i, t, catalog) else (i, t) for i, t in foe]


def job_measure2(job):
    """(住户, 替身们, 天) → (收益, 孪生收益, 重摆后替身胜率, 惯用摆法替身胜率)。"""
    foe, people, day = job
    _, catalog = ctx()
    habit, adapt = job_measure((foe, people, day))
    th, ta = job_measure((twin_of(foe, catalog), people, day))
    return adapt - habit, ta - th, adapt, habit


def job_habit(job):
    """进化时用的便宜分数：住户对各替身惯用摆法的胜率。"""
    foe, people, day = job
    return sum(1 - job_score((perms[h], [foe], day)) for perms, h in people) / len(people)


# ---------- 造住户 ----------

def foe_spec(day, band, catalog, rules):
    pts = L.tier_points(day, rules) * PTS[band] // 100
    return day, rules.cells_by_day[day - 1], catalog, rules, pts


def tiers_pts(rng, ids, catalog, pts):
    step = (100, 180, 324, 583)
    tiers = [0] * len(ids)
    used = sum(catalog.items[i]["cells"] * step[0] for i in ids)
    while True:
        opts = [k for k, t in enumerate(tiers) if t < 3 and used + catalog.items[ids[k]]["cells"] * (step[t + 1] - step[t]) <= pts]
        if not opts:
            return list(zip(ids, tiers))
        k = rng.choice(opts)
        used += catalog.items[ids[k]]["cells"] * (step[tiers[k] + 1] - step[tiers[k]])
        tiers[k] += 1


def build(rng, seq, pool, spec):
    day, cells, catalog, rules, pts = spec
    return tiers_pts(rng, fill(rng, seq, pool, cells, catalog), catalog, pts)


def evolve_one(lab, spec, pool, anchor, people, seed, pop=20, gens=8):
    day, catalog = spec[0], spec[2]
    rng = random.Random(seed)
    group = [build(rng, [anchor], pool, spec) for _ in range(pop)]
    seen = {}
    for _ in range(gens):
        fresh = [g for g in group if tuple(g) not in seen]
        for g, s in zip(fresh, lab.map(job_habit, [(g, people, day) for g in fresh], 1)):
            seen[tuple(g)] = s
        ranked = sorted(group, key=lambda g: -seen[tuple(g)])
        keep = ranked[:pop // 3]
        group = keep
        while len(group) < pop:
            seq = [i for i, _ in rng.choice(keep)]
            k = rng.randrange(len(seq))
            if seq[k] != anchor:
                seq[k] = rng.choice(pool)
            if rng.random() < 0.5 and len(seq) > 1:
                a, b = rng.sample(range(len(seq)), 2)
                seq[a], seq[b] = seq[b], seq[a]
            group.append(build(rng, seq, pool, spec))
    has_trick = [(s, list(g)) for g, s in seen.items() if any(attack_of(i, t, catalog) for i, t in g)]
    return sorted(has_trick, key=lambda x: -x[0])


def choose(lab, cands, people, day, band, top=8):
    """从候选里挑：先要换摆法收益够，再要强度落在档里。"""
    picks = [g for _, g in cands[:top]]
    got = lab.map(job_measure2, [(g, people, day) for g in picks], 1)
    lo, hi = BANDS[band]
    rows = []
    for g, (gain, twin, adapt, habit) in zip(picks, got):
        win, trick = 1 - adapt, gain - twin
        score = (gain >= GAIN_LINE) * 2 + (trick >= TRICK_LINE) * 2 + (lo <= win < hi) - abs(win - (lo + hi) / 2) + trick
        rows.append((score, g, gain, win, 1 - habit, twin))
    return max(rows, key=lambda r: r[0])


def record(lab, day, k, who, fam, band, genes, gain, win, habit_win, panel, pts_pct):
    from foes import autopsy, idea_text
    catalog = lab.catalog
    _, drops = autopsy(lab, genes, panel, day)
    tricky = [j for j, (i, t) in enumerate(genes) if attack_of(i, t, catalog)]
    a = max(tricky, key=lambda j: drops[j])
    order = sorted(range(len(genes)), key=lambda j: -drops[j])
    b = next((j for j in order if genes[j][0] != genes[a][0]), a)
    it = catalog.items[genes[a][0]]
    word = attack_of(*genes[a], catalog)[0][1]
    pos = position_word(genes, a, catalog)
    an, bn = it["name"], catalog.items[genes[b][0]]["name"]
    lines = RESIDENTS[who]["lines"]
    return {"id": f"d{day}-{k + 1:02d}", "day": day, "who": who, "band": band, "hint": fam,
            "trick": f"{an}会{word}：{it['text']}", "idea": idea_text(catalog, genes, a, b, pos),
            "line": lines[(k // 2 + k) % len(lines)].format(a=an, b=bn, pos=pos),
            "key": [genes[a][0], genes[b][0]], "win": round(100 * win), "win_habit": round(100 * habit_win),
            "gain": round(100 * gain), "pts_pct": pts_pct,
            "items": [{"id": i, "tier": t} for i, t in genes]}


def residents_of(day):
    start = (day - 1) * 7
    eight = [ROTATION[(start + k) % len(ROTATION)] for k in range(8)]
    return [w for w in eight for _ in range(2)][:PER_DAY]


def make_day(lab, day, used, log=print):
    from foes import player_panel
    catalog, rules = lab.catalog, lab.rules
    ids = L.pool_ids(catalog)
    armed = attack_items(ids, catalog)
    people = players(lab, day)
    panel = player_panel(lab, day)
    out = []
    for k, who in enumerate(residents_of(day)):
        fams = RESIDENTS[who]["fams"]
        fam = fams[k % len(fams)]
        pool = theme_pool(fams, ids, catalog)
        own = [i for i in armed if i in pool] or armed
        rng = random.Random(f"t{day}-{k}")
        anchor = rng.choice([i for i in own if i not in used] or own)
        used.add(anchor)
        band = BAND_CYCLE[k]
        spec = foe_spec(day, band, catalog, rules)
        mix = list(dict.fromkeys(pool + armed))
        cands = evolve_one(lab, spec, mix, anchor, people, seed=f"t{day}-{k}")
        _, genes, gain, win, habit_win, twin = choose(lab, cands, people, day, band)
        real = next((b for b, (lo, hi) in BANDS.items() if lo <= win < hi), "弱" if win < 0.15 else "强")
        row = record(lab, day, k, who, fam, real, genes, gain, win, habit_win, panel, PTS[band])
        row["gain_twin"] = round(100 * twin)
        out.append(row)
        log(f"  d{day}-{k + 1:02d} {who} 想要{band}→{real} 胜率 {100 * win:.0f}% 收益 {100 * gain:+.0f} 孪生 {100 * twin:+.0f} {L.describe(genes, catalog)}")
    return out


def audit(lab, days):
    rows = []
    for day in days:
        people = players(lab, day)
        foes = json.loads((FOES_DIR / f"d{day}.json").read_text(encoding="utf-8"))
        got = lab.map(job_measure2, [([(u["id"], u["tier"]) for u in r["items"]], people, day) for r in foes], 1)
        for r, (gain, twin, adapt, habit) in zip(foes, got):
            armed = any(attack_of(u["id"], u["tier"], lab.catalog) for u in r["items"])
            rows.append((r["id"], r["who"], armed, round(100 * gain), round(100 * twin), round(100 * (1 - adapt))))
    return rows


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("cmd", choices=("make", "audit"))
    parser.add_argument("--days", default="3,4,5,6")
    parser.add_argument("--procs", type=int, default=8)
    args = parser.parse_args()
    days = [int(x) for x in args.days.split(",")]
    with B.open_lab(args.procs) as lab:
        if args.cmd == "audit":
            rows = audit(lab, days)
            for r in rows:
                print(*r)
            bad = [r for r in rows if not r[2] or r[3] < 100 * GAIN_LINE or r[3] - r[4] < 100 * TRICK_LINE]
            print(f"{len(rows)} 套，没招或换摆法收益不够的 {len(bad)} 套")
            return 1 if bad else 0
        used = set()
        for day in days:
            write_day(day, make_day(lab, day, used))
            print(f"第 {day} 天写好了", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
