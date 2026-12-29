"""给玩家看的字：居民、动物、物品一律称 it（Beans、Boxes、Thin & Thick 用 they），22-english 第 1 节第 8 条。
查 data/story 和 data/foes 里所有给玩家看的字段；note、about、idea 这类写给人看的说明不查。
引号、长横这些标点归 gate.py 查。
"""
import glob
import json
import os
import re

SKIP = {"note", "about", "idea", "deliver_note", "effect_from", "pic", "why", "label", "settle", "args",
        "history_keys_note", "clues_note", "from"}
HE_SHE = re.compile(r"\b(he|she|him|her|his|hers|himself|herself)\b", re.I)


def check_value(node, where, rep, key=""):
    if isinstance(node, str):
        if key in SKIP or " " not in node:   # 没有空格的是编号（dent 的 she 之类）
            return
        m = HE_SHE.search(node)
        if m:
            rep.errs.append(f"{where}: 居民一律称 it，不写 {m.group(1)}：{node}")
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
