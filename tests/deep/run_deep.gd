extends SceneTree
## 深查四：一局骨架里定死的几条（不靠随机）。
##   godot --headless --path . -s tests/deep/run_deep.gd
## 有没过的退出码 1。

var fails: Array[String] = []
var count := 0


func _init() -> void:
	for name: String in ["main_number", "rack_deliver_no_farm", "copy_text_no_leftover", "fixed_numbers_say_level"]:
		var before := fails.size()
		call(name)
		print("%s %s" % ["过" if fails.size() == before else "没过", name])
	for f: String in fails:
		print("失败：", f)
	print("骨架深查 %d 条，失败 %d 条" % [count, fails.size()])
	quit(1 if not fails.is_empty() else 0)


func ok(cond: bool, what: String) -> void:
	count += 1
	if not cond:
		fails.append(what)


func _state(day: int = 4) -> Dictionary:
	var s := RunFlow.new_run(7, "plain", 0, {"runs": 9})
	s["day"] = day
	s["shelf"] = []
	s["bag"] = []
	return s


## 预览里「现在／之后」两张卡右上角的主数：架上的、背包里的都得是卡上写的那个重量，不是空着，更不是 0。
func main_number() -> void:
	var s := _state()
	var a := RunShelf.new_item(s, "gundan", 0)
	a["cell"] = 1
	s["shelf"].append(a)
	var b := RunShelf.new_item(s, "gundan", 0)
	var c := RunShelf.new_item(s, "gundan", 0)
	s["bag"].append(b)
	s["bag"].append(c)
	var card: Dictionary = RunLive.cards(s)[0]
	var want := RegEx.create_from_string("重 ([0-9]+) 的").search(str(card["says"][0]["text"])).get_string(1).to_int()
	ok(int(card["n"]) == want, "架上那张的主数 %d，卡上写的是 %d" % [int(card["n"]), want])
	var bagged: Dictionary = RunLive.static_card(b)
	ok(int(bagged["n"]) == want, "背包那张的主数 %d，卡上写的是 %d" % [int(bagged["n"]), want])
	var p := RunLive.preview(s, {"do": "merge", "a": int(a["uid"]), "b": int(b["uid"])})
	ok(bool(p["ok"]), "合成预览算得出")
	for row in p["cards"]:
		for k in ["now", "after"]:
			if row[k] is Dictionary:
				ok(int(row[k]["n"]) != 0, "预览卡（%s，%s）主数不是 0" % [row.get("where", ""), k])
	# 没有数的卡（纯改规则的）给 -1，界面不画
	ok(PhraseLive.main_number([{"on": "战斗开始时：封住对面的物品。", "do": ""}]) == -1, "没有数的句子主数是 -1")
	ok(PhraseLive.main_number([{"on": "每 3 秒：放一个重 30 的圆球。", "do": ""}]) == 30, "主数取冒号后面的头一个数，不取秒数")


## 傍晚「当面交」再选「先不交」，能来回点。每点一回都算「又见了这位一面」的话，
## 「每见一面给 1 金币」的那条后续（二十比二十里往两排中间一站）就成了刷钱的口子。一晚最多算见一面。
func rack_deliver_no_farm() -> void:
	var s := _state(4)
	if not s["cast"].has("一堆"):
		s["cast"].append("一堆")
	RunPeople.ensure(s, "一堆")["here"] = true
	var h := RunShelf.new_item(s, "gundan", 0)
	h["cell"] = 1
	s["shelf"].append(h)
	var qn := 0
	for q in RunData.get_all()["quests"].values():
		if str(q.get("to", "")) == "一堆":
			qn = int(q["n"])
	ok(qn > 0, "有一份送给豆子的委托")
	ok(RunVerbs.quest_in(s, int(h["uid"]), qn) == "", "委托装进木蛋")
	RunLater.add(s, {"after": "meet:一堆", "until": "run_end", "do": [{"money": 1}]}, {}, "yidui_twenty")
	s["tonight"]["kind"] = "住户"
	s["tonight"]["name"] = "一堆"
	s["phase"] = "rack"
	s["now"] = {"kind": "rack"}
	s["notes"] = []
	s["says"] = []
	var money0 := int(s["money"])
	var rounds := 0
	for k in 6:
		var v := RunFlow.view(s)
		if not v["can"].has("deliver") or v["body"]["deliver"].is_empty():
			break
		var r := RunFlow.act(s, {"do": "deliver", "uid": int(v["body"]["deliver"][0]["uid"])})
		if not r["ok"]:
			break
		s = r["state"]
		var cs: Array = RunFlow.view(s)["body"]["choices"]
		r = RunFlow.act(s, {"do": "choose", "i": int(cs[-1]["i"])})   # 最后一项是「先不交，以后再送」
		s = r["state"]
		for n in 3:
			if str(s["phase"]) == "event":
				s = RunFlow.act(s, {"do": "next"})["state"]
		if str(s["phase"]) != "rack":
			break
		rounds += 1
	ok(rounds == 6, "当面交又不交，来回了 %d 回" % rounds)
	ok(not s["quests"].is_empty(), "委托还在手里")
	ok(int(s["money"]) - money0 <= 1, "来回六回，钱只多了 %d（一晚最多算见一面，给 1）" % (int(s["money"]) - money0))


## 复制别人效果的那句话，是拿「上一张拼过的卡」剩下的上下文拼的（等级、格数、落在哪）：
## 上一张是木板，就多出「在这一段」；上一张是别的等级，泥巴、秒数会按那一级算。同一副架子，不管之前拼过什么，字都得一样。
func copy_text_no_leftover() -> void:
	var tried := 0
	var bad: Array = []
	var plank_side := {"cells": 9, "items": [{"id": "gundan", "tier": 0, "cell": 1}],
		"planks": preload("res://src/systems/planks.gd").lay([{"id": "jianban", "seg": 2}], 6, RunSys.db())}
	for id in RunData.items():
		var it: Dictionary = RunData.items()[id]
		if not RunData.usable(str(id)) or not (JSON.stringify(it.get("abil", [])) + JSON.stringify(it.get("star", {}))).contains("\"copy\""):
			continue
		for tier in [0, 3]:
			for mate in ["nipen", "doujia", "gundan"]:
				var s := _state(8)
				var cell := 1
				for pair in [[str(id), tier], [mate, 2], ["gundan", 1]]:
					var h := RunShelf.new_item(s, str(pair[0]), int(pair[1]))
					h["cell"] = cell
					cell += RunShelf.cells_of(h)
					s["shelf"].append(h)
				var side := RunFoes.my_side(s)
				var texts := func() -> String:
					return JSON.stringify(PhraseLive.side_cards(side).map(func(c): return c.get("says", []).map(func(l): return l["text"])))
				PhraseLive.side_cards(plank_side)                                                          # 上一张是木板
				var one: String = texts.call()
				PhraseLive.side_cards({"cells": 9, "items": [{"id": "liangdun", "tier": 0, "cell": 1}]})   # 上一张是三格 1 级
				var two: String = texts.call()
				tried += 1
				if one != two:
					bad.append("%s %d 级配%s" % [it["name"], tier + 1, RunData.item(mate)["name"]])
	ok(tried >= 12, "试了 %d 副带复制的架子" % tried)
	ok(bad.is_empty(), "同一副架子，之前拼过别的卡，字就不一样：%d 副（%s）" % [bad.size(), "、".join(bad.slice(0, 8))])


## 配件和强化的说明里写死的数（复制 40%、60%，停 2 秒）在规则里是跟物品等级涨的：2 级的右学垫真复制 50%。
## 说明要么不写死数，要么写明是 1 级时的数；这里拿实算的卡对：1 级对得上说明里的数，4 级的比它大。
func fixed_numbers_say_level() -> void:
	var db := RunSys.db()
	for id in ["c08", "c21", "c20"]:
		ok(str(db["parts"][id]["text"]).contains("1 级时"), "配件 %s 的说明写明那是 1 级时的数：%s" % [id, db["parts"][id]["text"]])
	for id in ["kongxiang", "zhaozhe"]:
		ok(str(db["dents"][id]["text"]).contains("1 级时"), "强化 %s 的说明写明那是 1 级时的数：%s" % [id, db["dents"][id]["text"]])
	var pct := {}
	for tier in [0, 3]:
		var s := _state(6)
		var a := RunShelf.new_item(s, "gundan", tier)
		a["cell"] = 1
		a["lining"] = "c21"
		var b := RunShelf.new_item(s, "gundan", 0)
		b["cell"] = 2
		s["shelf"] = [a, b]
		var text := ""
		for l in RunLive.cards(s)[0]["says"]:
			text += str(l["text"])
		var m := RegEx.create_from_string("（([0-9]+)% 效果").search(text)
		pct[tier] = int(m.get_string(1)) if m != null else -1
	ok(pct[0] == 40, "1 级木蛋装右学垫，卡上实算复制 %d%%（说明写 1 级时 40%%）" % pct[0])
	ok(pct[3] > pct[0], "4 级的复制得更多（%d%%）" % pct[3])
