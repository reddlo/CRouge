# 生成 tests/fixtures/views/*.json：每种 phase 的画面数据样例，给界面线先用。
# 用真实 69 件的名字、格数、标签、句子；数字是示意的，正式数字由 RunFlow.view 按公式算。
# 用法：py -3 -X utf8 tests/run/make_view_fixtures.py
import glob
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "tests", "fixtures", "views")

ITEMS = {}
for f in sorted(glob.glob(os.path.join(ROOT, "data", "items", "*.json"))):
    for it in json.load(open(f, encoding="utf8")):
        ITEMS[it["id"]] = it

TIER_NAME = ["薄", "厚", "实", "沉"]


def split_lines(text, nums):
    """把人写的句子按「。」切成效果行，「：」前是什么时候，后是做什么。"""
    out = []
    parts = [p for p in text.split("。") if p]
    for k, p in enumerate(parts[:3]):
        on, _, do = p.partition("：")
        if not do:
            on, do = "平时", p
        limit = ""
        if "（" in do:
            do, _, limit = do.partition("（")
            limit = limit.rstrip("）")
        n = nums[k] if k < len(nums) else ""
        out.append({"on": on, "do": (do + (" %s" % n if n != "" else "")).strip(),
                    "to": "正下方" if "落" in do else "自己", "limit": limit})
    return out


def card(iid, uid, cell, tier=0, nums=(40,), price=None, **kw):
    it = ITEMS[iid]
    star = it.get("star")
    c = {
        "uid": uid, "id": iid, "name": it["name"], "cells": it["cells"], "cell": cell,
        "tier": tier, "tier_name": TIER_NAME[tier], "tags": list(it.get("tags", "")),
        "secs": it["secs"], "fam": it["fam"],
        "lines": split_lines(it["text"], list(nums)),
        "star": {"tier": star["tier"], "text": star["text"], "on": tier >= star["tier"]} if star else None,
        "flavor": it.get("flavor", ""),
        "belly": {"kind": "空", "name": ""},
        "dents": [], "patched": {"mouth": "", "bottom": ""},
        "price": price if price is not None else 3 * it["cells"] + 2 * tier,
        "sell": max(1, (3 * it["cells"] + 2 * tier) // 2), "twin": False,
    }
    c.update(kw)
    return c


def top(day=3, step=1, money=9, high=1, sky=0.4, name="晒两天", kind="住户", hint="滚"):
    return {"day": day, "step": step, "steps": 3, "money": money, "high": high, "high_max": 3,
            "sky": sky, "tonight": {"name": name, "kind": kind, "hint": hint}}


def shelf_small():
    return {"cells": 7, "items": [card("gundan", 1, 1, 1, (31,)), card("menkan", 2, 2, 0, (22,)),
                                   card("lengbandeng", 3, 3, 0, (82, 13)), card("bantongshui", 4, 5, 0, (40,))]}


def shelf_full():
    """最挤的架子：九格塞满，背囊也满，有套的、有托付、有凹痕、有补件。"""
    items = [
        card("menkan", 11, 1, 2, (51,), dents=[{"id": "yan", "name": "沿", "text": "挡住过一整晚的圆块"}]),
        card("gundan", 12, 2, 3, (106,), twin=False),
        card("yaxiangdi", 13, 3, 1, (64, 20), belly={"kind": "托付", "name": "一包长钉"},
             dents=[{"id": "jian", "name": "尖", "text": "捎过钉子"}, {"id": "ai", "name": "挨", "text": "和冷板凳挨满三晚"},
                    {"id": "gao", "name": "高", "text": "输过一晚，被压出来的"}]),
        card("hulupiao", 14, 5, 1, (48,), belly={"kind": "套", "name": "一把弹珠"}),
        card("jixingzi", 15, 7, 2, (77, 30), patched={"mouth": "捕鼠夹的口", "bottom": "半桶水的底"}),
        card("qiaomenzhuan", 16, 9, 1, (58,)),
    ]
    bag = [card("danzhu", 21, 0, 0, (24,)), card("danzhu", 22, 0, 0, (24,), twin=True),
           card("zhugao", 23, 0, 1, (12,)), card("youhu", 24, 0, 0, (30,)), card("guogai", 25, 0, 2, (90,))]
    items[1]["twin"] = False
    return {"cells": 9, "items": items}, {"cells": 5, "items": bag}


def base(phase, t, body, can, shelf=None, bag=None):
    s = shelf if shelf is not None else shelf_small()
    b = bag if bag is not None else {"cells": 5, "items": [card("danzhu", 5, 0, 0, (24,))]}
    return {"phase": phase, "top": t, "shelf": s, "bag": b, "body": body, "can": can}


def write(name, data):
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, name + ".json"), "w", encoding="utf8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write("\n")


def main():
    full_shelf, full_bag = shelf_full()
    # handle
    write("handle", base("handle", top(day=1, step=0, money=0, high=0, sky=0.0, name="", kind="", hint=""), {
        "options": [
            {"id": "plain", "name": "直把", "text": "什么也不改。先把板压明白。", "locked": False, "unlock": ""},
            {"id": "hook", "name": "钩把", "text": "最外一格挂两件。外面挤，里面空。", "locked": False, "unlock": ""},
            {"id": "loop", "name": "圈把", "text": "背囊多两格，架子少一格。带得多，挂得少。", "locked": True, "unlock": "第八晚赢一次"},
            {"id": "twist", "name": "拧把", "text": "开场把架子反过来挂一次，里外对调。", "locked": True, "unlock": "用两种提法走到第八晚"},
            {"id": "bent", "name": "折把", "text": "臂是 2／2／2。远近不再要紧，要紧的是多。", "locked": True, "unlock": "高满三晚五次"},
            {"id": "none", "name": "没把", "text": "没有背囊。买了就得挂，挂不下就卖。", "locked": True, "unlock": "走到结局五"},
        ], "rank": 0, "rank_max": 2, "ranks": [
            {"rank": 0, "text": "照常。"}, {"rank": 1, "text": "对手每晚多一格。"}, {"rank": 2, "text": "重看一眼贵一块。"}]},
        ["choose", "pick"], shelf={"cells": 0, "items": []}, bag={"cells": 0, "items": []}))
    # map ×1（含小板和最长的一句）
    write("map", base("map", top(), {"options": [
        {"i": 0, "kind": "摊子", "place": "当中", "who": "倒倒", "name": "倒倒的摊", "line": "零件散卖，口和底都有。", "reward": "买卖"},
        {"i": 1, "kind": "事", "place": "封口家门口", "who": "封口", "name": "一包东西", "line": "盖子没开。一包东西从底下的缝里推出来，拿布裹着，两头都戳破了。", "reward": "一件物品的肚"},
        {"i": 2, "kind": "小板", "place": "板缝", "who": "野狗尾巴草", "name": "一丛狗尾巴草", "line": "占着一块小板，风一吹就往外倒。", "reward": "压一场：西瓜、4 块",
         "loot": [card("niwanzi", 0, 0, 0, (55, 18))], "money": 4},
    ]}, ["go", "move", "bag", "sell"]))
    # shop ×3：普通、最长文字、最挤 + 倒倒的零件摊
    goods = [{"card": card(i, 100 + k, 0, t, (40, 12)), "price": 3 * ITEMS[i]["cells"] + 2 * t, "sold": s, "lock": False}
             for k, (i, t, s) in enumerate([("niwanzi", 0, False), ("guogai", 0, False), ("yiluowan", 1, True),
                                             ("tiegongji", 0, False), ("menkan", 0, False)])]
    write("shop", base("shop", top(), {"who": "浅浅", "line": "都是今早漂过来的。底下那几件我没看。",
                                       "goods": goods, "reroll": 1, "parts": [], "service": None},
                       ["buy", "reroll", "sell", "move", "bag", "merge", "leave"]))
    longest = max(ITEMS, key=lambda k: len(ITEMS[k]["text"]))
    goods2 = [{"card": card(i, 200 + k, 0, t, (88, 30, 16), flavor="越没人理，越有话说，说到天坠下来也不停。"),
               "price": 3 * ITEMS[i]["cells"] + 2 * t, "sold": False, "lock": False}
              for k, (i, t) in enumerate([(longest, 3), ("jiuzhangben", 2), ("zhuangmenmu", 3), ("damenguo", 2), ("geqianchuan", 3)])]
    write("shop-long", base("shop", top(day=6, step=2, money=37, high=2, sky=0.71, name="第 2 局的你，那晚输给过一堆球",
                                         kind="往局", hint="圆"), {
        "who": "一堆", "line": "这件谁要？——没人要。——那就是它要。——表决。二十九比十一，它要。",
        "goods": goods2, "reroll": 4, "parts": [], "service": None},
        ["buy", "reroll", "sell", "move", "bag", "merge", "leave"], full_shelf, full_bag))
    goods3 = [{"card": card(i, 300 + k, 0, 1, (40,)), "price": 3 * ITEMS[i]["cells"] + 2, "sold": k == 0, "lock": False}
              for k, i in enumerate(["bantongshui", "changzuihu", "wailongtou", "shuipiao", "qizi"])]
    write("shop-dao", base("shop", top(day=4, step=3, money=2, high=1, sky=0.6), {
        "who": "倒倒", "line": "这是您说的。",
        "goods": goods3, "reroll": 2,
        "parts": [{"id": "kou_hu", "name": "糊口", "slot": "mouth", "text": "接满一半就响，响一回少一半", "price": 4},
                  {"id": "di_chen", "name": "沉底", "slot": "bottom", "text": "落的块落在外一段", "price": 5},
                  {"id": "chen_ruan", "name": "软衬", "slot": "lining", "text": "落下的块是软的", "price": 3}],
        "service": {"swap": {"price": 3, "ok": True, "why": ""}, "unflaw": {"price": 6, "ok": False, "why": "块不够"}}},
        ["buy", "reroll", "sell", "move", "bag", "swap_part", "scrap", "leave"], full_shelf, full_bag))
    # event ×3
    write("event", base("event", top(day=2, step=1, money=6, high=0, sky=0.2), {
        "who": "封口", "title": "一包东西",
        "stage": "盖子没开。一包东西从底下的缝里推出来，拿布裹着，两头都戳破了。浅浅正好路过，第二趟了。",
        "lines": [{"who": "封口", "text": "一包东西。送水口。三天。"},
                  {"who": "浅浅", "text": "我没看见，我也不认识，四根我都不认识。"},
                  {"who": "封口", "text": "……请勿提。"}],
        "choices": [{"i": 0, "text": "收下，塞进一件肚里", "marks": ["挑一件·肚空着的 ← 一包长钉"], "ok": True, "why": ""},
                    {"i": 1, "text": "拆开，拿给垫子", "marks": ["不动架子"], "ok": True, "why": ""},
                    {"i": 2, "text": "绕开走", "marks": ["不动架子"], "ok": True, "why": ""}],
        "reply": None}, ["choose"]))
    write("event-long", base("event", top(day=5, step=2, money=14, high=2, sky=0.55), {
        "who": "一堆", "title": "看不起小的",
        "stage": "一堆本来散着。你的架子一挂出来，它们摞成细细一根，跟你最大那件比高，还差一截。",
        "lines": [{"who": "一堆", "text": "它架上没有一格的。——它看不起小的。——它是不是不知道有小的？——表决。也不是不行，就是不太行，我们再表决一次。"},
                  {"who": "一堆", "text": "二十九比十一，它看不起小的。"}],
        "choices": [{"i": 0, "text": "买最小的那件，挂上", "marks": ["块 −3", "架子 ← 一格的一件"], "ok": False, "why": "没有空格"},
                    {"i": 1, "text": "把最大那件拿下来", "marks": ["压箱底·今晚不挂"], "ok": True, "why": ""},
                    {"i": 2, "text": "不理它们", "marks": ["不动架子"], "ok": True, "why": ""}],
        "reply": None}, ["choose"], full_shelf, full_bag))
    write("event-reply", base("event", top(day=4, step=1, money=8, high=1, sky=0.45), {
        "who": "垫子", "title": "今晚你来垫",
        "stage": "垫子侧着，没在数。它不数的时候，两头的人家谁也不敢先挂架子。",
        "lines": [{"who": "垫子", "text": "两千零九场。我想歇一场。"},
                  {"who": "垫子", "text": "你是空的，压不坏。这句不是夸你。"}],
        "choices": [],
        "reply": {"who": "垫子", "text": "好。两千零九场。"}}, ["next"]))
    # pick
    write("pick", base("pick", top(day=2, step=1, money=6, high=0, sky=0.22), {
        "ask": "挑一件肚空着的，塞进一包长钉", "kind": "item",
        "options": [{"i": 0, "uid": 1, "name": "滚蛋", "ok": True, "why": ""},
                    {"i": 1, "uid": 3, "name": "冷板凳", "ok": True, "why": ""},
                    {"i": 2, "uid": 4, "name": "半桶水", "ok": False, "why": "肚里有水，装不下"}],
        "skip": True}, ["pick", "leave"]))
    # plank
    write("plank", base("plank", top(day=2, step=3, money=11, high=0, sky=0.62), {
        "options": [{"id": "caoban", "name": "糙板", "text": "这段的圆块滚得慢一半", "seg": 2},
                    {"id": "xieban", "name": "斜茬", "text": "落在这段的方块往外推一段", "seg": 3},
                    {"id": "kongban", "name": "空心板", "text": "这段的气块不漏", "seg": 1}],
        "laid": []}, ["pick"]))
    # wild ×3
    write("wild", base("wild", top(day=1, step=2, money=4, high=0, sky=0.3), {"options": [
        {"i": 0, "name": "一丛狗尾巴草", "line": "风一吹就往外倒。", "shelf": [card("gundan", 900, 1, 0, (28,)), card("saozhou", 901, 2, 0, (12,))],
         "loot": [card("niwanzi", 0, 0, 0, (55, 18))], "money": 4}]}, ["fight", "leave"]))
    write("wild-three", base("wild", top(day=3, step=2, money=9, high=1, sky=0.45), {"options": [
        {"i": k, "name": n, "line": l, "shelf": [card(a, 910 + k * 3, 1, 0, (30,)), card(b, 911 + k * 3, 2, 1, (44,))],
         "loot": [card(c, 0, 0, t, (55,))], "money": m}
        for k, (n, l, a, b, c, t, m) in enumerate([
            ("一窝蜗牛", "背着壳，谁都不让。", "guogai", "pingsai", "louqiqiu", 0, 3),
            ("搁浅的木筏", "一头翘着，等水。", "yacangshi", "yiluowan", "langtou", 1, 2),
            ("一群蚊子", "细，多，吵。", "danzhu", "xiangjiaopi", "chuancuoxie", 0, 6)])]}, ["pick", "leave"]))
    write("wild-full", base("wild", top(day=7, step=3, money=41, high=2, sky=0.88), {"options": [
        {"i": 0, "name": "一只吃撑了的鹈鹕，嘴里还含着半口", "line": "嘴里含着的那一口不肯咽，也不肯吐，就这么含着跟你压。",
         "shelf": [card(i, 920 + k, c, 3, (120, 40)) for k, (i, c) in enumerate([("dadutan", 1), ("migang", 4), ("zhuangmenmu", 7)])],
         "loot": [card("dadutan", 0, 0, 2, (90,)), card("guogai", 0, 0, 2, (70,))], "money": 12}]},
        ["fight", "leave"], full_shelf, full_bag))
    # rack
    foe_shelf = [card(i, 800 + k, c, 1, (40,)) for k, (i, c) in enumerate([("gundan", 1), ("niwanzi", 2), ("danzhu", 4), ("mopan", 5), ("shiniezi", 7)])]
    write("rack", base("rack", top(day=3, step=3, money=5, high=1, sky=0.85), {
        "foe": {"name": "晒两天", "kind": "住户", "origin": "住户", "shelf": foe_shelf,
                "planks": [{"id": "caoban", "name": "糙板", "seg": 2}], "line": "两天就下去。"},
        "planks": [{"id": "xieban", "name": "斜茬", "seg": 3}],
        "warn": ["他第 5 秒左右头一次响", "他有四件会滚的", "你最外面没有沿"]}, ["move", "bag", "sell", "merge", "fight"]))
    write("rack-past", base("rack", top(day=6, step=3, money=22, high=2, sky=0.9, name="第 2 局的你", kind="往局", hint="圆"), {
        "foe": {"name": "第 2 局的你", "kind": "往局", "origin": "你第 2 局，第六晚输给过一堆球。吞了死沉。隔代那个盖子没送。",
                "shelf": foe_shelf, "planks": [], "line": "我吞了死沉，第六晚输给球。隔代那个盖子我没送，你见着它，绕着走。"},
        "planks": [], "warn": ["他第 3 秒左右头一次响", "你捎去的长钉在他那儿"]},
        ["move", "bag", "sell", "merge", "fight"], full_shelf, full_bag))
    # battle：直接引用一份真实样本的 me/foe
    b = json.load(open(os.path.join(ROOT, "tests", "fixtures", "battles", "day3-0.json"), encoding="utf8"))
    write("battle", base("battle", top(day=3, step=3, money=b["me"]["money"], high=1, sky=0.95), {
        "me": b["me"], "foe": b["foe"], "opts": {"line": b["line"], "nails": b["nails"], "call_ticks": 10, "log": True},
        "kind": "night", "foe_name": "晒两天"}, ["next"]))
    # result ×3
    write("result", base("result", top(day=3, step=3, money=5, high=2, sky=1.0), {
        "winner": 1, "reason": "数满", "ticks": 222,
        "words": ["对面在第 22.2 秒舀满三瓢。", "没有软柿子，你会在第 19.0 秒就输。", "发条钥匙一场灌出去 9 杯，6 杯白流。"],
        "timeline": [{"t": 0, "d": 0}, {"t": 60, "d": -40}, {"t": 120, "d": 85}, {"t": 180, "d": -210}, {"t": 222, "d": -338}],
        "turns": [{"t": 120, "text": "你领先"}, {"t": 160, "text": "对面圆块滚过来"}],
        "shares": [{"uid": 1, "name": "滚蛋", "n": 5, "rings": 3, "idle": 0}, {"uid": 3, "name": "冷板凳", "n": 0, "rings": 0, "idle": 222, "idlest": True}],
        "gain": {"money": 2, "dents": [{"uid": 2, "name": "捕鼠夹", "dent": "高"}]}, "can_retry": True, "high": 2}, ["next", "retry"]))
    write("result-win", base("result", top(day=5, step=2, money=18, high=1, sky=0.6, name="一肚子", kind="住户", hint="攒"), {
        "winner": 0, "reason": "数满", "ticks": 189, "kind": "wild",
        "words": ["你在第 18.9 秒舀满三瓢。", "没有捕鼠夹，对面的圆块会滚过来三堆。", "压箱底一直没响。"],
        "timeline": [{"t": 0, "d": 0}, {"t": 189, "d": 412}], "turns": [],
        "shares": [{"uid": 11, "name": "捕鼠夹", "n": 4, "rings": 4, "idle": 0}],
        "gain": {"money": 4, "items": [card("niwanzi", 0, 0, 0, (55, 18))]}, "can_retry": False, "high": 1}, ["next"]))
    write("result-rain", base("result", top(day=8, step=3, money=30, high=2, sky=1.0, name="封口", kind="住户", hint="满"), {
        "winner": -1, "reason": "钉子没崩完", "ticks": 400, "kind": "night",
        "words": ["钉子还剩两根。", "差 140 的压力，第三根就崩了。", "没有锅盖，对面会再响三次。", "雨停了，板还是平的。"],
        "timeline": [{"t": 0, "d": 0}, {"t": 400, "d": 980}], "turns": [{"t": 280, "text": "第二根崩了"}],
        "shares": [], "gain": {}, "can_retry": True, "high": 3}, ["next", "retry"], full_shelf, full_bag))
    # night ×3
    write("night", base("night", top(day=3, step=3, money=5, high=1, sky=1.0), {
        "gains": ["今晚的水：2 块", "每晚的进账：5 块", "没花的钱：压板 1 块"], "events": ["捕鼠夹添了一道凹痕「高」"],
        "tomorrow": "明天第四天，架子多一格，换件开了。"}, ["next"]))
    write("night-long", base("night", top(day=6, step=3, money=41, high=2, sky=1.0), {
        "gains": ["今晚的水：0 块", "每晚的进账：7 块", "存钱罐：+2 块", "铁公鸡：+3 块", "大沙发：利息 4 块"],
        "events": ["一包长钉过期了，长死在压箱底肚里", "冷板凳和捕鼠夹挨满三晚，各添一道「挨」", "奖杯送到了，隔代回了一件锅盖", "垫子明早报“今天第一场”"],
        "tomorrow": "明天第七天。封口要来谈条件。今天傍晚看你帮了谁这条已经过了。"}, ["next"], full_shelf, full_bag))
    write("night-first", base("night", top(day=1, step=3, money=3, high=0, sky=1.0), {
        "gains": ["今晚的水：3 块", "每晚的进账：4 块"], "events": [], "tomorrow": "明天第二天，可以升档了，也会遇到板材。"}, ["next"]))
    # end
    write("end", base("end", top(day=8, step=3, money=30, high=1, sky=1.0), {
        "kind": "动了一下", "stage": "钉子崩了一板面。封口那头翘上去，翘老高，一声不吭。",
        "lines": [{"who": "垫子", "text": "动了。差半块。"}, {"who": "你", "text": "走路真好听。"}],
        "pick": [{"i": k, "uid": c["uid"], "name": c["name"]} for k, c in enumerate(full_shelf["items"])],
        "stats": {"nights_won": 6, "nights_lost": 2, "items_seen": 74, "money_spent": 121, "rings": 412}},
        ["pick"], full_shelf, full_bag))
    write("end-high", base("end", top(day=5, step=3, money=7, high=3, sky=1.0), {
        "kind": "先住下", "stage": "借你的那半块板收回去了，有人等着凑数。",
        "lines": [{"who": "晒两天", "text": "临时的。晒两天就下去。"}], "pick": [],
        "stats": {"nights_won": 2, "nights_lost": 3, "items_seen": 41, "money_spent": 52, "rings": 203}}, ["next"]))
    print("写了", len(os.listdir(OUT)), "份")


if __name__ == "__main__":
    main()
