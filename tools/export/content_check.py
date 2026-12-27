"""出包前的内容关卡：物品表本身、各处对物品等编号的引用、旧编号对照表。只读，不改任何文件。

    py -3 tools/export/content_check.py [--root 仓库目录] [--json 结果.json]

每一关回 {"name","ok","n","errors":[…],"warnings":[…]}；任何一关有 errors 退出码 1。
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from collections import defaultdict
from pathlib import Path


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def gate(name: str, n: int, errors: list, warnings: list | None = None) -> dict:
    return {"name": name, "ok": not errors, "n": n, "errors": errors, "warnings": warnings or []}


def only_art(root: Path) -> bool:
    text = (root / "project.godot").read_text(encoding="utf-8")
    m = re.search(r"\[heavyend\][^\[]*?only_art\s*=\s*true", text, re.S)
    return bool(m)


def read_items(root: Path) -> tuple[list, dict]:
    rows = []
    for f in sorted((root / "data/items").glob("*.json")):
        for k, e in enumerate(load(f)):
            rows.append((f.name, k + 1, e))
    table = {}
    for _, _, e in rows:
        table[e["id"]] = e  # 和 RunData 一样后读的盖先读的
    return rows, table


def check_items(root: Path, rows: list, table: dict) -> list:
    out = []
    by_id, by_name = defaultdict(list), defaultdict(list)
    for f, k, e in rows:
        by_id[e["id"]].append(f"{f} 第 {k} 条")
        by_name[e.get("name", "")].append(f"{f} 第 {k} 条（{e['id']}）")
    errs = [f"编号 {i} 重复：{'、'.join(w)}" for i, w in by_id.items() if len(w) > 1]
    errs += [f"名字「{n}」重复：{'、'.join(w)}" for n, w in by_name.items() if len(w) > 1]
    if len(rows) != len(table):
        errs.append(f"条目 {len(rows)} 条，去重后 {len(table)} 件，不相等")
    out.append(gate("物品编号和名字不重复", len(table), errs))
    art = root / "assets/art/items"
    has_art = {p.name for p in art.iterdir() if (p / "0.png").exists()} if art.exists() else set()
    strict = only_art(root)
    warn = [f"图目录里有没人用的编号：{i}" for i in sorted(has_art - set(table))]
    broken = [f"{i}：{why}" for i in sorted(has_art & set(table)) for why in [art_problem(art / i)] if why]
    out.append(gate("有图的物品四档底图、肚子、刀痕、meta 都齐且打得开", len(has_art & set(table)), broken))
    if strict:
        # only_art 打开时出货、对手、小板只从有图的里挑，「能出货的」天然有图；
        # 真会露黑坯的是不经货池、直接塞给玩家的：开局那件滚蛋，和剧情、托付里点名给的物品。
        forced = {"gundan"} | story_items(root)
        must = sorted(i for i in forced if i in table)
        errs2 = [f"缺图：{i}（{table[i].get('name')}），它不经货池直接给玩家" for i in must if i not in has_art]
        starters = sorted(i for i, e in table.items() if e.get("role") == "入门" and i not in has_art)
        warn += [f"入门件没图，这一版不出现：{i}（{table[i].get('name')}）" for i in starters]
        sellable = [i for i in table if i in has_art]
        if len(sellable) < 40:
            errs2.append(f"能出货的只有 {len(sellable)} 件，太少")
        label = f"会直接给玩家的物品都有图（only_art 打开，能出货 {len(sellable)} 件）"
    else:
        must = list(table)
        errs2 = [f"缺图：{i}（{table[i].get('name')}）" for i in sorted(must) if i not in has_art]
        label = "每件物品都有图"
    out.append(gate(label, len(must), errs2, warn))
    return out


def art_problem(folder: Path) -> str:
    """一件物品的图齐不齐：四档 N.png、N-belly.png、N-cuts.png，加 meta.json，都要在而且打得开。"""
    from PIL import Image
    need = [f"{t}{s}.png" for t in range(4) for s in ("", "-belly", "-cuts")]
    missing = [n for n in need if not (folder / n).exists()]
    if missing:
        return "缺 " + "、".join(missing)
    if not (folder / "meta.json").exists():
        return "缺 meta.json"
    try:
        json.loads((folder / "meta.json").read_text(encoding="utf-8"))
    except ValueError:
        return "meta.json 读不了"
    for n in need:
        try:
            with Image.open(folder / n) as im:
                im.verify()
        except Exception:
            return f"{n} 打不开"
    return ""


def check_dup_ids(root: Path) -> dict:
    """板材、托付、场面、居民的编号不许重复。同一张表里查；骨架和功能系统各有一张板材表、托付表，
    同一个编号在两张表里是同一件东西的两面，不算重复。场面分散在许多文件里，整组一起查。"""
    errs, n = [], 0
    groups = {"板材": [root / "data/run/planks.json", root / "data/systems/planks.json", *(root / "data/planks").glob("*.json")],
              "托付": [root / "data/run/quests.json", root / "data/systems/quests.json", *(root / "data/story/quests").glob("*.json")],
              "场面": [*(root / "data/story/scenes").glob("*.json")],
              "居民": [root / "data/run/people.json"]}
    for kind, files in groups.items():
        where = defaultdict(list)
        for f in files:
            if kind != "场面":
                where = defaultdict(list)
            if not f.exists():
                continue
            d = load(f)
            rows = d if isinstance(d, list) else d.get("planks", d.get("people", [d]))
            for k, e in enumerate(rows if isinstance(rows, list) else []):
                if isinstance(e, dict):
                    key = e.get("id", e.get("name"))
                    if key:
                        where[key].append(f"{f.relative_to(root).as_posix()} 第 {k + 1} 条")
                        n += 1
            if kind != "场面":
                errs += [f"{kind}编号 {k} 重复：{'、'.join(w)}" for k, w in where.items() if len(set(w)) > 1]
        if kind == "场面":
            errs += [f"{kind}编号 {k} 重复：{'、'.join(w)}" for k, w in where.items() if len(set(w)) > 1]
    return gate("板材、托付、场面、居民的编号不重复", n, errs)


def story_items(root: Path) -> set:
    """剧情、托付、小板里点名给玩家的物品编号。"""
    found: set = set()
    # story_keys.json 是代码认得的键名单（契约七第六节），里头的 "item": "str" 是取值说明，不是物品编号
    files = [*(root / "data/story").rglob("*.json"), *(f for f in (root / "data/run").glob("*.json") if f.name != "story_keys.json")]

    def fn(key, v, parent):
        if isinstance(v, str) and key in ("item", "loot", "give", "gift_item") and re.fullmatch(r"[a-z_0-9]+", v):
            found.add(v)
        elif isinstance(v, str) and v.startswith("shelf.item:"):
            found.add(v.split(":", 1)[1])
    for f in files:
        if f.name != "renamed.json":
            walk(load(f), fn)
    return found


def known_ids(root: Path, table: dict) -> dict:
    ids = {"item": set(table), "quest": set(), "plank": set(), "person": set(), "scene": set()}
    for f in [root / "data/run/quests.json", root / "data/systems/quests.json"]:
        if f.exists():
            ids["quest"] |= {q["id"] for q in load(f) if isinstance(q, dict) and "id" in q}
    for f in (root / "data/story/quests").glob("*.json"):
        d = load(f)
        ids["quest"] |= {q["id"] for q in (d if isinstance(d, list) else [d]) if isinstance(q, dict) and "id" in q}
    for f in [root / "data/run/planks.json", root / "data/systems/planks.json", *(root / "data/planks").glob("*.json")]:
        if f.exists():
            d = load(f)
            ids["plank"] |= {p["id"] for p in (d if isinstance(d, list) else d.get("planks", [])) if isinstance(p, dict) and "id" in p}
    people = load(root / "data/run/people.json") if (root / "data/run/people.json").exists() else []
    ids["person"] = {p.get("name") for p in (people if isinstance(people, list) else people.get("people", [])) if isinstance(p, dict)}
    for d in [root / "data/story/scenes"]:
        for f in d.glob("*.json"):
            x = load(f)
            ids["scene"] |= {s["id"] for s in (x if isinstance(x, list) else [x]) if isinstance(s, dict) and "id" in s}
    return ids


def walk(v, fn, key=None, parent=None):
    if isinstance(v, dict):
        for k, x in v.items():
            walk(x, fn, k, v)
    elif isinstance(v, list):
        for x in v:
            walk(x, fn, key, parent)
    else:
        fn(key, v, parent)


def check_fixtures(root: Path, ids: dict, renamed: dict) -> dict:
    errs, n = [], 0
    for f in sorted([*(root / "tests/fixtures/views").glob("*.json"), *(root / "tests/fixtures/battles").glob("*.json")]):
        rel = f.relative_to(root).as_posix()
        hits = []

        def fn(key, v, parent):
            if not isinstance(v, str) or not isinstance(parent, dict):
                return
            card = key == "id" and ("cells" in parent or "tier" in parent or "card" in parent)
            if card or (key == "with" and v) or (key == "o" and parent.get("k") == "开场"):
                hits.append(v)
        walk(load(f), fn)
        n += len(hits)
        for v in sorted(set(hits)):
            if v not in ids["item"]:
                errs.append(f"{rel}：物品 {v} 找不到")
    return gate("画面和战斗样例里的物品都找得到", n, errs)


def check_story(root: Path, ids: dict, renamed: dict) -> dict:
    errs, n = [], 0
    files = [*(root / "data/story").rglob("*.json"), *(f for f in (root / "data/run").rglob("*.json") if f.name != "story_keys.json"),
             *(root / "data/systems").glob("*.json")]
    for f in sorted(files):
        if f.name == "renamed.json":
            continue
        rel = f.relative_to(root).as_posix()

        def fn(key, v, parent):
            nonlocal n
            if not isinstance(v, str):
                return
            kinds = {"pair": "quest", "quest": "quest", "quest_give": "quest", "quests_held": "quest",
                     "item": "item", "loot": "item", "with": "item"}
            kind = kinds.get(key)
            if v.startswith("shelf.item:"):
                kind, v = "item", v.split(":", 1)[1]
            if kind is None or v.startswith("$") or not re.fullmatch(r"[a-z_0-9]+", v):
                return
            n += 1
            if v not in ids[kind]:
                errs.append(f"{rel}：{key}={v} 在{ {'quest': '托付', 'item': '物品'}[kind]}表里找不到")
        walk(load(f), fn)
    return gate("剧情、引导、事件、托付里的编号都找得到", n, errs)


def check_renamed(root: Path, table: dict) -> tuple[dict, dict]:
    path = root / "data/run/renamed.json"
    if not path.exists():
        return gate("旧编号对照表", 0, ["data/run/renamed.json 不存在（存档迁移要用）"]), {}
    m = load(path).get("items", {})
    errs = [f"{o} → {n}：{n} 不在物品表里" for o, n in m.items() if n is not None and n not in table]
    warn = [f"{o} 在旧包里是另一件，现在这个编号给了「{table[o].get('name')}」；旧存档按对照表换成 {m[o]}" for o in m if o in table]
    return gate("旧编号对照表（存档迁移）指向的都在", len(m), errs, warn), m


def run(root: Path) -> list:
    rows, table = read_items(root)
    gates = check_items(root, rows, table)
    g, renamed = check_renamed(root, table)
    gates.append(g)
    ids = known_ids(root, table)
    gates.append(check_fixtures(root, ids, renamed))
    gates.append(check_story(root, ids, renamed))
    gates.append(check_dup_ids(root))
    return gates


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=str(Path(__file__).resolve().parents[2]))
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    gates = run(Path(a.root))
    for g in gates:
        print(("过  " if g["ok"] else "没过"), g["name"], g["n"])
        for e in g["errors"][:20]:
            print("     ", e)
        for w in g["warnings"][:5]:
            print("     （提醒）", w)
    if a.json:
        Path(a.json).write_text(json.dumps(gates, ensure_ascii=False, indent=1), encoding="utf-8")
    return 0 if all(g["ok"] for g in gates) else 1


if __name__ == "__main__":
    sys.exit(main())
