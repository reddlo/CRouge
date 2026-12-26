"""量「沉档大肚坛套一件高档小件」比不套多赢几个点（细则第 17 节）。

py -3 -m heavy.exp_nested [--room 75] [--bases 12] [--inners 16]
阵容：第 8 天随机货，梢段挂一只沉档大肚坛；套一件沉档的一二格小件，和什么都不套的同一架比。
对手：第 8 天的演化强阵容 + 40 套随机，左右各打一次。平算半场。
"""
import argparse
import json
import random
from multiprocessing import Pool

from . import lineups as L
from .engine import run_battle
from .lab import ctx
from .rules import PROTO

DAY = 8


def _host(genes, catalog):
    """把一套货的最外三格换成沉档大肚坛。"""
    cells, out = 0, []
    for g in genes:
        size = 1 if g is None else catalog.items[g[0]]["cells"]
        if cells + size > 6:
            break
        out.append(g)
        cells += size
    out += [None] * (6 - cells)
    return out + [("dadutan", 3)]


def _foes(catalog, rules):
    evo = json.loads((PROTO / "evolved.json").read_text(encoding="utf8"))[str(DAY)]
    foes = [L.to_side([tuple(g) if g else None for g in genes], DAY, rules, catalog) for rnd in evo for genes in rnd]
    rng = random.Random(8007)
    ids = L.pool_ids(catalog)
    foes += [L.to_side(L.random_genes(rng, DAY, catalog, ids, rules), DAY, rules, catalog) for _ in range(40)]
    return foes


def _score(job):
    side, room = job
    rules, catalog = ctx()
    rules = rules.but(nested_room_pct=room)
    line = rules.water_line[DAY - 1]
    total = 0.0
    for foe in _foes(catalog, rules):
        for left in (True, False):
            a, b = (side, foe) if left else (foe, side)
            w = run_battle(a, b, line, catalog, rules).winner
            mine = 0 if left else 1
            total += 1 if w == mine else (0.5 if w == -1 else 0)
    return total


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--room", type=int, default=None)
    parser.add_argument("--bases", type=int, default=12)
    parser.add_argument("--inners", type=int, default=16)
    args = parser.parse_args()
    rules, catalog = ctx()
    room = args.room if args.room is not None else rules.nested_room_pct
    rng = random.Random(17)
    ids = L.pool_ids(catalog)
    small = sorted(i for i in ids if catalog.items[i]["cells"] <= 2 and i != "dadutan")
    inners = rng.sample(small, min(args.inners, len(small)))
    jobs, keys = [], []
    for k in range(args.bases):
        genes = _host(L.random_genes(rng, DAY, catalog, ids, rules), catalog)
        side = L.to_side(genes, DAY, rules, catalog)
        for inner in [None] + inners:
            items = [dict(p) for p in side["items"]]
            if inner:
                items[-1]["inner"] = {"id": inner, "tier": 3}
            jobs.append(({**side, "items": items}, room))
            keys.append((k, inner))
    n_games = 2 * len(_foes(catalog, rules))
    with Pool(6) as pool:
        scores = pool.map(_score, jobs, chunksize=1)
    by = {}
    for (k, inner), s in zip(keys, scores):
        by.setdefault(inner, []).append(100 * s / n_games)
    base = sum(by[None]) / len(by[None])
    gains = sorted(((sum(v) / len(v) - base, i) for i, v in by.items() if i), reverse=True)
    avg = sum(g for g, _ in gains) / len(gains)
    top = sum(g for g, _ in gains[:5]) / 5
    print(f"容 {room}%：不套 {base:.1f}%；套一件沉档小件平均多赢 {avg:+.1f} 个点，最好的五件平均 {top:+.1f}")
    print("  " + "  ".join(f"{catalog.items[i]['name']}{g:+.1f}" for g, i in gains))


if __name__ == "__main__":
    main()
