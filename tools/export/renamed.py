"""从 git 历史算出「旧物品编号 → 现编号」对照表，写到 data/run/renamed.json。读旧存档时照它换。

    py -3 tools/export/renamed.py          # 重算并写文件
    py -3 tools/export/renamed.py --check  # 只核对：现有对照表和历史算出来的一致、指向的编号都在

只管**发出去过的包**（玩家手里可能有它们的存档）：BUILDS 里每个包的提交，按 RunData 的读法
（文件名排序、后读的盖先读的）载一遍 data/items，得到当时每个编号实际指的那一件；
再按名字（名字也改了就按 thing 描述）找到它现在的编号。开发中途的版本没人存过档，不管。
出新包后把它的版本和提交加进 BUILDS 再重跑。
现在还叫原名的不进表；现在已经删掉的记成 null（读到就按契约说清楚、另存备份）。
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data/run/renamed.json"
BUILDS = {"0.2.0.244": "28c47c2", "0.2.0.287": "fba1bcb", "0.2.0.1019": "a5983180", "0.2.0.1362": "ae0c1247", "0.2.0.1506": "02723660", "0.2.0.1885": "6dc7959c", "0.2.0.1960": "059eaf01e", "0.2.0.2033": "69f8d7b56", "0.2.0.2089": "5e81dd93a", "0.2.0.2118": "40bc9518b", "0.2.0.2126": "775e51a4e", "0.2.0.2229": "82aec08ec", "0.2.0.2284": "9b5c96e1c", "0.2.0.2288": "812872bc9"}  # play/HeavyEnd-day1、day1b、day2、day3、day4、day5、day6、day7、day8、day9、day10、day11、day12、day13
# 名字和描述一起改了的，历史上看不出是同一件，在这里写明；优先于自动判断。
# 编号没变、只改了名字和描述的（12-26 换大白话那次），写成指向自己。
SAME = ("changbingyao", "chuancuoxie", "douyanban", "hulupiao", "huodipiao", "koubei", "menhulu", "nidexie", "qiangtoucao", "qigubao", "ruanshizi",
        "tiecuoqian", "tuoyouping", "wudigang", "yaozi", "yaxiangdi",
        # 12-27 为了图分得开换家什（docs/design/items/art/batches/renames.md），编号和效果都没动
        "shiziweng", "kongtanzi", "jianghu", "xuanhu", "yulou", "doudi", "zhulandashui", "kualan", "nidou", "maoxiantuan",
        "huojie", "tiaoshuitong", "qiangxianlou", "fushuipiao", "biandan", "tiaozi", "taigang", "poluozi", "chuanlu",
        # 12-27 第二份改名（renames2.md，55 件）
        "jixingzi", "zaojiao", "zhaoli", "nizhuizi", "qiaowa", "lafeng", "sifangqian", "shiqiandai", "qianpazi", "fanbenshao",
        "huagan", "tuoan", "wutan", "fengdai", "yaopen", "yaoche", "huiqianhe", "chenggan", "chuihuotong", "chuiniupi",
        "niwanzi", "budaoweng", "shuinang", "taojinpan", "doudiwang", "youzha", "dalian", "tuokuang", "suoyi", "beijia",
        "liucao", "chuancaikou", "jiedou", "nimuzi", "taotong", "caowo", "gutong", "kaqiao", "yiwanshui", "dangxiang",
        "beihuangweng", "liangdun", "mendun", "liqianxia", "duimenweng", "shangqiangni", "nidianzi", "songzhi", "jiaoni", "niandiguan",
        "nijiang", "tangxi", "guoba",
        "quanyanshi", "zhuangmenmu", "dingmengang",
        "diaolan", "xuebuche", "shuidan", "wagou",
        # 12-27 第三份改名（renames3.md）
        "xintoushi", "nifeng", "muhang", "xiantuan", "canger", "dashuipiao", "fuzi", "wadao", "dingliangzhu", "shiban", "changbinggou", "menban", "qianzhui", "xiangulu", "pianshi", "chengyaogun", "qiancengbing", "tangxitan", "wugaizi", "qiudan", "xuyuhulu", "banjiadan", "menkan", "caoxi", "menzhou", "luojingshi", "naogou", "fupiao", "shuipiao", "dajiuhulu", "yinshuicao", "musheng", "geyezhou", "zhangan",
        # 12-27 第四份改名（renames4.md）
        "zhutongdaodouzi", "tupi", "jieshuidie", "qiaoqiaotong", "reshuiweng", "menqibao", "nuomituan", "huidou", "jiacenghu", "jingtiaokuang", "qiangbao", "zhenmu", "chenggou", "lulu", "bahesheng", "jishugun", "zaopensai", "qiancengdi", "chengganzi", "qianduo", "qiantiao", "yancaitan", "ganchen", "shijiu", "dadutan", "wailongtou", "migang", "pinang", "guoluqianxia", "famahe",
        # 12-27 第五份改名（renames5.md）
        "konglibao",
        # 第五份又加四件（12-27）
        "dagetan", "muzhuang", "bantongshui", "jiutishou", "maoqiu", "futong", "fushuipiao",
        # 第五份最后九件（12-27）
        "qiaomenzhuan", "daoguaping", "fengtiao", "xiecheng", "louzi", "shaohuidai", "buding", "tianpeng", "modaoshi",
        # 12-27 第六份改名（renames6.md）
        "zhakoudai", "budou", "koowan", "nixie", "qianxiazi", "roumianpen", "nipen", "jielouwan", "qidou", "guduping", "zhenglong", "longti", "famianpen", "xiezi", "biaqiandai", "dongua", "diaotong", "shiziguan", "loushao", "shuizhaban", "gaojiaogui", "huililan", "songshuiguan", "madai", "zhutong", "jian", "qizi", "feishuitong", "zhaolingwan", "qiangui", "mabu", "miantuan", "huqiangshua",
        "biegguo", "shiniezi", "jiuzhangben", "tiehuan", "tuopan")
BY_HAND = {"shaizi": "zhubian", **{k: k for k in SAME}}  # 筛子 → 竹匾
# 删掉的旧件，名字后来被别的编号用了（旧包的沙漏 shalou 已删；12-27 卵石瓮 shiziweng 改叫沙漏，不是同一件）
GONE = ("shalou", "yaolan")   # yaolan：旧包的摇篮已删；12-27 摇车 yaoche 改叫摇篮，不是同一件


# 12-29 起物品改叫英文名。旧包里是中文名，所以拿最后一个中文版（day10，分支 v2-zh-day10）的名字和描述来认，编号从那以后没动过。
LAST_ZH = "735e1850c"


def git(*args: str) -> str:
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, encoding="utf-8").stdout


def current() -> dict:
    items = {}
    for f in sorted((ROOT / "data/items").glob("*.json")):
        for e in json.loads(f.read_text(encoding="utf-8")):
            items[e["id"]] = e
    return items


def effective(commit: str) -> dict:
    eff = {}
    for f in sorted(x for x in git("ls-tree", "--name-only", commit, "data/items/").split() if x.endswith(".json")):
        try:
            arr = json.loads(git("show", f"{commit}:{f}"))
        except json.JSONDecodeError:
            continue
        for e in arr if isinstance(arr, list) else []:
            if isinstance(e, dict) and "id" in e:
                eff[e["id"]] = e
    return eff


def compute() -> tuple[dict, list]:
    cur = current()
    by_name = {}
    by_thing = {}
    old_names = effective(LAST_ZH)
    for k, e in cur.items():
        for name in {e.get("name"), old_names.get(k, e).get("name")}:
            by_name.setdefault(name, []).append(k)
        by_thing[e.get("thing")] = k
    mapping: dict = {}
    notes: list = []
    for commit in BUILDS.values():
        for old, e in effective(commit).items():
            names = by_name.get(e.get("name"), [])
            new = None if old in GONE else old if old in names else BY_HAND.get(old) or (names[0] if len(names) == 1 else by_thing.get(e.get("thing")))
            if new == old:
                continue
            if old in cur:
                notes.append(f"{old} 在旧包里指「{e.get('name')}」，现在这个编号给了「{cur[old].get('name')}」：按旧包算 {new}")
            if old in mapping and mapping[old] != new:
                notes.append(f"{old} 在不同版本指过 {mapping[old]} 和 {new}，用较新的 {mapping[old]}")
                continue
            mapping.setdefault(old, new)
    return dict(sorted(mapping.items())), notes


def main() -> int:
    mapping, notes = compute()
    data = {"v": 1, "_说明": "发出去过的包里的物品编号 → 现编号；null 表示那件已经删掉。由 tools/export/renamed.py 按 git 历史算出，别手改。",
            "builds": BUILDS, "items": mapping}
    if "--check" in sys.argv:
        have = json.loads(OUT.read_text(encoding="utf-8")) if OUT.exists() else {}
        cur = current()
        bad = [f"{o}→{n} 指向的编号不存在" for o, n in have.get("items", {}).items() if n is not None and n not in cur]
        if have.get("items") != mapping:
            bad.append("对照表和 git 历史算出来的不一致，重跑 tools/export/renamed.py")
        print("\n".join(bad) or f"对照表一致，{len(mapping)} 条")
        return 1 if bad else 0
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"写了 {OUT}：{len(mapping)} 条", *notes, sep="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
