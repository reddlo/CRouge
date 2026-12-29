## 物品白天的事（data/systems/day_verbs.json）。纯函数：状态进，新状态和要说的话出，不改传进来的。
## 只认挂在架上的（cell>0）。本线在状态里只加一个键 day_fx，记当天用过的省钱、明早要给的钱。
##   Day.pay(state, what, base)   付钱：buy / reroll / service / part，按 cut_price、lock_coin 改价并记账
##   Day.on(state, ev)            事情发生之后：morning / night / sell / wild_win / deliver
##   Day.night_stats(log, side)   从一场的日志数出 sunk_own、flips、sinks
##   Day.hooks(state)             竹筏这类能多挂几件托付
##   Day.card_line(id, tier)      卡片上白天那一行
class_name Day
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const SINK_HOW := ["滚", "推", "敲", "裂"]
const DEFAULT_MAX := 3


static func _db(data: Dictionary) -> Dictionary:
	return data if not data.is_empty() else D.db()


## 架上每件物品此刻生效的白天条目：[[手里的物品, 条目], …]，按格号排。
static func entries(state: Dictionary, data: Dictionary = {}) -> Array:
	var db := _db(data)
	var out: Array = []
	var shelf: Array = state.get("shelf", []).duplicate()
	shelf.sort_custom(func(a, b): return int(a.get("cell", 0)) < int(b.get("cell", 0)))
	for h in shelf:
		if int(h.get("cell", 0)) <= 0:
			continue
		var base := D.item_def(str(h.get("id", "")), db)
		var star_tier := int(base.get("star", {}).get("tier", 9))
		for e in base.get("day", []):
			if bool(e.get("star", false)) and int(h.get("tier", 0)) < star_tier:
				continue
			out.append([h, e])
	return out


## 当天的记账本。换了一天就重开（清早没调 morning 也不会串天）。
static func _fx(s: Dictionary) -> Dictionary:
	var fx: Dictionary = s.get("day_fx", {})
	if int(fx.get("day", -1)) != int(s.get("day", 1)):
		fx = {"day": int(s.get("day", 1)), "used": {}, "spent_today": 0, "pending": fx.get("pending", []),
			"echo": fx.get("echo", [])}
	s["day_fx"] = fx
	return fx


static func _name(h: Dictionary, db: Dictionary) -> String:
	return str(D.item_def(str(h.get("id", "")), db).get("name", h.get("id", "")))


# ---------- 付钱 ----------

## 能花的钱：粘在罐底的不算。
static func spendable(state: Dictionary, data: Dictionary = {}) -> int:
	var locked := 0
	for pair in entries(state, data):
		if str(pair[1]["v"]) == "lock_coin":
			locked += int(pair[1].get("n", 1))
	return maxi(0, int(state.get("money", 0)) - locked)


## 付一笔钱。what：buy 买货、reroll 重看、service 倒倒的服务、part 买零件。
## 先按 cut_price 减价（同一种一天一次），再看钱够不够，再扣钱、记账、发 bonus。
static func pay(state: Dictionary, what: String, base: int, data: Dictionary = {}) -> Dictionary:
	var db := _db(data)
	var s: Dictionary = state.duplicate(true)
	var fx := _fx(s)
	var lines: Array = []
	var price := base
	var cut := _cut(s, what, db)
	if not cut.is_empty() and not bool(fx["used"].get("cut_" + what, false)):
		price = maxi(0, base - int(cut[1].get("n", 1)))
		if price < base:
			fx["used"]["cut_" + what] = true
			lines.append("%s: %s off." % [_name(cut[0], db), D.coins(base - price)])
	if spendable(s, db) < price:
		var locked := int(s.get("money", 0)) - spendable(s, db)
		return {"ok": false, "error": "Not enough coins." if locked == 0 else "Not enough coins (%s stuck in the jar)." % D.coins(locked),
			"state": state, "price": price, "lines": []}
	s["money"] = int(s["money"]) - price
	s["spent"] = int(s.get("spent", 0)) + price
	if price > 0:
		lines += _after_spend(s, fx, price, db)
	return {"ok": true, "error": "", "state": s, "price": price, "lines": lines}


static func _cut(s: Dictionary, what: String, db: Dictionary) -> Array:
	var lost_last := _lost_last(s)
	for pair in entries(s, db):
		var e: Dictionary = pair[1]
		if str(e["v"]) != "cut_price" or str(e.get("on", "")) != what:
			continue
		if str(e.get("if", "")) == "lost_last" and not lost_last:
			continue
		return pair
	return []


static func _lost_last(s: Dictionary) -> bool:
	var hist: Array = s.get("history", [])
	return not hist.is_empty() and int(hist[hist.size() - 1].get("winner", -1)) == 1


static func _after_spend(s: Dictionary, fx: Dictionary, price: int, db: Dictionary) -> Array:
	var lines: Array = []
	var before := int(fx["spent_today"])
	fx["spent_today"] = before + price
	for pair in entries(s, db):
		var e: Dictionary = pair[1]
		if str(e["v"]) != "bonus":
			continue
		var on := str(e.get("on", ""))
		if on == "spend_first" and before == 0 and not bool(fx["used"].get("spend_first", false)):
			fx["used"]["spend_first"] = true
			s["spent"] = int(s["spent"]) + int(e.get("n", 1))
			lines.append("%s: your first coin counts as 2 coins spent." % _name(pair[0], db))
		elif on == "spend_total" and int(fx["spent_today"]) >= int(e.get("at", 5)) and not bool(fx["used"].get("spend_total", false)):
			fx["used"]["spend_total"] = true
			s["money"] = int(s["money"]) + int(e.get("n", 1))
			lines.append("%s: you spent %s today, so the shop gives you %s." % [_name(pair[0], db), D.coins(int(e.get("at", 5))), D.coins(int(e.get("n", 1)))])
	return lines


# ---------- 事情发生之后 ----------

## ev.k：
##   morning  清早：把昨晚记下的钱给了，补上 deliver_echo 的痕
##   night    压完一晚：{"log":日志,"side":0} 或 {"stats":{…}}，记下明早给多少
##   sell     卖掉一件之后：{"item":卖掉的那件,"price":它的摊价,"sell":拿到的卖价}
##   wild_win 小板赢了
##   deliver  交货之后：{"uid":宿主,"dent":留下的凹痕编号}
static func on(state: Dictionary, ev: Dictionary, data: Dictionary = {}) -> Dictionary:
	var db := _db(data)
	var s: Dictionary = state.duplicate(true)
	var lines: Array = []
	match str(ev.get("k", "")):
		"morning":
			lines = _morning(s, db)
		"night":
			lines = _night(s, ev, db)
		"sell":
			lines = _sell(s, ev, db)
		"wild_win":
			lines = _simple_bonus(s, "wild_win", db)
		"deliver":
			lines = _deliver(s, ev, db)
	return {"state": s, "lines": lines}


static func _night(s: Dictionary, ev: Dictionary, db: Dictionary) -> Array:
	var stats: Dictionary = ev.get("stats", {})
	if stats.is_empty() and ev.has("log"):
		stats = night_stats(ev["log"], int(ev.get("side", 0)))
	var pend: Array = []
	for pair in entries(s, db):
		var e: Dictionary = pair[1]
		if str(e["v"]) != "pay_morning":
			continue
		var n := int(e.get("n", 0))
		if e.has("per"):
			n = int(stats.get(str(e["per"]), 0)) / maxi(1, int(e.get("div", 1)))
		n = mini(n, int(e.get("max", DEFAULT_MAX)))
		if n > 0:
			pend.append({"name": _name(pair[0], db), "n": n})
	var fx := _fx(s)
	fx["pending"] = pend
	return []


static func _morning(s: Dictionary, db: Dictionary) -> Array:
	var old: Dictionary = s.get("day_fx", {})
	var lines: Array = []
	for p in old.get("pending", []):
		s["money"] = int(s.get("money", 0)) + int(p["n"])
		lines.append("%s: you get %s." % [p["name"], D.coins(int(p["n"]))])
	for e in old.get("echo", []):
		lines += _echo(s, e, db)
	s["day_fx"] = {"day": int(s.get("day", 1)), "used": {}, "spent_today": 0, "pending": [], "echo": []}
	return lines


static func _sell(s: Dictionary, ev: Dictionary, db: Dictionary) -> Array:
	var item: Dictionary = ev.get("item", {})
	if int(item.get("nights", 0)) < 1:
		return []
	# 卖价加零头 ≤ 摊价 − 1 − 架上能省下的头一件钱：哪怕买的时候打过折，来回倒腾也赚不到
	var room := int(ev.get("price", 0)) - 1 - int(ev.get("sell", 0)) - _buy_cut(s, db)
	for pair in entries(s, db):
		var e: Dictionary = pair[1]
		if str(e["v"]) == "bonus" and str(e.get("on", "")) == "sell" and room > 0:
			var n := mini(int(e.get("n", 1)), room)
			s["money"] = int(s["money"]) + n
			return ["%s: you get %s more." % [_name(pair[0], db), D.coins(n)]]
	return []


static func _buy_cut(s: Dictionary, db: Dictionary) -> int:
	var n := 0
	for pair in entries(s, db):
		if str(pair[1]["v"]) == "cut_price" and str(pair[1].get("on", "")) == "buy":
			n = maxi(n, int(pair[1].get("n", 1)))
	return n


static func _simple_bonus(s: Dictionary, on: String, db: Dictionary) -> Array:
	var lines: Array = []
	for pair in entries(s, db):
		var e: Dictionary = pair[1]
		if str(e["v"]) == "bonus" and str(e.get("on", "")) == on:
			s["money"] = int(s["money"]) + int(e.get("n", 1))
			lines.append("%s: you get %s more." % [_name(pair[0], db), D.coins(int(e.get("n", 1)))])
	return lines


static func _deliver(s: Dictionary, ev: Dictionary, db: Dictionary) -> Array:
	for pair in entries(s, db):
		if str(pair[1]["v"]) == "deliver_echo" and int(pair[0].get("uid", -1)) == int(ev.get("uid", -2)):
			if str(ev.get("dent", "")) == "":
				return []
			var fx := _fx(s)
			fx["echo"].append({"uid": int(ev["uid"]), "dent": str(ev["dent"])})
			return ["%s: tomorrow morning the item on its right gets this perk too." % _name(pair[0], db)]
	return []


## 清早：deliver_echo 那件外侧的邻居添一道同样的痕；满了或已经有了就不给。
static func _echo(s: Dictionary, e: Dictionary, db: Dictionary) -> Array:
	var NB := preload("res://src/systems/neighbors.gd")
	var DT := preload("res://src/systems/ops_dent.gd")
	var shelf: Array = s.get("shelf", [])
	for i in range(shelf.size()):
		if int(shelf[i].get("uid", -1)) != int(e["uid"]):
			continue
		var outer := NB.outer_of(shelf[i], shelf, db)
		if outer.is_empty():
			return []
		var r := DT.add_dent(outer, {"id": e["dent"]}, "", db)
		if not r["ok"]:
			return []
		for j in range(shelf.size()):
			if int(shelf[j].get("uid", -1)) == int(outer["uid"]):
				shelf[j] = r["item"]
		return ["%s got the perk too." % _name(outer, db)]
	return []


# ---------- 其他 ----------

## 一场的日志里，side 那边：sunk_own 自己掉进水里的分量；sinks 谁的块掉进水里的次数；flips 板子变姿态的次数。
static func night_stats(log: Array, side: int) -> Dictionary:
	var sunk := 0
	var sinks := 0
	var flips := 0
	for ev in log:
		var k := str(ev.get("k", ""))
		if k == "姿态":
			flips += 1
		elif k == "减" and SINK_HOW.has(str(ev.get("x", {}).get("how", ""))):
			sinks += 1
			if str(ev.get("o", "")).begins_with("%d/" % side):
				sunk += int(ev.get("n", 0))
	return {"sunk_own": sunk, "sinks": sinks, "flips": flips}


## 架上能多挂几件托付（hook_quest）。
static func hooks(state: Dictionary, data: Dictionary = {}) -> int:
	var n := 0
	for pair in entries(state, data):
		if str(pair[1]["v"]) == "hook_quest":
			n += int(pair[1].get("n", 1))
	return n


## 卡片上白天那一行；没有白天的事是空串。★ 那条没到档不写。
static func card_line(item_id: String, tier: int, data: Dictionary = {}) -> String:
	var db := _db(data)
	var base := D.item_def(item_id, db)
	var verbs := _verbs(db)
	var parts: Array = []
	for e in base.get("day", []):
		if bool(e.get("star", false)) and tier < int(base.get("star", {}).get("tier", 9)):
			continue
		parts.append(phrase(e, verbs))
	return " ".join(parts)


static func phrase(e: Dictionary, verbs: Dictionary) -> String:
	var v: Dictionary = verbs.get(str(e.get("v", "")), {})
	var cn: Variant = v.get("cn", "")
	if e.has("per"):
		cn = v.get("cn_per", {}).get(str(e["per"]), "")
	elif cn is Dictionary:
		cn = cn.get(str(e.get("on", "")), "")
	var out := str(cn)
	for k in ["n", "max", "at", "div"]:
		out = out.replace("{%s}" % k, str(int(e.get(k, DEFAULT_MAX if k == "max" else 1))))
	return RegEx.create_from_string("\\b1 (coin|time)s\\b").sub(out, "1 $1", true).replace("1 coin always stay stuck in the jar, and you can't spend them", "1 coin always stays stuck in the jar, and you can't spend it")


static var _verb_cache: Dictionary = {}

static func _verbs(db: Dictionary) -> Dictionary:
	if db.has("day_verbs"):
		return db["day_verbs"]
	if _verb_cache.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(D.SYS_DIR + "day_verbs.json"))
		for row in (j.get("list", []) if j is Dictionary else []):
			_verb_cache[str(row["v"])] = row
	return _verb_cache
