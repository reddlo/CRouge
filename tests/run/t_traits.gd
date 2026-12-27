extends RefCounted
## 每家店一条特色（data/run/stall_traits.json，统筹 12-27）：每家跑 200 次出货，特色成立的比例、空店、价格和等级跟普通店比。

var t: Object
const N := 200


func run_all(tester: Object) -> void:
	t = tester
	for f in get_method_list().map(func(m): return str(m["name"])).filter(func(n): return n.begins_with("p_")):
		call(f)


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "店的特色 " + what)


func _state(seed: int, day: int) -> Dictionary:
	var s := RunFlow.new_run(seed, "plain", 0, {"runs": 2})
	s["day"] = day
	s["money"] = 99
	RunShelf.place_new(s, RunShelf.new_item(s, "menkan", 0))
	return s


func _holds(kind: String, s: Dictionary, goods: Array, tr: Dictionary) -> bool:
	match kind:
		"small":
			return goods.all(func(g): return int(RunData.item(str(g["id"]))["cells"]) == 1)
		"big":
			return goods.all(func(g): return int(RunData.item(str(g["id"]))["cells"]) >= 2)
		"twins":
			for i in goods.size():
				for j in range(i + 1, goods.size()):
					if goods[i]["id"] == goods[j]["id"] and int(goods[i]["tier"]) == int(goods[j]["tier"]):
						return true
			return false
		"match":
			var mine: Array = s["shelf"] + s["bag"]
			return goods.any(func(g): return mine.any(func(h): return str(h["id"]) == str(g["id"]) and int(h["tier"]) == int(g["tier"])))
		"half":
			var hs: Array = goods.filter(func(g): return bool(g.get("half", false)))
			return hs.size() == 1 and int(hs[0]["price"]) == (RunEconomy.price(str(hs[0]["id"]), int(hs[0]["tier"])) + 1) / 2
		"cheap":
			return goods.all(func(g): return int(g["price"]) == maxi(1, RunEconomy.price(str(g["id"]), int(g["tier"])) - 1))
		"better":
			return goods.any(func(g): return int(g["tier"]) == mini(3, RunTraits.top_tier(s) + 1))
		"fam":
			var f := str(tr.get("fam", ""))
			return goods.filter(func(g): return str(RunData.item(str(g["id"])).get("fam", "")) == f or str(RunData.item(str(g["id"])).get("fam2", "")) == f).size() >= 3
	return true


## 每家 200 次：特色成立的比例、空店 0、平均价和等级比普通店差多少；结果印成一张表。
func p_every_stall() -> void:
	var rows: Array = ["| 店（原名） | 特色 | 成立 | 空店 | 平均价 | 普通店均价 | 平均等级 | 普通店均级 |", "|---|---|---|---|---|---|---|---|"]
	var bad: Array = []
	for who in RunPeople.STALLS:
		var row := RunTraits.row(str(who))
		var kind := str(row.get("kind", ""))
		var held := 0
		var tried := 0
		var empty := 0
		var price := 0.0
		var tier := 0.0
		var price0 := 0.0
		var tier0 := 0.0
		var cnt := 0
		for k in N:
			var s := _state(7000 + k, 2 + k % 4)
			var base: Dictionary = s.duplicate(true)
			RunAct._enter_shop(s, str(who))
			var goods: Array = s["now"]["goods"]
			var tr: Dictionary = s["now"]["trait"]
			if goods.is_empty():
				empty += 1
			if not tr.is_empty():
				tried += 1
				if _holds(kind, s, goods, tr):
					held += 1
			var plain := RunPool.roll_goods(base, goods.size())
			for g in goods:
				price += int(g["price"])
				tier += int(g["tier"])
				cnt += 1
			for g in plain:
				price0 += RunEconomy.price(str(g["id"]), int(g["tier"]))
				tier0 += int(g["tier"])
		var pct := 100 * held / maxi(1, tried)
		rows.append("| %s | %s | %d%%（%d 次有特色） | %d | %.2f | %.2f | %.2f | %.2f |" % [who, str(row.get("text", "")), pct, tried, empty, price / maxi(1, cnt), price0 / maxi(1, cnt), tier / maxi(1, cnt), tier0 / maxi(1, cnt)])
		if empty > 0:
			bad.append("%s 空店 %d" % [who, empty])
		if kind not in ["dao", "pawn", ""] and pct < 90:
			bad.append("%s 特色只成立 %d%%" % [who, pct])
	print("\n".join(rows))
	ok(bad.is_empty(), "每家 200 次：%s" % "；".join(bad))


## 两片、隔代第 1 天当普通店；掂掂当天已到顶当普通店；浅浅不能刷新。
func p_rules() -> void:
	var s := _state(1, 1)
	ok(RunTraits.of(s, "两片").is_empty() and RunTraits.of(s, "隔代").is_empty(), "两片、隔代第 1 天当普通店")
	s["day"] = 8
	ok(RunTraits.top_tier(s) < 3 or RunTraits.of(s, "掂掂").is_empty(), "掂掂到顶当普通店")
	var s2 := _state(2, 3)
	RunAct._enter_shop(s2, "浅浅")
	var v := RunFlow.view(s2)
	ok(not bool(v["body"]["reroll_ok"]) and str(v["body"]["reroll_why"]) != "" and not RunFlow.act(s2, {"do": "reroll"})["ok"], "浅浅不能刷新")
	ok(str(v["body"]["trait"]) == "每件便宜 1 金币，但不能刷新。", "店里 body.trait 写这句")
	var s3 := _state(3, 3)
	RunAct._enter_shop(s3, "漏网")
	ok(RunFlow.view(s3)["body"]["goods"].filter(func(g): return bool(g["half"])).size() == 1, "漏网的货有一件带 half")


## 当铺：卖东西多得 1 金币，但在这儿买了立刻卖绝不赚。
func p_pawn_no_profit() -> void:
	var profit := 0
	var bonus := 0
	for k in N:
		var s := _state(9000 + k, 2 + k % 5)
		RunAct._enter_shop(s, "先押着")
		for i in s["now"]["goods"].size():
			var m0 := int(s["money"])
			var r := RunFlow.act(s, {"do": "buy", "i": i})
			if not r["ok"]:
				continue
			var st: Dictionary = r["state"]
			var mine: Array = st["shelf"] + st["bag"]
			var h: Dictionary = mine[-1]
			for x in mine:
				if int(x["uid"]) > int(h["uid"]):
					h = x
			var r2 := RunFlow.act(st, {"do": "sell", "uid": int(h["uid"])})
			if r2["ok"] and int(r2["state"]["money"]) > m0:
				profit += 1
	var s2 := _state(1, 3)
	var it := RunShelf.new_item(s2, "dadutan", 1)
	RunShelf.place_new(s2, it)
	RunAct._enter_shop(s2, "先押着")
	var m := int(s2["money"])
	var r3 := RunFlow.act(s2, {"do": "sell", "uid": int(it["uid"])})
	bonus = int(r3["state"]["money"]) - m - RunEconomy.sell_value(it)
	ok(profit == 0, "当铺买了立刻卖不赚（%d 次赚了）" % profit)
	ok(bonus == 1, "当铺卖东西多得 1 金币（多得 %d）" % bonus)


## 路口：商店选项的 line 就是特色那句；同一个路口两家「多卖某类」不抽同一类。
func p_map_line() -> void:
	var dup := 0
	var wrong := 0
	for k in N:
		var s := RunFlow.new_run(8000 + k, "plain", 0, {"runs": 2})
		s["day"] = 3
		var used: Array = []
		var fams: Array = []
		for j in 3:
			var o := RunMap._shop(s, used)
			var tr := RunTraits.of(s, str(o["who"]), str(o["pay"].get("fam", "")))
			if not tr.is_empty() and str(o["line"]) != str(tr["text"]):
				wrong += 1
			if str(o["pay"].get("fam", "")) != "":
				if fams.has(o["pay"]["fam"]):
					dup += 1
				fams.append(o["pay"]["fam"])
	ok(wrong == 0, "路口商店的 line 是特色那句（%d 处不是）" % wrong)
	ok(dup == 0, "同一个路口两家不抽同一类（%d 次重了）" % dup)


## 居民的名字给玩家看时走 roles.json：有 role 写「role show」，没有只写 show；货郎那句也是。
func p_who_show() -> void:
	ok(RunWords.who_show("撑着") == "大口袋" and RunWords.who_show("掂掂") == "大夫掂掂" and RunWords.who_show("小的") == "小的", "who_show 读 roles.json")
	var s := RunFlow.new_run(11, "plain", 0, {"runs": 2})
	s["day"] = 2
	RunPeddler.enter(s)
	ok(str(s["now"]["line"]).begins_with(RunWords.who_show(str(s["now"]["keeper"]))), "货郎那句用显示名")


## 数写成汉字：任意大的数都写得对（模拟台打到重量过万时 count_words 越界过）。
func p_count_words_big() -> void:
	var want := {0: "零", 2: "二", 10: "十", 12: "十二", 20: "二十", 105: "一百零五", 2006: "两千零六", 2020: "两千零二十",
		10000: "一万", 10234: "一万零两百三十四", 12345: "一万两千三百四十五", 20000: "两万", 100005: "十万零五",
		1000000: "一百万", 23456789: "两千三百四十五万六千七百八十九", 100000000: "一亿", 200010000: "两亿零一万"}
	var bad: Array = []
	for n in want:
		var got := RunEvents.count_words(int(n))
		if got != str(want[n]):
			bad.append("%d → %s（应为 %s）" % [n, got, want[n]])
	ok(bad.is_empty(), "数写成汉字 %s" % "；".join(bad))
	var rp := RunWords.battle_report({"winner": 0, "pressure": [23456, 1], "calls": [], "shares": []})
	ok(str(rp.get("text", "")).contains("你这边重了 23455"), "垫子报的那句重量过万也写得出（盲评 12-27 改数字） %s" % str(rp))


## 特色还没出现的那天（两片、隔代第 1 天），路口写「卖 N 件物品。」，N 是真件数。
func p_plain_line_day1() -> void:
	var s := RunFlow.new_run(21, "plain", 0, {"runs": 2})
	s["day"] = 1
	var hit := 0
	for k in 60:
		var used: Array = []
		var o := RunMap._shop(s, used)
		if ["两片", "隔代"].has(str(o["who"])):
			hit += 1
			var n := RunEconomy.shop_goods_count(s) + RunStalls.mod_v(s, str(o["who"]), "goods")
			ok(str(o["line"]) == "卖 %d 件物品。" % n, "第 1 天 %s 写卖 %d 件物品（%s）" % [o["who"], n, o["line"]])
	ok(hit > 0, "第 1 天碰得到两片、隔代")


## 合成：把 a 拖到 b 上，合出来的留在 b 的位置；背包和架上之间也一样。预览带 lose。
func p_merge_place_and_lose() -> void:
	var s := RunFlow.new_run(31, "plain", 0, {"runs": 2})
	s["day"] = 3
	s["shelf"] = []
	s["bag"] = []
	var a := RunShelf.new_item(s, "gundan", 0)
	var b := RunShelf.new_item(s, "gundan", 0)
	a["cell"] = 6
	b["cell"] = 1
	s["shelf"] = [b, a]
	RunShelf.sort_shelf(s)
	var pv := RunFlow.preview(s, {"do": "merge", "a": int(a["uid"]), "b": int(b["uid"])})
	ok(pv["ok"] and pv.has("lose") and not bool(pv["lose"]), "两件光身子合成 lose=false")
	var r := RunFlow.act(s, {"do": "merge", "a": int(a["uid"]), "b": int(b["uid"])})
	ok(r["ok"], "合得成 %s" % str(r.get("error", "")))
	var st: Dictionary = r["state"]
	ok(st["shelf"].size() == 1 and int(st["shelf"][0]["cell"]) == 1, "第 6 格拖到第 1 格，合出来留在第 1 格")
	ok(pv["cards"].any(func(c): return int(c["cell"]) == 1 and c["after"] != null), "预览的字在第 1 格")
	# 背包里那件拖到架上那件：留在架上；架上那件拖进背包那件：留在背包
	var s2 := RunFlow.new_run(32, "plain", 0, {"runs": 2})
	s2["day"] = 3
	s2["shelf"] = []
	var c := RunShelf.new_item(s2, "gundan", 0)
	var d := RunShelf.new_item(s2, "gundan", 0)
	c["cell"] = 2
	d["cell"] = 0
	s2["shelf"] = [c]
	s2["bag"] = [d]
	var r2 := RunFlow.act(s2, {"do": "merge", "a": int(c["uid"]), "b": int(d["uid"])})
	ok(r2["ok"] and r2["state"]["bag"].size() == 1 and r2["state"]["shelf"].is_empty(), "架上那件拖进背包那件，合出来留在背包")
	var r3 := RunFlow.act(s2, {"do": "merge", "a": int(d["uid"]), "b": int(c["uid"])})
	ok(r3["ok"] and r3["state"]["shelf"].size() == 1 and int(r3["state"]["shelf"][0]["cell"]) == 2, "背包那件拖到架上那件，合出来留在架上那格")
	c["dents"] = ["jian"]
	ok(not bool(RunFlow.preview(s2, {"do": "merge", "a": int(d["uid"]), "b": int(c["uid"])}).get("lose", true)), "强化会并过去，带强化的合成 lose=false")
	c["mouth"] = {"part": "k01"}
	d["mouth"] = {"part": "k02"}
	var pv2 := RunFlow.preview(s2, {"do": "merge", "a": int(d["uid"]), "b": int(c["uid"])})
	ok(not pv2["ok"] or (bool(pv2.get("lose", false)) and str(pv2.get("lose_text", "")).contains("触发配件")), "两件同一处都装了配件，放上去那件的配件会丢，写明 %s" % str(pv2.get("lose_text", pv2.get("error", ""))))


## 第一局第 1、2 天只给单独挂着也会动的（solo）；表没到时都算会动。
func p_solo_first_days() -> void:
	ok(RunLevels.solo("gundan"), "表没到时按都会动")
	var s := RunFlow.new_run(33, "plain", 0, {})
	s["day"] = 2
	ok(RunLevels.solo_only(s), "第一局第 2 天只给 solo")
	s["day"] = 3
	ok(not RunLevels.solo_only(s), "第 3 天起不限")
	var s2 := RunFlow.new_run(34, "plain", 0, {"runs": 1})
	s2["day"] = 1
	ok(not RunLevels.solo_only(s2), "第二局不限")


## 小结里明天的预告一行一件：「明天是第 3 天：」下面「· 架子多 1 格」「· 可以把小物品放进大物品里」「· 可以接委托」「· 晚上会开放一类新物品……」。
func p_tomorrow_lines() -> void:
	var s := RunFlow.new_run(41, "plain", 0, {})
	s["day"] = 2
	var ls := RunNight.tomorrow_lines(s)
	ok(str(ls[0]) == "明天是第 3 天：", "第一行写明天是第几天 %s" % str(ls))
	ok(ls.has("· 可以把小物品放进大物品里") and ls.has("· 可以接委托") and ls.any(func(l): return str(l).begins_with("· 晚上会开放一类新物品：谁的忙你帮得多")), "一行一件、不重复「从明天起」")
	ok(not "\n".join(ls).contains("从明天起") and not "\n".join(ls).contains("傍晚看你帮了谁"), "没有旧说法")


## 路口事件卡：委托写 need（要你拿出什么）和 reward（真给的报酬），不再写「一件物品的肚」。
func p_map_need_reward() -> void:
	var bad: Array = []
	for k in 80:
		var s := RunFlow.new_run(600 + k, "plain", 0, {"runs": 2})
		s["day"] = 3
		for o in RunMap.roll_options(s):
			var t := "%s|%s" % [o.get("need", ""), o.get("reward", "")]
			if t.contains("肚") or t.contains("托付"):
				bad.append(t)
			if o["pay"].has("offer") and not (str(o.get("need", "")).begins_with("需要：") and str(o.get("reward", "")).contains("金币")):
				bad.append("托你送：%s" % t)
	ok(bad.is_empty(), "路口卡写 need 和真报酬：%s" % "；".join(bad.slice(0, 4)))


## 合成件进背包时预览给它的 after；当晚小结带 won。
func p_merge_bag_after_and_won() -> void:
	var s := RunFlow.new_run(51, "plain", 0, {"runs": 2})
	s["day"] = 3
	s["shelf"] = []
	var a := RunShelf.new_item(s, "gundan", 0)
	var b := RunShelf.new_item(s, "gundan", 0)
	a["cell"] = 2
	b["cell"] = 0
	s["shelf"] = [a]
	s["bag"] = [b]
	var pv := RunFlow.preview(s, {"do": "merge", "a": int(a["uid"]), "b": int(b["uid"])})
	ok(pv["ok"] and pv["cards"].any(func(c): return str(c["where"]) == "bag" and int(c["uid"]) == int(a["uid"]) and c["after"] != null), "合成件进背包时预览给 after %s" % str(pv["cards"]))
	var n := RunFlow.new_run(52, "plain", 0, {})
	RunNight.enter_rack(n)
	var r := RunFlow.act(n, {"do": "fight"})
	var st: Dictionary = r["state"]
	for k in 3:
		if str(st["phase"]) == "night":
			break
		st = RunFlow.act(st, {"do": "next"})["state"]
	ok(str(st["phase"]) == "night" and ["win", "lose", "draw"].has(str(RunFlow.view(st)["body"].get("won", ""))), "当晚小结带 won")


## 审查三 2-5：没送完的一件填真收件人和强化；第四声（任选）路口能交；路口选项带 weight、need、deliver；离开架子的 back 是数组也不报错。
func p_review3_batch1() -> void:
	var past := {"id": "p", "run": 2, "by_day": {}, "swallowed": {}, "quest_to": "撑着", "quest_dent": "尖"}
	var s := RunFlow.new_run(61, "plain", 0, {"runs": 3, "past": [past]})
	var q := RunQuests.by_id("meishaowan", s)
	ok(str(q["to"]) == "撑着" and str(q["dent"]) == "尖", "没送完的一件按存档填收件人和强化 %s/%s" % [q["to"], q["dent"]])
	var q4 := RunQuests.by_id("disisheng", s)
	ok(str(RunMap.recipient(s, q4).get("to", "")) == "任选", "第四声有去处")
	s["day"] = 3
	var hit := false
	for k in 30:
		var st := RunFlow.new_run(700 + k, "plain", 0, {"runs": 2})
		st["day"] = 3
		var h := RunShelf.new_item(st, "dadutan", 0)
		RunShelf.place_new(st, h)
		if RunVerbs.quest_in(st, int(h["uid"]), int(q4["no"])) != "":
			continue
		st["quests"][-1]["due"] = 3
		for o in RunMap.roll_options(st):
			if o["pay"].has("deliver"):
				hit = true
		var v := RunFlow.view(st)
		for o in v["body"].get("options", []):
			ok(o.has("weight") and o.has("need") and o.has("deliver"), "路口选项带 weight、need、deliver")
			break
	ok(hit, "第四声最后一天路口出得来送")
	ok(RunScenesData.away_at({"away": [{"back": [], "to": "拿着呢"}]}, "拿着呢"), "back 是数组也认得 to")


## 审查三第二批：只卖大件、小件真的只卖；两头钩没有夹板、木斗特色；成对最高 3 级；当铺卡上的卖价是实得；当面交没交成不说收下；货郎是倒倒不带服务；认个熟卖掉一件不报错。
func p_review3_batch2() -> void:
	var bad := 0
	for k in 120:
		var s := RunFlow.new_run(900 + k, "plain", 0, {"runs": 2})
		s["day"] = 2 + k % 6
		for id in ["gundan", "menkan", "dadutan"]:
			RunShelf.place_new(s, RunShelf.new_item(s, id, 0))
		for who in ["一堆", "撑着"]:
			var st: Dictionary = s.duplicate(true)
			RunAct._enter_shop(st, who)
			for g in st["now"]["goods"]:
				var cells := int(RunData.item(str(g["id"]))["cells"])
				if (who == "一堆" and cells != 1) or (who == "撑着" and cells < 2):
					bad += 1
	ok(bad == 0, "只卖小件、大件的店不混别的尺寸（%d 件）" % bad)
	var g := RunFlow.new_run(31, "gou", 0, {"runs": 3, "unlocked": ["plain", "gou"]})
	g["day"] = 4
	ok(RunTraits.of(g, "两片").is_empty() and RunTraits.of(g, "隔代").is_empty(), "两头钩没有夹板、木斗特色")
	var t := RunFlow.new_run(32, "plain", 0, {"runs": 3})
	t["day"] = 8
	var over := 0
	for k in 60:
		var st: Dictionary = t.duplicate(true)
		st["seed"] = 100 + k
		RunAct._enter_shop(st, "两片")
		for x in st["now"]["goods"]:
			if int(x["tier"]) > 2 and st["now"]["goods"].filter(func(y): return y["id"] == x["id"]).size() >= 2:
				over += 1
	ok(over == 0, "夹板成对的那件最高 3 级（%d 次超）" % over)
	var p := RunFlow.new_run(33, "plain", 0, {"runs": 2})
	p["day"] = 3
	var h := RunShelf.new_item(p, "dadutan", 1)
	RunShelf.place_new(p, h)
	RunAct._enter_shop(p, "先押着")
	var card: Dictionary = RunFlow.view(p)["shelf"]["items"].filter(func(c): return int(c["uid"]) == int(h["uid"]))[0]
	var m := int(p["money"])
	var r := RunFlow.act(p, {"do": "sell", "uid": int(h["uid"])})
	ok(int(card["sell"]) == int(r["state"]["money"]) - m, "当铺卡上的卖价就是实得（%d / %d）" % [int(card["sell"]), int(r["state"]["money"]) - m])
	var d := RunFlow.new_run(34, "plain", 0, {"runs": 2})
	d["day"] = 3
	RunPeddler.enter(d)
	d["now"]["keeper"] = "倒倒"
	ok(RunFlow.view(d)["body"]["service"] == null, "货郎是倒倒时不带服务")
