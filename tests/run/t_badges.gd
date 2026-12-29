extends RefCounted
## 卡头小标签（第五轮试玩）：一直有的本事不占正文行，商店、背包、架上、对手卡、图鉴都从 RunCards.card 拿到同一组标签，
## 正文最多三行，标签不超过六个字、都有名词解释。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	for f in get_method_list().map(func(m): return str(m["name"])).filter(func(n): return n.begins_with("p_")):
		call(f)


func p_badge_not_in_body() -> void:
	var c := RunCards.card({"uid": 0, "id": "chenweng", "tier": 3, "cell": 0})
	var texts: Array = c.get("says", []).map(func(x): return str(x["text"]))
	t.ok(c.get("badges", []).any(func(b): return str(b["text"]) == "No Slow"), "沉瓮 4 级卡头有「不会被减速」：%s" % str(c.get("badges")))
	t.ok(not "".join(texts).contains("不会被减速"), "正文里不再写「不会被减速」：%s" % str(texts))
	t.ok(texts.size() <= 3, "沉瓮 4 级正文最多三行：%d" % texts.size())


func p_all_cards_three_lines_and_short_badges() -> void:
	var terms: Dictionary = RunData.read_json("res://data/story/terms.json", {}).get("terms", {})
	var bad: Array = []
	for id in RunData.items():
		for tier in 4:
			var c := RunCards.card({"uid": 0, "id": str(id), "tier": tier, "cell": 0})
			if c.get("says", []).size() > 3:
				bad.append("%s %d 级正文 %d 行" % [id, tier + 1, c["says"].size()])
			for b in c.get("badges", []):
				if str(b["text"]).length() > 13:
					bad.append("%s 标签太长：%s" % [id, b["text"]])
				if not terms.has(str(b["key"])):
					bad.append("%s 标签「%s」没有名词解释 %s" % [id, b["text"], b["key"]])
				if not c.get("terms", []).has(str(b["key"])):
					bad.append("%s 标签「%s」的词没进卡的 terms" % [id, b["text"]])
	t.ok(bad.is_empty(), "全表卡面正文不超三行、标签短且有解释：%s" % str(bad.slice(0, 5)))
