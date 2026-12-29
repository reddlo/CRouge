extends RefCounted
## 头几天只给简单的（主人 12-26「看不懂」，统筹 12-27）：商店、事件、路边战斗的货按天限难度档。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	for f in get_method_list().map(func(m): return str(m["name"])).filter(func(n): return n.begins_with("p_")):
		call(f)


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "难度档 " + what)


func p_max_level_table() -> void:
	var want := {1: [0, 0, 1, 1, 2, 2], 2: [0, 1, 1, 2, 2, 2], 3: [2, 2, 2, 2, 2, 2]}
	var bad: Array = []
	for run in want:
		for d in 6:
			var lv := RunLevels.max_level({"run_no": run, "day": d + 1})
			if lv != int(want[run][d]):
				bad.append("第%d局第%d天 %d" % [run, d + 1, lv])
	ok(bad.is_empty(), "每局每天允许到第几档 %s" % str(bad))


## 两百个种子，第一局、第二局头三天：每家商店、货郎、路边战斗的战利品、事件给的物品都在允许的档里，没有空店；
## 三天里见到的货不止同几件。
func p_two_hundred_seeds() -> void:
	var bad: Array = []
	var empty := 0
	var small_variety := 0
	for seed in 200:
		for run in [1, 2]:
			var s := RunFlow.new_run(3000 + seed, "plain", 0, {"runs": run - 1})
			var seen := {}
			for day in [1, 2, 3]:
				var st: Dictionary = s.duplicate(true)
				st["day"] = day
				var cap := RunLevels.max_level(st)
				var goods := RunPool.roll_goods(st, RunEconomy.shop_goods_count(st))
				if goods.is_empty():
					empty += 1
				var loot := RunPool.roll_loot(st, "")
				var n0: int = st["shelf"].size() + st["bag"].size()
				RunGain.gain(st, {"tier": "today"})
				var got: Array = (st["shelf"] + st["bag"]).slice(n0)
				for g in goods + [loot] + got:
					seen[str(g["id"])] = true
					if RunLevels.level(str(g["id"])) > cap and not _owned(s, str(g["id"])):
						bad.append("种子%d 第%d局第%d天 %s 档%d" % [seed, run, day, g["id"], RunLevels.level(str(g["id"]))])
			if seen.size() < 8:
				small_variety += 1
	ok(bad.is_empty(), "头三天的货都在允许的档里（%d 处）：%s" % [bad.size(), "；".join(bad.slice(0, 5))])
	ok(empty == 0, "没有空店（%d 次）" % empty)
	ok(small_variety == 0, "头三天见到的货不止同几件（%d 局不到八种）" % small_variety)


func _owned(s: Dictionary, id: String) -> bool:
	return (s["shelf"] + s["bag"]).any(func(h): return str(h["id"]) == id)


## 头两天对手自己抽的阵容只用简单和一般的；预制阵容超出的列给模拟台。
func p_foes_easy() -> void:
	var bad := 0
	for seed in 60:
		var s := RunFlow.new_run(4000 + seed, "plain", 0, {"runs": 2})
		for day in [1, 2]:
			s["day"] = day
			for g in RunFoes.genes(s, "foe", 6, "", 100):
				if RunLevels.level(str(g["id"])) > 1:
					bad += 1
	ok(bad == 0, "头两天对手抽的阵容只有简单和一般（%d 件超出）" % bad)
	var off := RunLevels.foe_offenders()
	if not off.is_empty():
		print("  （头两天预制阵容里复杂的物品，交模拟台换：%d 处，例 %s）" % [off.size(), "；".join(off.slice(0, 3))])
	ok(true, "预制阵容超出的列得出来（%d 处）" % off.size())


## 清早教新东西那天商店里有一件能马上试的：第二天有和手里同名同级的；第三天有能装下小物品的大件。
func p_teach_day_shop() -> void:
	var miss2 := 0
	var miss3 := 0
	for seed in 100:
		var s := RunFlow.new_run(5000 + seed, "plain", 0, {})
		s["day"] = 2
		var g2 := RunPool.roll_goods(s, 5)
		var mine: Array = s["shelf"] + s["bag"]
		if not g2.any(func(g): return mine.any(func(h): return str(h["id"]) == str(g["id"]) and int(h["tier"]) == int(g["tier"]))):
			miss2 += 1
		s["day"] = 3
		var g3 := RunPool.roll_goods(s, 5)
		if not g3.any(func(g): return RunPool.can_hold(str(g["id"]))):
			miss3 += 1
	ok(miss2 == 0, "教合成那天商店里有同名同级的（缺 %d 次）" % miss2)
	ok(miss3 == 0, "教放进去那天商店里有能装的大件（缺 %d 次）" % miss3)


## 直接对 data/items_level.json：名单里每件的档位和游戏里用的一样（不拿 RunLevels.level 自己对自己）。
func p_matches_json() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items_level.json"))
	var table: Dictionary = d.get("level", {})
	var words := {"简单": 0, "一般": 1, "复杂": 2}
	var bad: Array = []
	for id in table:
		if not RunData.items().has(str(id)):
			continue  # 白板占位（data/blanks.json）不在物品表里
		if RunLevels.level(str(id)) != int(words[str(table[id])]):
			bad.append("%s：名单%s 游戏当%d" % [id, table[id], RunLevels.level(str(id))])
	ok(table.size() > 100 and bad.is_empty(), "档位和 items_level.json 一致（%d 件，%d 处不一致）：%s" % [table.size(), bad.size(), "；".join(bad.slice(0, 4))])
	var solo: Dictionary = d.get("solo", {})
	var bad2: Array = []
	for id in solo:
		if RunLevels.solo(str(id)) != bool(solo[id]):
			bad2.append(str(id))
	ok(bad2.is_empty(), "solo 和名单一致（%d 处不一致）" % bad2.size())


## 头三天实际出货按名单统计：每档占多少（印出来），超出允许档的 0 件，空店 0。
func p_first_days_by_json() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items_level.json"))
	var table: Dictionary = d.get("level", {})
	var words := {"简单": 0, "一般": 1, "复杂": 2}
	var rows: Array = []
	var over := 0
	var empty := 0
	for run in [1, 2]:
		for day in [1, 2, 3]:
			var cnt := [0, 0, 0]
			for seed in 200:
				var s := RunFlow.new_run(3000 + seed, "plain", 0, {"runs": run - 1})
				s["day"] = day
				var goods := RunPool.roll_goods(s, RunEconomy.shop_goods_count(s))
				if goods.is_empty():
					empty += 1
				var cap := RunLevels.max_level(s)
				for g in goods:
					var lv := int(words.get(str(table.get(str(g["id"]), "一般")), 1))
					cnt[lv] += 1
					if lv > cap and not (s["shelf"] + s["bag"]).any(func(h): return str(h["id"]) == str(g["id"])):
						over += 1
			var tot := maxi(1, cnt[0] + cnt[1] + cnt[2])
			rows.append("第%d局第%d天：简单 %d%%、一般 %d%%、复杂 %d%%" % [run, day, 100 * cnt[0] / tot, 100 * cnt[1] / tot, 100 * cnt[2] / tot])
	print("  （按 items_level.json 统计头三天出货）" + "；".join(rows))
	ok(over == 0, "头三天出货超出允许档的（按名单）%d 件" % over)
	ok(empty == 0, "头三天空店 %d 次" % empty)
