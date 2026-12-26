"""统筹合并用：物品文件冲突时按编号合并，并清掉已经收编的 needs。

  py -3 -X utf8 tools/merge/items.py resolve <冲突文件...>   以 HEAD 为准，只在一边有的也留下
  py -3 -X utf8 tools/merge/items.py needs                    零件表里已有的编号从 needs 里去掉
  py -3 -X utf8 tools/merge/items.py dup                      查编号和名字重复
"""
import collections
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ITEMS = ROOT / "data" / "items"


def dump(path, rows):
    lines = ",\n".join(json.dumps(r, ensure_ascii=False, separators=(",", ":")) for r in rows)
    path.write_text(f"[\n{lines}\n]\n", encoding="utf-8", newline="\n")


def stage(num, path):
    out = subprocess.run(["git", "show", f":{num}:{path}"], capture_output=True, encoding="utf-8", cwd=ROOT)
    return {r["id"]: r for r in json.loads(out.stdout)} if out.returncode == 0 else {}


def resolve(paths):
    for path in paths:
        base, ours, theirs = (stage(k, path) for k in (1, 2, 3))
        rows = []
        for key in [*ours, *(k for k in theirs if k not in ours)]:
            a, b, c = ours.get(key), theirs.get(key), base.get(key)
            if a is None and c is not None or b is None and c is not None:
                continue                                     # 有一边删了，就是删了
            if a is None or b is None:
                rows.append(a or b)
                continue
            fields = list(dict.fromkeys([*a, *b]))           # 逐字段：谁改过听谁的，都改过听 HEAD
            row = {}
            for f in fields:
                va, vb, vc = a.get(f), b.get(f), (c or {}).get(f)
                value = vb if va == vc and vb != vc else va
                if value is not None:
                    row[f] = value
            rows.append(row)
        dump(ROOT / path, rows)
        print(path, len(rows), "件")


def known_parts():
    names = set()
    for path in (ROOT / "data" / "parts").glob("*.json"):
        if not path.name.startswith("req-"):
            data = json.loads(path.read_text(encoding="utf-8"))
            names |= set(data)
            for value in data.values():
                if isinstance(value, dict):
                    names |= set(value)
    return names


def needs():
    known, left = known_parts(), collections.Counter()
    for path in ITEMS.glob("*.json"):
        rows = json.loads(path.read_text(encoding="utf-8"))
        before = json.dumps(rows, ensure_ascii=False)
        for row in rows:
            rest = [n for n in row.get("needs", []) if n not in known]
            left.update(rest)
            if rest:
                row["needs"] = rest
            else:
                row.pop("needs", None)
        if json.dumps(rows, ensure_ascii=False) != before:
            dump(path, rows)
    print("还没收编的零件：", dict(left) or "没有")


def dup():
    ids, names, total = collections.defaultdict(list), collections.defaultdict(list), 0
    for path in ITEMS.glob("*.json"):
        for row in json.loads(path.read_text(encoding="utf-8")):
            total += 1
            ids[row["id"]].append(path.stem)
            names[row["name"]].append(path.stem)
    print(total, "件")
    for what, table in (("编号", ids), ("名字", names)):
        for key, where in table.items():
            if len(where) > 1:
                print("重复", what, key, where)


if __name__ == "__main__":
    {"resolve": lambda: resolve(sys.argv[2:]), "needs": needs, "dup": dup}[sys.argv[1]]()
