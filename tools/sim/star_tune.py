"""改物品文件里 star.tune（★档另乘的系数）。只动这一个数，别的字一个不碰（统筹 12-27 授权：箍桶、竹筒、滚桶、扁担、米缸）。

  py -3 -X utf8 tools/sim/star_tune.py gutong=70 zhutong=80
  py -3 -X utf8 tools/sim/star_tune.py --show gutong,zhutong
"""
import json
import sys

from boot import DATA

ITEMS = DATA / "items"


def _find(item_id):
    for path in sorted(ITEMS.glob("*.json")):
        lines = path.read_text(encoding="utf-8").split("\n")
        for k, line in enumerate(lines):
            if line.startswith('{"id":"%s",' % item_id):
                return path, lines, k
    raise KeyError(item_id)


def get(item_id):
    _, lines, k = _find(item_id)
    return json.loads(lines[k].rstrip(","))["star"].get("tune", 100)


def put(item_id, value):
    path, lines, k = _find(item_id)
    line = lines[k]
    comma = "," if line.endswith(",") else ""
    it = json.loads(line.rstrip(","))
    old = it["star"].get("tune", 100)
    it["star"]["tune"] = int(value)
    new = json.dumps(it, ensure_ascii=False, separators=(",", ":")) + comma
    if json.loads(new.rstrip(",")) != it:
        raise ValueError("回写对不上")
    lines[k] = new
    path.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    return old


def main():
    if sys.argv[1] == "--show":
        for i in sys.argv[2].split(","):
            print(i, get(i))
        return 0
    for kv in sys.argv[1:]:
        i, v = kv.split("=")
        print(f"{i} star.tune {put(i, v)} → {v}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
