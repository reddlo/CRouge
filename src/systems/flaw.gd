## 卸毛病：物品这边把那条限制拿掉，数字按预算公式重算（毛病换来的那份预算退回去）。
## 人那边的代价归一局的骨架去落实，数据在 flaws.json 的 person。
##
## 第二轮审查（代码审查 功能系统 5、6）以后的写法：不再默认毛病长在主效果上，
## 而是在全部效果里按毛病的样子找它长在哪一条（target），只改那一条、只给那一条折价；
## 别的效果（包括 ★ 那套里多出来的）原样留着。找不到毛病的样子，就说明它在这件身上长死了，卸不下来。
extends RefCounted

const FX := preload("res://src/systems/fx.gd")
const B := preload("res://src/systems/budget.gd")
const REACT := ["wet", "sink_any", "sink_own", "sink_opp"]


## 原地改 def。返回 {"ok": 卸得下, "target": 改的是第几条, "k": 折价}；毛病编号 0 或表里没有，ok=false。
static func strip(def: Dictionary, n: int, data: Dictionary) -> Dictionary:
	if n == 0:
		return {"ok": false}
	var f: Dictionary = data.get("flaws", {}).get(str(n), {})
	if f.is_empty() or def.get("abil", []).is_empty():
		return {"ok": false}
	var r := _apply(def, n, f)
	if not bool(r.get("ok", false)):
		return r
	var t := int(r.get("target", -1))
	var k := int(r.get("k", k_of(f, int(def.get("secs", 5)))))
	var abil: Array = def["abil"]
	if t >= 0 and t < abil.size() and k > 100:
		abil[t]["do"] = B.scale(abil[t].get("do", []), 100, k, true)
	r["k"] = k
	return r


static func _apply(def: Dictionary, n: int, f: Dictionary) -> Dictionary:
	var abil: Array = def["abil"]
	match n:
		1:
			return _unmax(abil)
		2:
			return _drop_where(abil, func(a: Dictionary) -> bool: return a.get("a", "") == "goo" and str(a.get("who", "")) == "self")
		3:
			return _unprime(def)
		4, 5, 6:
			return _uncond(abil, str(f.get("strip", {}).get("cond", "")))
		7:
			return _erase_key(def, "fade")
		8:
			return _drop_where(abil, func(a: Dictionary) -> bool:
				var p: Variant = a.get("pile", {})
				return a.get("a", "") == "knock" and p is Dictionary and str(p.get("side", "")) == "own")
		9:
			return _unseg(abil)
		10:
			return _drop_where(abil, func(a: Dictionary) -> bool:
				return ["goo", "lid"].has(str(a.get("a", ""))) and str(a.get("who", "")) == "sides")
		11:
			return _to_full(def, REACT)
		12:
			return _to_full(def, ["front_fall"])
		13:
			return _add_dump(def, str(f.get("strip", {}).get("shape", "方")))
		14:
			return _unmod(def)
	return {"ok": false}


## 1 每场只响一次：去掉接满那条的 max。毛病写在别的触发上的（比如一盒重礼的「舀到第二瓢时倒」），
## 和「接满」对不上，算长死了，卸不下来（审查 功能系统 6）。
static func _unmax(abil: Array) -> Dictionary:
	var t := -1
	for i in range(abil.size()):
		if int(abil[i].get("max", 0)) == 1 and str(abil[i].get("on", "")) == "full" and t < 0:
			t = i
	if t < 0:
		return {"ok": false}
	abil[t].erase("max")
	return {"ok": true, "target": t}


## 去掉满足 pred 的动作；改了哪条就给哪条折价（多条取第一条）。
static func _drop_where(abil: Array, pred: Callable) -> Dictionary:
	var t := -1
	for i in range(abil.size()):
		var keep: Array = []
		for a in abil[i].get("do", []):
			if pred.call(a):
				if t < 0:
					t = i
			else:
				keep.append(a)
		abil[i]["do"] = keep
	return {"ok": t >= 0, "target": t}


## 3 头一次响不算：写成 dry 的去掉 dry；写成「先攒一口（stash v，每场一次）才肯响（has_stash）」的，
## 去掉那条攒和别处的 has_stash 条件。
static func _unprime(def: Dictionary) -> Dictionary:
	if def.has("dry"):
		def.erase("dry")
		return {"ok": true, "target": FX.main_index(def)}
	var abil: Array = def["abil"]
	var prime := -1
	for i in range(abil.size()):
		var d: Array = abil[i].get("do", [])
		if int(abil[i].get("max", 0)) == 1 and d.size() == 1 and str(d[0].get("a", "")) == "stash" and not d[0].has("share"):
			prime = i
	if prime < 0:
		return {"ok": false}
	abil.remove_at(prime)
	var t := -1
	for i in range(abil.size()):
		if B.conds_of(abil[i]).has("has_stash"):
			_drop_cond(abil[i], "has_stash")
			if t < 0:
				t = i
	if def.has("_main") and int(def["_main"]) >= prime:
		def["_main"] = maxi(0, int(def["_main"]) - 1)
	return {"ok": t >= 0, "target": t}


static func _uncond(abil: Array, cond: String) -> Dictionary:
	var t := -1
	for i in range(abil.size()):
		if B.conds_of(abil[i]).has(cond):
			_drop_cond(abil[i], cond)
			if t < 0:
				t = i
	return {"ok": t >= 0, "target": t}


static func _drop_cond(ab: Dictionary, cond: String) -> void:
	var arr := B.conds_of(ab)
	arr.erase(cond)
	if arr.is_empty():
		ab.erase("if")
	else:
		ab["if"] = arr if arr.size() > 1 else arr[0]


static func _erase_key(def: Dictionary, key: String) -> Dictionary:
	if not def.has(key):
		return {"ok": false}
	def.erase(key)
	return {"ok": true, "target": FX.main_index(def)}


## 9 只落在近段：落块的 seg near 去掉（落回正下方）。
static func _unseg(abil: Array) -> Dictionary:
	var t := -1
	for i in range(abil.size()):
		for a in abil[i].get("do", []):
			if a.get("a", "") == "fall" and str(a.get("seg", "")) == "near":
				a.erase("seg")
				if t < 0:
					t = i
	return {"ok": t >= 0, "target": t}


## 11、12：不接雨、等别的事才动的那条改成「接满就响」，自己接雨。只改等那件事的那几条，开场那条不碰。
## 「引起这件事的那一堆」接满时没有，换成对面最重那堆。
static func _to_full(def: Dictionary, ons: Array) -> Dictionary:
	var abil: Array = def["abil"]
	var t := -1
	for i in range(abil.size()):
		if not ons.has(str(abil[i].get("on", ""))):
			continue
		abil[i]["on"] = "full"
		for a in abil[i].get("do", []):
			if str(a.get("pile", "")) == "ev":
				a["pile"] = {"side": "opp"}
		if t < 0:
			t = i
	if t < 0:
		return {"ok": false}
	def["rain"] = "ring"
	if def.has("_main"):
		def["_main"] = t
	return {"ok": true, "target": t}


## 13 肚里的倒不出来：加一条倒。接满就响的件「接满时倒」；不接雨的照它攒东西那条的触发倒。
static func _add_dump(def: Dictionary, shape: String) -> Dictionary:
	var abil: Array = def["abil"]
	var on := "full"
	if str(def.get("rain", "ring")) != "ring":
		on = ""
		for ab in abil:
			for a in ab.get("do", []):
				if ["stash", "swallow"].has(str(a.get("a", ""))) and on == "":
					on = str(ab.get("on", ""))
		if on == "":
			return {"ok": false}
	abil.append({"on": on, "if": "has_stash", "do": [{"a": "dump", "shape": shape, "seg": "here"}]})
	return {"ok": true, "target": -1, "k": 100}


## 14 每响三次歇一次：写成几条内容相同、只差 mod 的；并回一条，力按「n 次里本来响几次」折。
## 内容不同的带 mod 的（比如 ★ 里第三回另做的事）原样留着。
static func _unmod(def: Dictionary) -> Dictionary:
	var abil: Array = def["abil"]
	var groups := {}
	for i in range(abil.size()):
		if not abil[i].has("mod"):
			continue
		var c: Dictionary = abil[i].duplicate(true)
		c.erase("mod")
		var key := JSON.stringify(c, "", true) + "|" + str(int(abil[i]["mod"][0]))
		groups[key] = groups.get(key, []) + [i]
	var best: Array = []
	for k in groups:
		if groups[k].size() > best.size():
			best = groups[k]
	if best.size() < 2:
		return {"ok": false}
	var n := int(abil[best[0]]["mod"][0])
	var keep: Array = []
	var t := -1
	for i in range(abil.size()):
		if best.has(i) and i != best[0]:
			continue
		if i == best[0]:
			abil[i].erase("mod")
			t = keep.size()
		keep.append(abil[i])
	def["abil"] = keep
	if def.has("_main"):
		def["_main"] = t
	return {"ok": true, "target": t, "k": 100 * n / best.size()}


## 卸掉以后 share 除以 k。「每场只响一次」按秒数算：一场里本来能多响几次，k 就越大。
static func k_of(f: Dictionary, secs: int) -> int:
	var table: Array = f.get("k_by_secs", [])
	if table.is_empty():
		return maxi(100, int(f.get("k", 100)))
	var k := int(table[0][1])
	for row in table:
		if secs >= int(row[0]):
			k = int(row[1])
	return maxi(100, k)


## 这件卸得下吗：拿一份副本试卸。
static func strippable(base: Dictionary, data: Dictionary) -> bool:
	var n := int(str(base.get("flaw", "0")) if str(base.get("flaw", "")) != "" else "0")
	if n == 0:
		return false
	return bool(strip(base.duplicate(true), n, data).get("ok", false))


## 卸掉以后，改了的那一条每次出几成力（百分数，100 是不变）。卸不下来返回 0。
static func power_after(base: Dictionary, data: Dictionary) -> int:
	var n := int(str(base.get("flaw", "0")) if str(base.get("flaw", "")) != "" else "0")
	var r := strip(base.duplicate(true), n, data)
	if not bool(r.get("ok", false)):
		return 0
	return 10000 / maxi(100, int(r.get("k", 100)))
