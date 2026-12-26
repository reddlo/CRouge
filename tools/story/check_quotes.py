"""给玩家看的字：引号统一「」，住户一律称「它」（14-playtest3 第 20 条）。

查 data/story 和 data/foes 里所有给玩家看的字段；note、about、idea 这类写给人看的说明不查。
"""
import glob
import json
import os
import re

SKIP = {"note", "about", "idea", "deliver_note", "effect_from", "pic", "why", "label", "settle", "args",
        "history_keys_note", "clues_note", "from"}
QUOTE = re.compile(r"[‘’“”\"]")
HE_SHE = re.compile(r"[他她]")


def check_value(node, where, rep, key=""):
    if isinstance(node, str):
        if key in SKIP:
            return
        if QUOTE.search(node):
            rep.errs.append(f"{where}: 引号要用「」：{node}")
        if HE_SHE.search(node.replace("其他", "")):
            rep.errs.append(f"{where}: 住户一律称「它」：{node}")
    elif isinstance(node, dict):
        for k, v in node.items():
            check_value(v, f"{where}.{k}", rep, k)
    elif isinstance(node, list):
        for i, v in enumerate(node):
            check_value(v, f"{where}[{i}]", rep, key)


def files(root):
    out = glob.glob(os.path.join(root, "data", "story", "**", "*.json"), recursive=True)
    return sorted(out + glob.glob(os.path.join(root, "data", "foes", "*.json")))


def run_all(root, rep):
    for f in files(root):
        with open(f, encoding="utf-8") as fh:
            check_value(json.load(fh), os.path.relpath(f, root).replace("\\", "/"), rep)
