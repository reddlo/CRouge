## ★那一行（3 级解锁那一行，试玩三第 5 条）：只写解锁那一级比上一级多出来或换掉的那几条，和正文同一套拼法（Phrase）。
## 差别只有一处的写一句短的：
## - 多出来的口：「At level 3, also every 2s: freeze ……」
## - 原有的口多了动作：「At level 3, also pin ……」
## - 原有的动作换了对象或做法：「At level 3: push in …… instead.」
## - 做法一样、力道另给了的：「At level 3, drop a 101 block (was 72)」
## - 原有的数变小、但多了同样的事：「At level 3, every 5s in total: freeze …… for 1.8s」（按一轮算，每 2 秒那条算进去）
## 差别不止一处，或者有去掉的：直接写那一级的完整效果「At level 3, every 8s: ……」。
## 到了解锁那一级它已经写在正文里，不再单列（返回 {}）。数字照物品表那一级，不看场上。
class_name PhraseStar
extends RefCounted

const T := preload("res://src/rules/types.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")
const A := preload("res://src/rules/phrase_acts.gd")

## 少了东西：这种一句说不清，改写完整效果
const GONE := "gone"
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
	A.cx = {"every": "Every %ds" % c1.secs, "tags": c1.tags, "cells": c1.cells, "tier": st, "cap": c1.cap}
	var parts := _diff(c0, c1, it.get("abil", []), it["star"].get("abil", []))
	var uniq := PackedStringArray()
	for x in parts:                                     # 几条口改得一样（三种歪法各一条）只写一遍
		if not x in uniq:
			uniq.append(x)
	var head := "At level %d, " % (st + 1)
	var text := ""
	if uniq.size() > 1 or Array(uniq).any(func(x): return x == GONE):
		# 差别一句说不完，或者有去掉的：不写差别，直接写那一级的完整效果（统筹 12-27）
		var full := " ".join(PhraseT.item_card(id, st).get("says", []).map(func(x): return str(x["text"])))
		text = head + full.substr(0, 1).to_lower() + full.substr(1)
	elif uniq.size() == 1:
		text = head + uniq[0] if not uniq[0].contains(" instead") or uniq[0].contains(": ") else "At level %d: %s" % [st + 1, uniq[0]]
	else:                                               # 打的时候一模一样：★是白天的事，只有物品表那句
		var day: String = load("res://src/systems/day.gd").card_line(id, st)
		if day.begins_with("By day: "):
			day = "by day, " + day.trim_prefix("By day: ")
		text = (head + day.substr(0, 1).to_lower() + day.substr(1)) if day != "" else ""
	return {"tier": st, "text": text, "terms": PhraseT.term_hits([{"on": text}])}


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
		var smaller: Array = []
		var taken := {}
		for k in ab.acts.size():                       # 按做法配对，不按位置（中间插一条不会错位，第三轮审查 29）
			var act: Dictionary = ab.acts[k]
			var m := _pair(a.acts, act, taken, true)
			if m < 0:
				m = _pair(a.acts, act, taken, false)
				if m < 0:
					extra.append(act)
					continue
				taken[m] = true
				var now_t := _say(ab, [act], false)
				var was_t := _say(a, [a.acts[m]], false)
				if _no_num(now_t) == _no_num(was_t):         # 只差数：写加强到、减到，不写改成（船舵、老藤）
					if _num(act) != _num(a.acts[m]):
						(louder if int(act.get("n", 0)) >= int(a.acts[m].get("n", 0)) else smaller).append([act, a.acts[m]])
				else:
					changed.append(act)
				continue
			taken[m] = true
			var old_act: Dictionary = a.acts[m]
			if int(act.get("n", 0)) < int(old_act.get("n", 0)):
				var tot := _total(c1, ab, act)
				if tot != "":
					totals.append(tot)
				else:
					smaller.append([act, old_act])
			elif _raw_power(r1, i, k) != _raw_power(r0, j, m) and _num(act) != _num(old_act):
				louder.append([act, old_act])
		for m in a.acts.size():
			if not taken.has(m):
				gone.append(a.acts[m])
		if not changed.is_empty():
			out.append(_instead(_say(ab, changed, false)))
		if not extra.is_empty():
			out.append(_also(_say(ab, extra, false)))
		if not gone.is_empty():
			out.append(GONE)
		for pair in smaller:                           # 数变小也写（第三轮审查 29）
			out.append(_with_was(_say(ab, [pair[0]], false), _num(pair[1])))
		if changed.is_empty() and extra.is_empty() and gone.is_empty():
			for pair in louder:                        # 做法一样、力道另给的：写成多少、下一档多少
				out.append(_with_was(_say(ab, [pair[0]], false), _num(pair[1])))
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
			out.append(_instead(_say(ab, ab.acts, true)))
		else:
			out.append(_also(_say(ab, ab.acts, true)))
	if not old.is_empty():
		out.append(GONE)
	out.append_array(totals)
	for ch in PhraseT.TAG_SAYS:                        # 多了的本事（不会被减速、挡板、大容量……，第三轮审查 29）
		if T.has_tag(c1.tags, ch) and not T.has_tag(c0.tags, ch):
			out.append("it also has %s." % PhraseT.TAG_BADGE[ch])
	return out


static func _no_num(t: String) -> String:
	return RegEx.create_from_string("[0-9.]+").sub(t, "#", true)


## 「also drop a 44 block」；「the item on the right ……」这种换了主语的不加 also。
static func _also(t: String) -> String:
	return "also " + t if A.is_order(t) else t


## 换了对象或做法：instead 放在这句话的末尾，括号和次数限制的前面。
static func _instead(t: String) -> String:
	var m := RegEx.create_from_string(" \\(|, up to |, once per fight|\\.$").search(t)
	return t + " instead" if m == null else t.substr(0, m.get_start()) + " instead" + t.substr(m.get_start())


## 「(was 49)」：前面已经是括号收尾的，接在逗号后面，不再开第二个括号。
static func _with_was(text: String, was: String) -> String:
	var t := text.trim_suffix(".")
	return "%s, was %s)." % [t.trim_suffix(")"), was] if t.ends_with(")") else "%s (was %s)." % [t, was]


## 在上一级的动作里找配对：same 为真找做法一模一样的，否则找同一种动作。
static func _pair(acts: Array, act: Dictionary, taken: Dictionary, same: bool) -> int:
	for m in acts.size():
		if taken.has(m):
			continue
		if same and _shape(acts[m]) == _shape(act):
			return m
		if not same and str(acts[m]["a"]) == str(act["a"]):
			return m
	return -1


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
	return A.unit(int(act.get("n", 0)), unit) + A.unit_word(unit)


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
	var row := PhraseT.ability_row(part)
	row["acts"] = PhraseT._count_same(row["acts"])     # 三个一样的圆球写「放三个」（小树苗）
	if not with_on and not str(row["when"]).begins_with("For every"):   # 按秒算的那种，「每 1 秒」是数的一部分，留着
		row["when"] = ""
		row["mod"] = row["mod"] if row["mod"].size() > 3 else []
	var said := PhraseT.sentence(row)
	return said.substr(0, 1).to_lower() + said.substr(1)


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
				var every := 10 * (c1.secs if ab.on == "full" else 2)
				var skip := 1
				if kind in ["goo", "lid"]:                 # 刚恢复的 2 秒内不会再中：隔几回才成一回（第三轮审查 12）
					skip = ceili((int(x.get("n", 0)) + 20) / float(every))
				sum += int(x.get("n", 0)) * times / skip
				if ab.on != "full":
					others += 1
	if others == 0:
		return ""
	var whole := act.duplicate()
	whole["n"] = sum / 2
	return "every %ds in total: %s" % [c1.secs, _say(host, [whole], false)]


static func _same_target(a: Dictionary, b: Dictionary) -> bool:
	return a.get("who", "") == b.get("who", "") and a.get("pile", {}) == b.get("pile", {}) and a.get("seg", "") == b.get("seg", "") \
		and a.get("side", "") == b.get("side", "")      # 挪对方的和挪我方的不合计（第三轮审查 11）


## 合成升到★档时那条提示（第五轮试玩）：真多了一种效果才说「New: ……」；只是数字变大的说「Stronger: ball 277 (was 176).」
## 比的是上一档和这一档物品表的卡面：去掉数字以后一样，就是只有数字变了，挑变化最大的那个数写出来。
static func star_note(id: String, tier: int) -> String:
	var was: Array = PhraseT.item_card(id, maxi(0, tier - 1)).get("says", []).map(func(x): return str(x["text"]))
	var now: Array = PhraseT.item_card(id, tier).get("says", []).map(func(x): return str(x["text"]))
	var num := RegEx.create_from_string("[0-9]+(?:\\.[0-9]+)?")
	var bare := func(lines: Array) -> String: return num.sub(" ".join(lines), "#", true).replace(" an #", " a #")
	if now.is_empty() or bare.call(was) != bare.call(now):
		# 说清多了什么、什么时候（第五轮盲读：只写「解锁新效果」不知道是什么，只写动作不知道什么时候）
		var old_forms: Array = was.map(func(l): return bare.call([l]))
		for l in now:
			if not bare.call([l]) in old_forms and str(l).length() <= 90 and not str(l).begins_with(PhraseT.THEN):
				return "New: " + str(l).substr(0, 1).to_lower() + str(l).substr(1)
		return "It does something new now. Check its card."
	var a: Array = num.search_all(" ".join(was)).map(func(m): return m.get_string())
	var b: Array = num.search_all(" ".join(now)).map(func(m): return m.get_string())
	var best := -1
	for k in mini(a.size(), b.size()):
		if a[k] != b[k] and (best < 0 or float(b[k]) - float(a[k]) > float(b[best]) - float(a[best])):
			best = k
	if best < 0:
		return "It is stronger now."
	var text := " ".join(now)                            # 说清是哪个数：「ball 277 (was 176)」「skip 3.1s (was 2.7s)」
	var m := RegEx.create_from_string("%s (block|ball|mud|bubble)\\b" % b[best]).search(text)
	if m:
		return "Stronger: %s %s (was %s)." % [m.get_string(1), b[best], a[best]]
	m = RegEx.create_from_string("\\b(ahead|back|slow|freeze)\\b[^.:]*? %ss\\b" % b[best]).search(text)
	if m:
		return "Stronger: %s %ss (was %ss)." % [{"ahead": "skip", "back": "goes back"}.get(m.get_string(1), m.get_string(1)), b[best], a[best]]
	return "Stronger: %s (was %s)." % [b[best], a[best]]
