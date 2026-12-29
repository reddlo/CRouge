extends RefCounted

const H := preload("res://tests/systems/h.gd")
const DY := preload("res://src/systems/day.gd")


func _state(shelf: Array, money: int = 10) -> Dictionary:
	return {"day": 3, "money": money, "spent": 0, "shelf": shelf, "history": []}


func test_morning_pay_flat(t) -> void:
	var s := _state([H.hand(1, "cunqianguan", 0, 1), H.hand(2, "migang", 0, 2), H.hand(3, "cunqianguan", 0, 0)])
	var n: Dictionary = DY.on(s, {"k": "night", "stats": {}})
	t.eq(n["state"]["money"], 10, "晚上只记账")
	var next: Dictionary = n["state"].duplicate(true)
	next["day"] = 4
	var m: Dictionary = DY.on(next, {"k": "morning"})
	t.eq(m["state"]["money"], 12, "清早两件各一块，背囊里的不算")
	t.eq(m["lines"].size(), 2, "各说一句")
	var again: Dictionary = DY.on(m["state"], {"k": "morning"})
	t.eq(again["state"]["money"], 12, "清早只给一次")


func test_morning_pay_per_capped(t) -> void:
	var s := _state([H.hand(1, "jishugun", 0, 1), H.hand(2, "changbinggou", 0, 3)])
	var n: Dictionary = DY.on(s, {"k": "night", "stats": {"flips": 20, "sunk_own": 85, "sinks": 4}})
	var m: Dictionary = DY.on(n["state"], {"k": "morning"})
	t.eq(m["state"]["money"], 10 + 3 + 2, "晃 20 回封顶 3；沉 85 分量折 2")


func test_star_only_after_star(t) -> void:
	var lo := _state([H.hand(1, "taojinpan", 0, 1)])
	var hi := _state([H.hand(1, "taojinpan", 3, 1)])
	var st := {"k": "night", "stats": {"sinks": 5}}
	t.eq(DY.on(DY.on(lo, st)["state"], {"k": "morning"})["state"]["money"], 10, "没到★不给")
	t.eq(DY.on(DY.on(hi, st)["state"], {"k": "morning"})["state"]["money"], 12, "★：至多两块")


func test_night_stats_from_log(t) -> void:
	var log := [{"k": "姿态"}, {"k": "姿态"}, {"k": "减", "o": "0/3/圆", "n": 30, "x": {"how": "滚"}},
		{"k": "减", "o": "1/3/方", "n": 9, "x": {"how": "敲"}}, {"k": "减", "o": "0/1/气", "n": 5, "x": {"how": "漏"}}]
	t.eq(DY.night_stats(log, 0), {"sunk_own": 30, "sinks": 2, "flips": 2}, "数得对，漏气不算掉水")


func test_cut_price_once_a_day(t) -> void:
	var s := _state([H.hand(1, "qianduo", 0, 1)])
	var a: Dictionary = DY.pay(s, "buy", 5)
	t.eq(a["price"], 4, "头一件少一块")
	t.eq(a["state"]["money"], 6, "扣 4")
	var b: Dictionary = DY.pay(a["state"], "buy", 5)
	t.eq(b["price"], 5, "第二件照价")
	var tomorrow: Dictionary = b["state"].duplicate(true)
	tomorrow["day"] = 4
	t.eq(DY.pay(tomorrow, "buy", 5)["price"], 4, "第二天又有")


func test_free_reroll_star(t) -> void:
	var s := _state([H.hand(1, "tiegongji", 1, 1)])
	t.eq(DY.pay(s, "reroll", 2)["price"], 0, "★：每天头一次重看免费")
	t.eq(DY.pay(_state([H.hand(1, "tiegongji", 0, 1)]), "reroll", 2)["price"], 2, "没到★照价")


func test_service_after_loss(t) -> void:
	var s := _state([H.hand(1, "biegguo", 0, 1)])
	t.eq(DY.pay(s, "service", 3)["price"], 3, "昨晚没输照价")
	s["history"] = [{"winner": 1}]
	t.eq(DY.pay(s, "service", 3)["price"], 2, "输了一晚的第二天便宜一块")


func test_lock_coin(t) -> void:
	var s := _state([H.hand(1, "niandiguan", 0, 1)], 3)
	var r: Dictionary = DY.pay(s, "buy", 3)
	t.eq(r["ok"], false, "粘住一块，三块买不起三块的货")
	t.ok(str(r["error"]).contains("stuck in the jar"), "说清楚为什么")
	t.eq(DY.pay(s, "buy", 2)["ok"], true, "两块的买得起")


func test_spend_bonuses(t) -> void:
	var s := _state([H.hand(1, "kualan", 0, 1), H.hand(2, "banjieqiang", 0, 3)])
	var a: Dictionary = DY.pay(s, "buy", 3)
	t.eq(a["state"]["spent"], 4, "头一块钱记作两块")
	var b: Dictionary = DY.pay(a["state"], "buy", 3)
	t.eq(b["state"]["money"], 10 - 6 + 1, "花满五块送一块")
	var c: Dictionary = DY.pay(b["state"], "buy", 3)
	t.eq(c["state"]["money"], 10 - 9 + 1, "一天只送一次")


func test_sell_bonus_no_farm(t) -> void:
	var s := _state([H.hand(1, "lingqiandai", 0, 1)])
	var fresh: Dictionary = DY.on(s, {"k": "sell", "item": H.hand(5, "gundan"), "price": 3, "sell": 1})
	t.eq(fresh["state"]["money"], 10, "当天买的卖了不给零头")
	var old := H.hand(5, "shiniezi", 0, 0, {"nights": 1})
	t.eq(DY.on(s, {"k": "sell", "item": old, "price": 7, "sell": 3})["state"]["money"], 11, "过过夜的给一块")
	var tight := H.hand(5, "gundan", 0, 0, {"nights": 2})
	t.eq(DY.on(s, {"k": "sell", "item": tight, "price": 3, "sell": 2})["state"]["money"], 10, "卖价加零头不超过摊价减一")


func test_round_trip_never_profits(t) -> void:
	# 架上摆满白天的东西，买一件当天卖掉、隔夜卖掉，钱都不会比原来多
	var shelf := [H.hand(1, "lingqiandai", 0, 1), H.hand(2, "kualan", 0, 2), H.hand(3, "qianduo", 0, 4), H.hand(4, "banjieqiang", 0, 5)]
	for price in [3, 5, 7, 9]:
		var s := _state(shelf, 20)
		var p: Dictionary = DY.pay(s, "buy", price)
		var sell := maxi(1, price / 2)
		var item := H.hand(9, "gundan", 0, 0, {"nights": 1})
		var after: Dictionary = DY.on(p["state"], {"k": "sell", "item": item, "price": price, "sell": sell})
		var money := int(after["state"]["money"]) + sell
		t.ok(money < 20, "摊价 %d：买进卖出净赚了（%d）" % [price, money])


func test_wild_win_and_hooks(t) -> void:
	var s := _state([H.hand(1, "tiehuan", 0, 1), H.hand(2, "biandan", 0, 2)])
	t.eq(DY.on(s, {"k": "wild_win"})["state"]["money"], 11, "小板赢了多一块")
	t.eq(DY.hooks(s), 1, "竹筏多挂一件托付")
	t.eq(DY.hooks(_state([H.hand(2, "biandan", 0, 0)])), 0, "背囊里的不算")


func test_deliver_echo(t) -> void:
	var shelf := [H.hand(1, "tuoyouping", 3, 1), H.hand(2, "gundan", 0, 2)]
	var s := _state(shelf)
	var d: Dictionary = DY.on(s, {"k": "deliver", "uid": 1, "dent": "yan"})
	t.eq(d["lines"].size(), 1, "★拖油瓶交货记下回响")
	var next: Dictionary = d["state"].duplicate(true)
	next["day"] = 4
	var m: Dictionary = DY.on(next, {"k": "morning"})
	t.eq(m["state"]["shelf"][1]["dents"][0]["id"], "yan", "外侧邻居清早也沾上")


func test_card_line(t) -> void:
	t.eq(DY.card_line("cunqianguan", 0), "By day: get 1 coin every morning.", "固定的")
	t.eq(DY.card_line("jishugun", 0), "By day: get 1 coin the next morning for every 2 times the seesaw tips, up to 3 coins.", "按数算的")
	t.eq(DY.card_line("taojinpan", 0), "", "没到★不写")
	t.eq(DY.card_line("gundan", 0), "", "没有白天的事")
	t.ok(DY.card_line("tiegongji", 3).contains("first reroll each day is free"), "★那条")


func test_every_day_entry_has_phrase(t) -> void:
	for id in H.db()["items"]:
		var it: Dictionary = H.db()["items"][id]
		for e in it.get("day", []):
			var v := DY.phrase(e, DY._verbs(H.db()))
			t.ok(v != "" and not v.contains("{"), "%s 的白天说法拼不出来：%s" % [id, v])
