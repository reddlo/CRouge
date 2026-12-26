## ★那一行（试玩三第 5 条）：只写★档比它下一档多出来或换掉的那几条，和正文同一套拼法（Phrase）。
## - 多出来的口：「多一条：每两秒 盖住 0.2 秒 → 对面最满的」
## - 原有的口多了动作：「多一步：把我近段最重的方块钉住 214」
## - 原有的动作换了对象或做法：「改成：把对面梢段最重一堆往外推 186」
## - 原有的数变小、但多了同样的事：「一共：每 5 秒盖住 1.8 秒」（按一轮接满算，每两秒那条算进去）
## - 下一档有、★档没了的口：「不再：……」
## - 做法一样、力道另给了的：「加到：落方块 101（下一档 72）」
## 到了★档它已经写在正文里，不再单列（返回 {}）。数字照物品表那一档，不看场上。
class_name PhraseStar
extends RefCounted

const T := preload("res://src/rules/types.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")

## 动作里只算「数」的键：比较做法时不看它们
const NUMBER_KEYS := ["n", "k10", "top", "_op", "share", "v", "k_share", "top_share"]


## 返回 {tier ★是第几档, text 那一行, terms}；没有★、或 tier 已到★档时返回 {}。
static func star_line(id: String, tier: int) -> Dictionary:
	var cat: RefCounted = CatalogT.default_catalog()
	var it: Dictionary = cat.items.get(id, {})
	if not it.get("star") is Dictionary:
		return {}
	var st := int(it["star"]["tier"])
	if tier >= st:
		return {}
	var c1: T.Compiled = cat.get_c(id, st)
	var c0: T.Compiled = cat.get_c(id, maxi(0, st - 1))
	if c1 == null or c0 == null:
		return {}
	PhraseT._cx = {"terms": [], "every": "每 %d 秒" % c1.secs, "tags": c1.tags}
	var parts := _diff(c0, c1, it.get("abil", []), it["star"].get("abil", []))
	var uniq := PackedStringArray()
	for x in parts:                                     # 几条口改得一样（三种歪法各一条）只写一遍
		if not x in uniq:
			uniq.append(x)
	var text := "；".join(uniq)
	if text == "":                                      # 打的时候一模一样：★是白天的事，只有物品表那句
		text = str(it["star"].get("text", ""))
	return {"tier": st, "text": text, "terms": PhraseT._cx["terms"].duplicate()}


## r0、r1 是物品表里下一档和★档的原文（口的次序和编好的一样），用来认「力道是不是另给的」。
static func _diff(c0: T.Compiled, c1: T.Compiled, r0: Array, r1: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var used := {}
	var totals := PackedStringArray()
	var fresh: Array = []
	for i in c1.abils.size():
		var ab: T.Ability = c1.abils[i]
		var a := _match(c0, ab, used)
		if a == null:
			fresh.append(ab)
			continue
		used[a] = true
		var j := c0.abils.find(a)
		var changed: Array = []
		var extra: Array = []
		var gone: Array = []
		var louder: Array = []
		for k in ab.acts.size():
			if k >= a.acts.size():
				extra.append(ab.acts[k])
			elif _shape(ab.acts[k]) != _shape(a.acts[k]):
				changed.append(ab.acts[k])
			elif int(ab.acts[k].get("n", 0)) < int(a.acts[k].get("n", 0)):
				var tot := _total(c1, ab, ab.acts[k])
				if tot != "":
					totals.append(tot)
			elif _raw_power(r1, i, k) != _raw_power(r0, j, k):
				louder.append([ab.acts[k], a.acts[k]])
		for k in range(ab.acts.size(), a.acts.size()):
			gone.append(a.acts[k])
		if not changed.is_empty():
			out.append("改成：" + _say(ab, changed, false))
		if not extra.is_empty():
			out.append("多一步：" + _say(ab, extra, false))
		if not gone.is_empty():
			out.append("不再：" + _say(a, gone, false))
		if changed.is_empty() and extra.is_empty() and gone.is_empty():
			for pair in louder:                        # 做法一样、力道另给的：写成多少、下一档多少
				var up: bool = int(pair[0].get("n", 0)) >= int(pair[1].get("n", 0))
				out.append("%s：%s（下一档 %s）" % ["加到" if up else "减到", _say(ab, [pair[0]], false), _num(pair[1])])
	var old: Array = c0.abils.filter(func(a): return not used.has(a))
	for b in fresh:                                    # 新口和没了的口做的事一样：是换了时候或条件
		var ab: T.Ability = b
		var twin: Variant = null
		for a in old:
			if _kinds(a) == _kinds(ab):
				twin = a
				break
		if twin != null:
			old.erase(twin)
			out.append("改成：" + _say(ab, ab.acts, true))
		else:
			out.append("多一条：" + _say(ab, ab.acts, true))
	for a in old:
		out.append("不再：" + _say(a, a.acts, true))
	out.append_array(totals)
	return out


static func _kinds(ab: T.Ability) -> String:
	return ",".join(ab.acts.map(func(x): return str(x["a"])))


## 物品表原文里这个动作的力道写法（share 或 v），比的是写法本身，不是按档算出来的数。
static func _raw_power(raw: Array, i: int, k: int) -> String:
	if i < 0 or i >= raw.size():
		return ""
	var acts: Array = raw[i].get("do", [])
	if k >= acts.size():
		return ""
	return "%s|%s" % [acts[k].get("share", ""), acts[k].get("v", "")]


static func _num(act: Dictionary) -> String:
	var pa: Dictionary = PhraseT.parts()["actions"].get(str(act["a"]), {})
	var unit: String = pa.get("unit", "")
	return PhraseT._unit(int(act.get("n", 0)), unit) + ("瓢" if unit == "call" else PhraseT._unit_word(unit))


## 下一档里和它同一个触发、同一组条件的口（每个只配一次）。
static func _match(c0: T.Compiled, b: T.Ability, used: Dictionary) -> T.Ability:
	for x in c0.abils:
		var a: T.Ability = x
		if used.has(a):
			continue
		if a.on == b.on and a.nth == b.nth and a.cond == b.cond and a.mod_a == b.mod_a and a.mod_b == b.mod_b:
			return a
	return null


static func _shape(act: Dictionary) -> String:
	var d := act.duplicate(true)
	for k in NUMBER_KEYS:
		d.erase(k)
	return JSON.stringify(d, "", true)


## 一个口（只写 acts 这几个动作）拼成一句。with_on：带上什么时候。
static func _say(ab: T.Ability, acts: Array, with_on: bool) -> String:
	var part := T.Ability.new()
	part.on = ab.on
	part.nth = ab.nth
	part.cond = ab.cond
	part.acts = acts
	part.max_uses = ab.max_uses
	part.mod_a = ab.mod_a
	part.mod_b = ab.mod_b
	var row := PhraseT._ability_row(part)
	var line := PhraseT._render(row)
	line["_mod"] = row.get("mod", [])
	PhraseT._say_mod(line)
	var body := str(line["do"])
	if str(line["to"]) != "":
		body += " → " + str(line["to"])
	if str(line["limit"]) != "":
		body += "（%s）" % line["limit"]
	if with_on and str(line["on"]) != "":
		return "%s %s" % [line["on"], body]
	return body


## 单次的数变小了，但★档别的口还在做同一件事：按一轮接满（secs 秒）算一共多少。
static func _total(c1: T.Compiled, host: T.Ability, act: Dictionary) -> String:
	var kind: String = act["a"]
	var shape := _shape(act)
	var sum := 0
	var others := 0
	for b in c1.abils:
		var ab: T.Ability = b
		var times := 0
		if ab.on == "full":
			times = 2
		elif ab.on == "tick2":
			times = c1.secs                                 # 一轮 secs 秒里每两秒一次：secs ÷ 2 次（这里乘 2 记）
		else:
			continue
		for x in ab.acts:
			if x["a"] == kind and (_shape(x) == shape or _same_target(x, act)):
				sum += int(x.get("n", 0)) * times
				if ab.on != "full":
					others += 1
	if others == 0:
		return ""
	var whole := act.duplicate()
	whole["n"] = sum / 2
	return "一共：每 %d 秒%s" % [c1.secs, _say(host, [whole], false)]


static func _same_target(a: Dictionary, b: Dictionary) -> bool:
	return a.get("who", "") == b.get("who", "") and a.get("pile", {}) == b.get("pile", {}) and a.get("seg", "") == b.get("seg", "")
