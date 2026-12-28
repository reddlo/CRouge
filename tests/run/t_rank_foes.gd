extends RefCounted
## 难度档的对手（统筹 12-27）：data/foes 每套的 by_rank {"1","2","3"}，按这一局的难度档取；第 4 档起换规则，对手照第 3 档。
## 第 0 档和没写 by_rank 的照旧；第 3–5 晚第 1–3 档的件只从改坡度前的旧阵容（tests/fixtures/foes_old）里补；
## 存档来回难度档不变；预览（今晚的对手）和打仗用的是同一份。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	for f in get_method_list().map(func(m): return str(m["name"])).filter(func(n): return n.begins_with("p_")):
		call(f)


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "难度档的对手 " + what)


func _sets(day: int) -> Array:
	return RunData.cached_json("res://data/foes/d%d.json" % day, [])


func _ids(items: Array) -> Array:
	return items.map(func(u): return "%s@%d" % [str(u["id"]), int(u["tier"])])


func p_rank0_unchanged() -> void:
	for day in range(1, 9):
		for x in _sets(day):
			var got := RunFoes.rank_items({"rank": 0}, x)
			ok(_ids(got) == _ids(x["items"]), "第 0 档照原样：%s" % x["id"])


func p_rank3_is_old_lineup() -> void:
	for day in [3, 4, 5]:
		var old := {}
		for o in RunData.cached_json("res://tests/fixtures/foes_old/d%d.json" % day, []):
			old[str(o["id"])] = o["items"]
		for x in _sets(day):
			if not old.has(str(x["id"])):
				continue
			var got := RunFoes.rank_items({"rank": 3}, x)
			# 12-29 起第 1–3 档在第 0 档新线上按比例加，不再整套跳回旧阵容；件仍只从那一套的旧阵容里补
			var old_ids: Array = _ids(old[str(x["id"])]).map(func(s): return s.get_slice("@", 0))
			ok(_ids(got).all(func(s): return old_ids.has(s.get_slice("@", 0))), "第 3 档的件都出自旧阵容：%s" % x["id"])
			ok(got.size() >= x["items"].size(), "第 3 档不比第 0 档少件：%s" % x["id"])


func p_ranks_get_harder() -> void:
	for day in range(3, 9):
		for x in _sets(day):
			var by: Dictionary = x.get("by_rank", {})
			ok(by.has("1") and by.has("2") and by.has("3"), "写了第 1–3 档：%s" % x["id"])
			if by.size() < 3:
				continue
			var p := [int(x["pts_pct"]), int(by["1"]["pts_pct"]), int(by["2"]["pts_pct"]), int(by["3"]["pts_pct"])]
			var n := [x["items"].size(), by["1"]["items"].size(), by["2"]["items"].size(), by["3"]["items"].size()]
			ok(p[0] <= p[1] and p[1] <= p[2] and p[2] <= p[3] and n[0] <= n[1] and n[1] <= n[2] and n[2] <= n[3],
				"一档比一档份额不少、件不少：%s %s %s" % [x["id"], str(p), str(n)])
			ok(_ids(RunFoes.rank_items({"rank": 5}, x)) == _ids(RunFoes.rank_items({"rank": 3}, x)), "第 4 档起照第 3 档：%s" % x["id"])


func p_save_keeps_rank_and_preview_matches() -> void:
	var s := RunFlow.new_run(77, "plain", 3, {"runs": 3})
	s["day"] = 4
	var foe := RunFoes._prefab(s, 4)
	ok(not foe.is_empty(), "第 3 档抽得到第 4 晚的对手")
	var x: Dictionary = {}
	for y in _sets(4):
		if str(y["id"]) == str(foe.get("set", "")):
			x = y
	ok(_ids(foe["items"]) == _ids(RunFoes.lay(RunFoes.rank_items(s, x))), "今晚的对手按第 3 档摆")
	s["tonight"] = foe
	var back: Dictionary = bytes_to_var(var_to_bytes(s))
	ok(int(back["rank"]) == 3, "存档来回难度档还是 3")
	ok(_ids(RunFoes.foe_side(back, back["tonight"])["items"]) == _ids(foe["items"]), "打仗用的就是预览的那一份")


## 头一局（跨局记录里一局没打过）第 0 档放软：第 2–6 晚家当变少、花招件不动；第二局起、别的难度档都不放软。
func p_first_run_soft() -> void:
	var cost: Array = RunEconomy.e("tier_cost")
	var pts := func(items: Array) -> int:
		var n := 0
		for u in items:
			n += int(RunData.item(str(u["id"])).get("cells", 1)) * int(cost[int(u["tier"])])
		return n
	for day in range(1, 9):
		var pct := RunFoes.soft_pct({"rank": 0, "run_no": 1}, day)
		var softer := 0
		for x in _sets(day):
			var first := RunFoes.rank_items({"rank": 0, "run_no": 1}, x)
			var later := RunFoes.rank_items({"rank": 0, "run_no": 2, "rank_open": 1}, x)
			ok(_ids(later) == _ids(x["items"]), "赢过以后不放软：%s" % x["id"])
			ok(first.size() == later.size(), "放软不拿件：%s" % x["id"])
			ok(pts.call(first) <= pts.call(later), "头一局不比第二局重：%s" % x["id"])
			softer += int(pts.call(first) < pts.call(later))
			for k in first.size():
				if (x.get("key", []) as Array).has(str(first[k]["id"])):
					ok(int(first[k]["tier"]) == int(later[k]["tier"]), "花招件不降级：%s %s" % [x["id"], first[k]["id"]])
			ok(_ids(RunFoes.rank_items({"rank": 1, "run_no": 1}, x)) == _ids(RunFoes.rank_items({"rank": 1, "run_no": 3}, x)), "第 1 档不放软：%s" % x["id"])
		if pct < 100:
			# 第 2 晚多数套只有花招件和 1 级件，没得降；别的晚上十五套里至少十套要变轻
			ok(softer >= (5 if day == 2 else 10), "第 %d 晚放软真的让够多的套变轻了（%d 套）" % [day, softer])
		else:
			ok(softer == 0, "第 %d 晚不放软" % day)
	var s := RunFlow.new_run(5, "plain", 0, {"runs": 0})
	s["day"] = 3
	var foe := RunFoes._prefab(s, 3)
	for x in _sets(3):
		if str(x["id"]) == str(foe.get("set", "")):
			ok(_ids(foe["items"]) == _ids(RunFoes.lay(RunFoes.rank_items(s, x))), "头一局今晚的对手就是放软的那一份")
	s["tonight"] = foe
	ok(_ids(RunFoes.foe_side(s, foe)["items"]) == _ids(foe["items"]), "头一局打仗用的就是预览的那一份")


## 难度第 4 档：装水的门槛高一截，战前那句「今晚要比对方重 N」跟着变；第 3 档以下不变。
func p_rank4_line() -> void:
	for day in [1, 4, 8]:
		var a := RunFlow.new_run(9, "plain", 3, {"runs": 3, "rank_open": 7})
		var b := RunFlow.new_run(9, "plain", 4, {"runs": 3, "rank_open": 7})
		a["day"] = day
		b["day"] = day
		var base := int(RunData.rules()["water_line"][day - 1])
		ok(int(RunFoes.opts(a, true)["line"]) == base, "第 3 档第 %d 晚门槛照旧" % day)
		ok(int(RunFoes.opts(b, true)["line"]) > base, "第 4 档第 %d 晚门槛更高" % day)
		ok(RunView.need_diff(b) == int(RunFoes.opts(b, true)["line"]), "第 4 档第 %d 晚战前那句读的是同一个数" % day)


## 第 0 档三段：头一局、还没赢下过第八晚、赢过。三段各自生效；赢过一次以后不再放软；中途退出再进来不变。
func p_three_stages() -> void:
	ok(RunFoes.soft_stage({"run_no": 1, "rank_open": 0}) == "first", "头一局是 first")
	ok(RunFoes.soft_stage({"run_no": 4, "rank_open": 0}) == "unwon", "打过几局还没赢过是 unwon")
	ok(RunFoes.soft_stage({"run_no": 4, "rank_open": 1}) == "won", "赢过一次是 won")
	var cost: Array = RunEconomy.e("tier_cost")
	var pts := func(items: Array) -> int:
		var n := 0
		for u in items:
			n += int(RunData.item(str(u["id"])).get("cells", 1)) * int(cost[int(u["tier"])])
		return n
	for day in [3, 4, 5]:
		var a := 0
		var b := 0
		var c := 0
		for x in _sets(day):
			a += pts.call(RunFoes.rank_items({"rank": 0, "run_no": 1, "rank_open": 0}, x))
			b += pts.call(RunFoes.rank_items({"rank": 0, "run_no": 2, "rank_open": 0}, x))
			c += pts.call(RunFoes.rank_items({"rank": 0, "run_no": 2, "rank_open": 1}, x))
		ok(a < b and b < c, "第 %d 晚：头一局 %d < 还没赢过 %d < 赢过 %d" % [day, a, b, c])
	for day in [1, 2, 6, 7, 8]:
		for x in _sets(day):
			ok(_ids(RunFoes.rank_items({"rank": 0, "run_no": 3, "rank_open": 0}, x)) == _ids(x["items"]), "还没赢过只软第 3–5 晚：%s" % x["id"])
	# 真开一局：第二局、没赢过；存档来回还是这一段，预览和实战同一份
	var s := RunFlow.new_run(11, "plain", 0, {"runs": 1, "rank_open": 0})
	ok(RunFoes.soft_stage(s) == "unwon", "第二局没赢过：开局就是 unwon")
	s["day"] = 4
	var foe := RunFoes._prefab(s, 4)
	for x in _sets(4):
		if str(x["id"]) == str(foe.get("set", "")):
			ok(_ids(foe["items"]) == _ids(RunFoes.lay(RunFoes.rank_items(s, x))), "还没赢过：今晚的对手是放软的那一份")
	s["tonight"] = foe
	var back: Dictionary = bytes_to_var(var_to_bytes(s))
	ok(RunFoes.soft_stage(back) == "unwon", "存档来回还是 unwon")
	ok(_ids(RunFoes.foe_side(back, back["tonight"])["items"]) == _ids(foe["items"]), "还没赢过：打仗用的就是预览的那一份")
	var w := RunFlow.new_run(11, "plain", 0, {"runs": 5, "rank_open": 1})
	ok(RunFoes.soft_stage(w) == "won", "赢过一次以后开局就是 won")
	w["day"] = 4
	var fw := RunFoes._prefab(w, 4)
	for x in _sets(4):
		if str(x["id"]) == str(fw.get("set", "")):
			ok(_ids(fw["items"]) == _ids(RunFoes.lay(x["items"])), "赢过以后今晚的对手按全数")
