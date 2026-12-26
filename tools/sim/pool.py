"""物品池：读物品文件、带上 tune.json、挑出这次要量的物品、找出改过的物品。"""
import hashlib
import json
import subprocess

from boot import DATA, OUT, ROOT

FAMS = ("滚", "摞", "粘", "顶", "溢", "憋", "套", "捎", "攒", "晃", "捞")
FAM_FILES = {"gun": "滚", "luo": "摞", "zhan": "粘", "ding": "顶", "yi": "溢", "bie": "憋",
             "tao": "套", "shao": "捎", "zan": "攒", "huang": "晃", "lao": "捞"}
SEEN = OUT / "seen.json"


def item_files():
    return sorted((DATA / "items").glob("*.json"))


def raw_items():
    """[(文件名, 行号, 物品)]，物品不带 tune.json。读不了就当场说清楚。"""
    out = []
    for path in item_files():
        text = path.read_text(encoding="utf-8")
        try:
            data = json.loads(text)
        except json.JSONDecodeError as err:
            raise SystemExit(f"{path.relative_to(ROOT)} 第 {err.lineno} 行不是合法 JSON：{err.msg}") from err
        lines = text.splitlines()
        for it in data:
            key = f'"id":"{it.get("id")}"'
            row = next((k + 1 for k, line in enumerate(lines) if key in line.replace(" ", "")), 0)
            out.append((path.name, row, it))
    return out


def load_tune():
    path = DATA / "tune.json"
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}


def digest(item):
    body = json.dumps(item, ensure_ascii=False, sort_keys=True)
    return hashlib.sha1(body.encode("utf-8")).hexdigest()[:12]


def current_digests():
    tune = load_tune()
    return {it["id"]: digest({**it, "tune": tune.get(it["id"], it.get("tune", 100))}) for _, _, it in raw_items()}


def changed_since_snapshot():
    """和上一次整池量过的快照比，内容（连 tune）变了的物品。没有快照就是全部。"""
    now = current_digests()
    if not SEEN.exists():
        return set(now)
    old = json.loads(SEEN.read_text(encoding="utf-8"))
    return {k for k, v in now.items() if old.get(k) != v}


def save_snapshot(ids=None):
    now = current_digests()
    old = json.loads(SEEN.read_text(encoding="utf-8")) if SEEN.exists() else {}
    old.update({k: v for k, v in now.items() if ids is None or k in ids})
    OUT.mkdir(parents=True, exist_ok=True)
    SEEN.write_text(json.dumps(old, ensure_ascii=False, indent=0), encoding="utf-8")


def changed_since_git(ref):
    """和某个提交比，物品文件里内容变了的（新加的也算）。"""
    old = {}
    for path in item_files():
        rel = path.relative_to(ROOT).as_posix()
        got = subprocess.run(["git", "show", f"{ref}:{rel}"], cwd=ROOT, capture_output=True)
        if got.returncode == 0:
            for it in json.loads(got.stdout.decode("utf-8")):
                old[it["id"]] = digest(it)
    return {it["id"] for _, _, it in raw_items() if old.get(it["id"]) != digest(it)}


def playable(catalog, with_needs=False):
    """能上场量的物品：零件都认得；带 needs 的默认跳过（零件还在收编）。"""
    from heavy import lineups as L
    ids = L.pool_ids(catalog)
    if with_needs:
        return ids
    return [i for i in ids if not catalog.items[i].get("needs")]
