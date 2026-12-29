"""把数据里给玩家看的字换成英文用的工具（docs/design/22-english.md）。只改字，不动 JSON 的排版和次序。

    py -3 -X utf8 tools/text/en.py out  a.tsv data/story/scenes/dao*.json   导出：文件#路径 ⇥ 原文 ⇥ （空，填英文）
    py -3 -X utf8 tools/text/en.py in   a.tsv                                 填回去；有一行不合格就一行都不写
    py -3 -X utf8 tools/text/en.py left data/story/**/*.json                 还剩哪些字段带中文（按字段名归类，编号类的不算）

一行里的换行写成 \\n。英文留空的行跳过。{占位} 必须和原文一样多，一个不少。
"""
import collections
import glob
import json
import os
import re
import sys

CJK = re.compile(r"[\u3000-\u303f\u3400-\u9fff\uff00-\uffef]")
HOLE = re.compile(r"\{[^{}]+\}")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
# 这些字段的值是编号或给开发看的说明，玩家看不到，留着原样（居民、地点、形状、类别都拿中文当编号）
KEEP = {"who", "cast", "place", "tags", "tag", "fam", "fam2", "fam5", "shape", "from", "to", "role", "main", "thing", "class",
        "about", "note", "_说明", "说明", "idea", "band", "hint", "main_part", "person", "help", "key", "terms", "seg",
        "flags_all", "flags_none", "flag", "people_here", "after", "meet", "pic", "effect_from", "deliver_note", "belly",
        "list", "group", "done", "dent", "needs_rule", "heft", "why", "vs", "form", "rule", "home", "cn", "pick", "body", "when", "is", "filter", "kind", "src"}


SKIP = {"old", "when_keys", "placeholders", "when", "need", "now", "do", "bind", "clue"}


def scan(text):
    """逐个给出 JSON 里的字符串值：(路径, 起, 止, 值)。键不给。"""
    i, n, out = 0, len(text), []
    dec = json.decoder.scanstring

    def ws(i):
        while i < n and text[i] in " \t\r\n":
            i += 1
        return i

    def value(i, path):
        i = ws(i)
        c = text[i]
        if c == '"':
            v, j = dec(text, i + 1)
            out.append((path, i, j, v))
            return j
        if c == "{":
            i = ws(i + 1)
            while text[i] != "}":
                k, i = dec(text, i + 1)
                i = value(ws(i) + 1, path + (k,))
                i = ws(i)
                if text[i] == ",":
                    i = ws(i + 1)
            return i + 1
        if c == "[":
            i, k = ws(i + 1), 0
            while text[i] != "]":
                i = value(i, path + (k,))
                k += 1
                i = ws(i)
                if text[i] == ",":
                    i = ws(i + 1)
            return i + 1
        m = re.compile(r"[-+0-9.eE]+|true|false|null").match(text, i)
        return m.end()

    value(i, ())
    return out


def read(path):
    with open(path, encoding="utf-8", newline="") as f:
        return f.read()


def field(path):
    names = [p for p in path if isinstance(p, str)]
    return names[-1] if names else ""


def shown(f, path):
    """这个字段玩家看不看得到：说明、编号、新旧对照不算；物品表里的 text 是给开发对数用的，卡面另拼。"""
    if field(path) in KEEP or any(str(p).startswith("_") or p in SKIP or p == "heft" for p in path):
        return False
    return not (f.startswith("data/items") and field(path) == "text") and "items_level" not in f and "schema" not in f


def files(args):
    seen = []
    for a in args:
        for f in sorted(glob.glob(a, recursive=True)):
            f = f.replace("\\", "/")
            if f not in seen:
                seen.append(f)
    return seen


def cmd_out(dst, args):
    rows = 0
    with open(dst, "w", encoding="utf-8", newline="\n") as w:
        for f in files(args):
            for path, _, _, v in scan(read(f)):
                if CJK.search(v) and shown(f, path):
                    w.write(f"{f}#{'/'.join(map(str, path))}\t{v.replace(chr(10), chr(92) + 'n')}\t\n")
                    rows += 1
    print(f"导出 {rows} 行到 {dst}")


def bad(old, new):
    if CJK.search(new):
        return "英文里还有中文字或中文标点"
    if sorted(HOLE.findall(old)) != sorted(HOLE.findall(new)):
        return f"占位对不上：{HOLE.findall(old)} / {HOLE.findall(new)}"
    if re.search(r"[‘’“”—–…]", new):
        return "用直引号、短横、三个点（' \" - ...），不用弯引号、长横、省略号"
    return ""


def cmd_in(src):
    want, errs = collections.defaultdict(dict), []
    for k, line in enumerate(read(src).replace("\r\n", "\n").split("\n"), 1):
        if not line.strip():
            continue
        cols = line.split("\t")
        if len(cols) != 3:
            errs.append(f"第 {k} 行不是三列")
            continue
        if cols[2].strip():
            f, p = cols[0].split("#", 1)
            why = bad(cols[1], cols[2])
            if why:
                errs.append(f"第 {k} 行 {cols[0]}：{why}")
            want[f][p] = (cols[1].replace("\\n", "\n"), cols[2].strip().replace("\\n", "\n"))
    done, new = 0, {}
    for f, rows in want.items():
        text, cuts = read(f), []
        for path, a, b, v in scan(text):
            hit = rows.pop("/".join(map(str, path)), None)
            if hit is None or v == hit[1]:
                continue
            if v != hit[0]:
                errs.append(f"{f}#{'/'.join(map(str, path))}：库里的原文已经变了，重新导出")
                continue
            cuts.append((a, b, json.dumps(hit[1], ensure_ascii=False)))
        errs += [f"{f}#{p}：没有这个路径" for p in rows]
        for a, b, s in reversed(cuts):
            text = text[:a] + s + text[b:]
        json.loads(text)
        new[f] = text
        done += len(cuts)
    if errs:
        print("\n".join(errs[:60]))
        print(f"共 {len(errs)} 处不合格，一行都没写")
        return 1
    for f, text in new.items():
        with open(f, "w", encoding="utf-8", newline="") as w:
            w.write(text)
    print(f"写回 {done} 处，{len(new)} 个文件")
    return 0


def cmd_left(args):
    c, ex = collections.Counter(), {}
    for f in files(args):
        for path, _, _, v in scan(read(f)):
            if CJK.search(v) and shown(f, path):
                c[field(path)] += 1
                ex.setdefault(field(path), f"{f}#{'/'.join(map(str, path))} {v[:30]}")
    for k, v in c.most_common():
        print(f"{k}\t{v}\t{ex[k]}")
    print(f"还剩 {sum(c.values())} 处")
    return 1 if c else 0


if __name__ == "__main__":
    os.chdir(ROOT)
    if len(sys.argv) < 3 or sys.argv[1] not in ("out", "in", "left"):
        sys.exit(__doc__)
    if sys.argv[1] == "out":
        cmd_out(sys.argv[2], sys.argv[3:])
    elif sys.argv[1] == "in":
        sys.exit(cmd_in(sys.argv[2]))
    else:
        sys.exit(cmd_left(sys.argv[2:]))
