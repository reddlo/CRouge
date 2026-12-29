## 卡片句子的一半：一个动作说成什么、对谁（docs/design/15-plain-text.md）。整句的拼法在 phrase.gd。
## 说法全在 data/parts/*.json，这里只按动作的参数挑写法、填数、换单位。只读数据，不碰节点。
class_name PhraseActs
extends RefCounted

const T := preload("res://src/rules/types.gd")
const IO := preload("res://src/rules/data_io.gd")
const CatalogT := preload("res://src/rules/catalog.gd")

const SHAPE_NAME := ["方块", "圆球", "泥巴", "气泡"]
const SHAPE_Q := ["一个方块", "一个圆球", "一团泥巴", "一个气泡"]   # 带量词：泥巴论「团」
const SHAPE_ONE := ["一个重 %s 的方块", "一个重 %s 的圆球", "一团重 %s 的泥巴", "一个减重 %s 的气泡"]   # 放下的新块写「重 N」（统筹 12-27 换词）
## 对象随场上变的物品目标：照做这类不写折好的力道（审查二 卡面 11）
const DYNAMIC_WHO := ["fullest", "slowest", "opp_fast1", "opp_fast2", "opp_fast3", "opp_full", "opp_outer", "actor"]
const SEG_CN := {"here": "下方", "near": "内侧", "mid": "中间", "tip": "外侧", "away": "中间或外侧", "any": ""}

static var _parts: Dictionary = {}
## 这一次拼卡的场合：every 多久一次，here 下方怎么写，tags，dry/fade，cells 这件多大，mirror 左右对调。
static var cx: Dictionary = {}


static func parts() -> Dictionary:
	if _parts.is_empty():
		for name in ["actions", "triggers", "conditions", "targets"]:
			_parts[name] = IO.load_json("res://data/parts/%s.json" % name)
	return _parts


static func rule(key: String) -> int:
	return int(CatalogT.default_catalog().rules.get(key, 0))


# ---------- 数 ----------

static func cn(n: int) -> String:
	return ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"][n] if n >= 0 and n <= 10 else str(n)


static func frac(n: int, per: int) -> String:
	if n % per == 0:
		return str(n / per)
	var tenth := n * 10 / per
	if tenth % 10 == 0:
		return str(tenth / 10)
	return "%d.%d" % [tenth / 10, absi(tenth % 10)]


static func pct(p: int) -> String:
	return "%d%%" % p


static func unit(n: int, u: String) -> String:
	match u:
		"pct":
			return pct(n)
		"cup":
			return frac(n, 1000)
		"sec":
			return frac(n, 10)
		"call":
			return frac(n, 10)
	return str(n)


static func unit_word(u: String) -> String:
	return {"cup": " 秒", "sec": " 秒", "call": " 桶"}.get(u, "")


## 水（滴）折成秒：一格物品一秒接一杯（1000 滴），几格就几倍快。cells ≤ 0 是不知道多大，按 1 格算。
static func water_secs(drops: int, cells: int) -> String:
	return frac(drops, 1000 * maxi(1, cells))


# ---------- 对谁、落在哪 ----------

static func item_name(key: String) -> String:
	return str(parts()["targets"]["items"].get(key, key))


static func default_who(kind: String) -> String:
	if kind in ["again", "pour", "drain", "goo", "lid", "open", "mortar", "hurry", "hand"]:
		return "out"
	if kind in ["tag", "wipe", "stack_on"]:
		return "sides"
	if kind == "copy" or kind == "seat":
		return "in"
	if kind == "weaken":
		return "front"
	return "self"


## 块堆整句：〈对方〉〈下方|内侧|中间|外侧|中间或外侧|〉最〈重|轻〉一堆〈方块|圆球|泥巴〉。我方不写（统筹 12-27：没写哪一方就是我方）。
static func pile_text(spec: Variant, default_side: String) -> String:
	if spec is String:
		return str(cx.get("ev_pile", "那一堆"))
	var where := _pile_where(spec, default_side)
	var shape: String = spec.get("shape", "any")
	var what: String = "" if shape == "any" else SHAPE_NAME[T.SHAPE_NAMES.find(shape)]
	return "%s最%s的一堆%s" % [where, "轻" if spec.get("pick", "") == "light" else "重", what]


## 在哪：对方加「对方」，我方不写；下方、对方正对着的那一段、内侧、中间、外侧。
static func _pile_where(spec: Dictionary, default_side: String) -> String:
	var side: String = spec.get("side", default_side)
	var seg: String = spec.get("seg", "any")
	if seg == "here":
		return "下方" if side == "own" else "对方正对着的那一段"
	return ("" if side == "own" else "对方") + str(SEG_CN.get(seg, ""))


## 动块动作的宾语（统筹 12-27：没写哪一堆就是最重的一堆）：「对方 99 重的块」「下方 46 重的泥巴」「固定 129 重的块」；
## 削掉不带「的块」：「削掉对方 18 重」。选的不是最重的（最轻、刚放下、滚动那一堆），或数不是实数，写整句「滚动那一堆的 9 重」。
static func pile_np(spec: Variant, default_side: String, n_text: String, kind: String) -> String:
	var num := n_text.trim_suffix("%").is_valid_float() and not n_text.ends_with("%")
	if spec is String or spec.get("pick", "") == "light" or not num:
		return "%s的 %s 重量" % [pile_text(spec, default_side), n_text] if num else "%s的%s 重量" % [pile_text(spec, default_side), n_text]
	var where := _pile_where(spec, default_side)
	var shape: String = spec.get("shape", "any")
	var what: String = "块" if shape == "any" else SHAPE_NAME[T.SHAPE_NAMES.find(shape)]
	var tail := "" if kind == "knock" and what == "块" else "的" + what
	return "%s %s 重量%s" % [where, n_text, tail]        # 动块写「最多动这么多」：「把对方 27 重量的块推向内侧」「削掉对方 6 重量」（统筹 12-27）


## 放块的地方（fall 一类）。
static func land(act: Dictionary) -> String:
	var seg: String = act.get("seg", "here")
	if seg == "here" or act.get("slip", 0):
		return str(cx.get("here", "下方"))
	return str(parts()["targets"]["land"].get(seg, "下方"))


static func target(act: Dictionary) -> String:
	var kind: String = act["a"]
	match kind:
		"fall", "dump", "fish", "fall_as", "glue_fall":
			return land(act)
		"gas", "puff":
			var own: bool = act.get("side", "opp" if kind == "gas" else "opp") == "own"
			var seg: String = act.get("seg", "heavy")
			var who := "我方" if own else "对方"
			if seg == "heavy":                         # 气泡照写「最重的一堆」：念读里「给对方贴」被读成贴在正对的那段
				return who + "最重的一堆"
			if seg == "here":
				return "下方" if own else "对方正对着的那一段"
			if seg == "spread":
				return who + "内侧、中间、外侧"
			return who + str(SEG_CN.get(seg, ""))
		"knock", "push", "turn", "nail", "crack", "swallow":
			return pile_text(act.get("pile", {}), "opp")
		"gather", "carry":
			return pile_text(act.get("pile", {}), "own")
		"grow":
			return "那一堆"
		"arm_up", "arm_down":
			var seg: String = act.get("seg", "tip")
			var opp: bool = kind == "arm_down"            # 当成更靠内计算动的总是对方那头
			if seg == "here":
				return "对方正对着的那一段" if opp else "下方这一段"
			if seg == "heavy":
				return "对方最重的一段" if opp else "我方最重的一段"   # 写明是谁的（卡面盲读 12-27：「最重的一段」读不出是哪边）
			return ("对方" if opp else "") + str(SEG_CN.get(seg, seg))
		"gas_drift":
			return "我方气泡" if act.get("side", "opp") == "own" else "对方气泡"
		"pin":
			var seg2: String = act.get("seg", "here")
			if act.get("side", "own") == "own":
				return "下方那一段" if seg2 == "here" else str(SEG_CN.get(seg2, seg2))
			return "对方正对着的那一段" if seg2 == "here" else "对方" + str(SEG_CN.get(seg2, seg2))
		"drain":
			return item_name(act.get("from", "front"))
	return item_name(act.get("who", default_who(kind)))


# ---------- 一个动作 ----------

## 动作说成什么。live 是 PhraseLive 算好的「现在真会是多少」（n、resolved、why、tpl、shape、kk、k10、cells）。
## 返回 {text, limit}：limit 写在这个动作后面的括号里。
static func act_text(act: Dictionary, live: Dictionary = {}) -> Dictionary:
	var kind: String = act["a"]
	if live.has("copy_text"):                        # 架上的复制：会复制到的每件事都写（第三轮审查 31）
		var who_c: String = item_name(act.get("who", "in")).replace("的物品", "物品")
		return {"text": "复制%s：%s" % [who_c, live["copy_text"]], "limit": str(live.get("why", ""))}
	var pa: Dictionary = parts()["actions"].get(kind, {})
	var tpl: String = pa.get("card", pa.get("cn", kind))
	var n: int = live.get("n", act.get("n", 0))
	var has_per: bool = act.has("per") and not live.get("resolved", false)
	var u: String = pa.get("unit", "")
	var limits := PackedStringArray()
	if kind == "tide" and n < 0:
		tpl = pa.get("card_neg", tpl)
		n = -n
	if kind == "pour" and act.get("use", "") == "own":
		tpl = pa.get("card_own", tpl)
	if kind == "prick" and n:
		tpl = pa.get("card_n", tpl)
	if act.get("side", "") == "opp" and pa.has("card_opp"):
		tpl = pa["card_opp"]
	if act.get("pull", 0) and pa.has("card_pull"):
		tpl = pa["card_pull"]
	if act.has("set") and pa.has("card_" + str(act["set"])):
		tpl = pa["card_" + str(act["set"])]
	if has_per and not act.has("k10") and not act.has("top") and pa.has("card_per") and act["per"] != "cups":
		tpl = pa["card_per"]
	if kind == "copy" and act.get("who", "in") in DYNAMIC_WHO and pa.has("card_dyn"):
		tpl = pa["card_dyn"]
	if int(act.get("ticks", 0)) >= rule("end_tick") and pa.has("card_whole"):
		tpl = pa["card_whole"]
	if live.has("tpl") and pa.has(live["tpl"]):
		tpl = pa[live["tpl"]]
		u = ""                                       # 换了说法（照它放一个重 N 的方块），N 是重量
	if kind == "hand" and n >= 9999 and pa.has("card_all"):
		tpl = pa["card_all"]                          # v 9999 就是全部
	if pa.has("limit"):
		limits.append(str(pa["limit"]).replace("{n}", unit(n, u)))
	var n_text := unit(n, u)
	if live.has("n_text"):
		n_text = str(live["n_text"])
	var tail := ""
	var inline := false
	if kind in ["pour", "drain"] and not has_per:
		var w := _water(act, live, tpl, n, limits)
		if live.has("per_now") and act["per"] in MONEY_PER:   # 实算卡：按金币多快进的那句照留（现在 +0.5 秒）
			var got := _per(act, {}, u, n)
			var ml := PackedStringArray(got.get("limits", PackedStringArray()))
			if int(live["per_now"]) > 0:
				ml.append("现在 +%s 秒" % _arrive_text(int(live["per_now"]), act.get("who", default_who(kind)), live))
			return {"text": w["text"], "limit": w["limit"], "money": str(got.get("tail", "")).substr(1), "money_limit": "，".join(ml)}
		return w
	if u == "cup":                                   # 按什么算的快进：按对象格数折秒，不知道多大按 1 格；扣掉路上漏的
		var who_k: String = act.get("who", default_who(kind))
		n_text = _arrive_text(n, who_k, live)
	var per_pre := ""                                 # 按秒折好的：句首「每被快进 1 秒，」
	var money_limits := PackedStringArray()          # 实算卡：金币那句自己的括号（现在 +6）
	if not has_per and live.has("per_now") and act["per"] in MONEY_PER:   # 实算卡：主句写现在的数，「每有 1 金币……」照留
		var got := _per(act, live, u, n)
		tail = got.get("tail", "")
		inline = bool(got.get("inline", false))
		money_limits.append_array(got.get("limits", PackedStringArray()))
		if int(live["per_now"]) > 0:
			money_limits.append("现在 +%s%s" % [unit(int(live["per_now"]), u), unit_word(u)])
	if has_per:
		var got := _per(act, live, u, n)
		n_text = got.get("n_text", n_text)
		per_pre = str(got.get("pre", ""))
		if got.get("all", false) and pa.has("card_per_all"):
			tpl = pa["card_per_all"]
		tail = got.get("tail", "")
		inline = bool(got.get("inline", false))
		limits.append_array(got.get("limits", PackedStringArray()))
	if not n_text.trim_suffix("%").is_valid_float():
		tpl = tpl.replace(" {n}", "{n}")
	var shape: int = live.get("shape", act.get("shape", 0))
	var text := tpl.replace("{one}", SHAPE_ONE[shape] % n_text).replace("{n}", n_text)
	if text.contains("{inwho}"):                     # 「触发右边物品里面的物品」（第三轮审查 6）
		var w: String = act.get("who", "self")
		text = text.replace("{inwho}", "" if w == "self" else item_name(w)).replace("的物品里面", "物品里面")
	if text.contains("{pn}"):
		text = text.replace("{pn}", pile_np(act.get("pile", {}), "own" if kind in ["gather", "carry"] else "opp", n_text, kind))
	text = text.replace("{obj}", target(act)).replace("{land}", land(act))
	text = text.replace("{ticks}", unit(int(act.get("ticks", 0)), "sec"))
	text = text.replace("{qshape}", SHAPE_Q[shape]).replace("{shape}", SHAPE_NAME[shape])
	text = text.replace("{to}", SHAPE_NAME[act["to"]] if act.get("to", null) is int else "")
	text = text.replace("{dir}", "内" if act.get("dir", "in") == "in" else "外")
	text = text.replace("{tag}", tag_name(str(act.get("tag", ""))))
	text = text.replace("{who}", item_name(act.get("who", default_who(kind))))
	text = text.replace("{kk}", str(live.get("kk", frac(int(act.get("k10", 0)), 10))))
	text = text.replace("{k}", str(parts()["targets"].get("traits", {}).get(act.get("k", ""), act.get("k", ""))))
	text = text.replace("{side}", "我方" if act.get("side", "own" if kind == "prick" else "opp") == "own" else "对方")
	text = text.replace("{give}", str(T.fdiv(n * int(act.get("give", 50)), 100)))
	if act.get("seg", "") in ["spread", "ends"] and kind in ["fall", "glue_fall", "fall_as"]:
		var segs := "内侧、中间、外侧" if act["seg"] == "spread" else "内侧、外侧"
		text = "%s各放%s，共重 %s" % [segs, SHAPE_Q[shape], n_text]
	elif act.get("seg", "") == "spread" and kind == "gas":
		if n_text.trim_suffix("%").is_valid_float():
			text = "给%s各贴一个气泡，共减重 %s" % [target(act), n_text]
		else:                                        # 「把攒的全部变成气泡，分开贴在对方内侧、中间、外侧下面」
			text = "把%s变成气泡，分开贴在%s下面" % [n_text, target(act)]
	if act.get("slip", 0):
		limits.append(parts()["targets"]["land"].get("slip", ""))
	if kind == "dump" and act.get("who", "self") != "self":
		text = "让%s%s" % [item_name(act["who"]), text]
	elif kind == "dump" and land(act) != "下方":      # 放到别处才写位置
		text = text.replace("放下来", "放到" + land(act))
	if kind == "fish" and land(act) == "下方":
		text = text.replace("，放到下方", "")
	if kind == "push" and act.get("dir", "in") == "out" and str(act.get("pile", {}).get("seg", "")) == "tip":
		text = text.replace("推向外侧", "推下水")       # 外侧再往外推就掉水（校尺念读：「推向外侧」读不懂）
	if text.begins_with("在下方放"):                   # 默认放在自己下方，不写
		text = text.substr(3)
	text = text.replace("的物品的", "物品的")
	if per_pre != "":
		text = per_pre + "，" + text
	if kind == "goo" and has_per and n >= rule("goo_cap") and text.contains(n_text + " 秒"):
		# 底数已经到顶：再按攒的、按金币加也不会更久，写封顶后的真数（第五轮试玩：卡上不许有假数）
		text = text.replace(n_text + " 秒", unit(rule("goo_cap"), "sec") + " 秒")
		limits.clear()
		limits.append("最久 %s 秒" % unit(rule("goo_cap"), "sec"))   # 说清是什么的上限（卡面第二批）
		tail = ""
	elif kind == "goo" and (not has_per or act.has("k10")):
		var cap := rule("goo_cap")                   # 一次最多减速 5 秒，多的当场变成泥巴放下
		if n > cap and not has_per:
			text = text.replace(n_text + " 秒", unit(cap, "sec") + " 秒（最久 %s 秒）" % unit(cap, "sec"))   # 一次减速最多 5 秒（第五轮试玩：写封顶后的真数）
			var tps: Array = CatalogT.default_catalog().prices.get("tier", [100, 100, 100, 100])
			var spill := T.fdiv(rule("goo_spill") * (n - cap) * int(tps[clampi(int(cx.get("tier", 0)), 0, tps.size() - 1)]), 100 * rule("ticks_per_sec"))
			if spill > 0:                                 # 多出的秒数当场变成泥巴放下：直接写放多重的一团（第五轮试玩：括号里的秒数像公式）
				text += "，并放一团重 %d 的泥巴" % spill
		elif has_per:
			limits.append("一次减速不超过 %s 秒，多出的变成泥巴放下" % unit(cap, "sec"))
	if kind == "goo" and act.get("keep", 0) and not has_per:   # 写了 keep 的：减速结束时在我方放一团（统筹 12-27）
		var pcts: Array = CatalogT.default_catalog().prices.get("tier", [100, 100, 100, 100])
		var tp: int = int(pcts[clampi(int(cx.get("tier", 0)), 0, pcts.size() - 1)])
		var w := T.fdiv(rule("goo_w_per_sec") * mini(n, rule("goo_cap")) * tp, 100 * 10)
		if w > 0:
			text += "。减速结束时：放一团重 %d 的泥巴" % w   # 另起一句（第四轮试玩：并在一句里被算成复杂）
	if live.has("why"):
		limits.append(str(live["why"]))
	for i in limits.size():
		limits[i] = limits[i].replace("{kk}", str(live.get("kk", frac(int(act.get("k10", 0)), 10))))
	if tail.begins_with("，") and not inline:        # 按攒的、按晚数加多少，放进括号（句子主干短一点）；金币类留在句子里
		limits.insert(0, tail.substr(1))
		tail = ""
	if inline and live.has("per_now"):               # 实算卡：主句的括号归主句，金币那句只带自己的
		return {"text": text, "limit": "，".join(limits), "money": tail.substr(1), "money_limit": "，".join(money_limits)}
	if inline:                                       # 金币那一截单独给，句子太长时能拆成下一句
		return {"text": text, "limit": "", "money": tail.substr(1), "money_limit": "，".join(limits)}
	return {"text": text + tail, "limit": "，".join(limits)}


## 灌、抽：说成快进、倒退几秒。对着知道多大的物品（自己，或上了架的邻居）按它的格数折成真秒数；
## 不知道多大的按 1 格算（大物品快进得少写在名词解释里，不写「约」）。
static func _water(act: Dictionary, live: Dictionary, tpl: String, n: int, limits: PackedStringArray) -> Dictionary:
	var kind: String = act["a"]
	var who_key: String = act.get("who", default_who(kind))
	var text := tpl                                  # 不写「约」：大物品、离得远的快进得少写在名词解释里（统筹 12-27）
	if kind == "pour":
		if act.get("use", "") != "own":
			text = text.replace("{n}", _arrive_text(n, who_key, live))
	else:                                            # 抽来的照实倒退；灌过去路上漏，写到手的秒数（第三轮审查 1）
		var from_cells := _cells_of(act.get("from", "front"), live, "from_cells")
		text = text.replace("{n}", water_secs(n, from_cells))
		text = text.replace("{m}", _arrive_text(n, who_key, live))
		var from_key: String = act.get("from", "front")
		text = text.replace("{from}", item_name(from_key))   # 「正对面的物品倒退 1.9 秒」   # 「正对面倒退约 1.9 秒」，跟「正对面放块时」一个说法
	var who_text := item_name(who_key)
	if kind == "drain" and not (who_text.begins_with("我方") or who_text.begins_with("自己") or who_text.begins_with("对方")):
		who_text = "我方" + who_text                  # 倒退的是对方的，快进的是我方的，写明
	text = text.replace("{obj}", target(act)).replace("{who}", who_text)
	if kind == "pour" and int(cx.get("cap", 0)) > 0 and int(act.get("n", 0)) >= int(cx["cap"]) * CatalogT.POUR_MAX_PCT / 100:
		limits.append("快进已是最高")                   # 一次快进不超过自己容量的九成：再升级、装配件也不会多（第五轮试玩）
	if live.has("why"):
		limits.append(str(live["why"]))
	return {"text": text, "limit": "，".join(limits)}


## 灌过去到手几秒（第三轮审查 1）：水每走一步漏两成。上了架的按真实对象的距离和格数（PhraseLive 给 dist），
## 几件不一样时写「1.8 到 2.9 秒」的「1.8 到 2.9」；没上架的、对象随场变的按隔一格、1 格算；给自己的不漏。
static func _arrive_text(n: int, who_key: String, live: Dictionary) -> String:
	if live.has("dist") and not (live["dist"] as Array).is_empty():
		var got: Array = []
		for d in live["dist"]:
			var v := water_secs(arrive(n, int(d[0])), int(d[1]))
			if not v in got:
				got.append(v)
		got.sort_custom(func(x, y): return float(x) < float(y))
		return got[0] if got.size() == 1 else "%s 到 %s" % [got[0], got[-1]]
	var steps := 0 if who_key == "self" else 1
	return water_secs(arrive(n, steps), _cells_of(who_key, live, "cells"))


## 水走 steps 步还剩多少（每步 ×(100 − 漏的百分比) ÷ 100，向下取整，和 b_water.pour 一样）。
static func arrive(n: int, steps: int) -> int:
	var keep := 100 - rule("leak_pct")
	var w := n
	for _s in steps:
		w = T.fdiv(w * keep, 100)
	return w


## 对象有几格：自己就是自己的格数；上了架的由 PhraseLive 给（live.cells / from_cells，-1 是几件大小不一）。
static func _cells_of(key: String, live: Dictionary, field: String) -> int:
	if live.has(field):
		return int(live[field])
	if key == "self":
		return int(cx.get("cells", 0))
	return 0


## 按金币、按晚数这类加多少：写成句子「每有 1 金币，方块再重 0.7」，句子长时拆成下一句
const MONEY_PER := {"money": "每有 1 金币", "spent": "当天每花掉 1 金币", "losses": "这一局每输 1 晚",
	"nights": "每打过 1 晚", "delivered": "每完成 1 次委托", "gaps": "架上每空 1 格", "inners": "我方每有 1 件物品里面装着东西",
	"rings": "自己每触发 1 次", "flips": "跷跷板每换 1 次方向"}


## 「再重 0.7」这一截：放块的说成「方块再重」，气泡说「气泡再减重」，按秒的说「再多 0.2 秒」。
static func _more(act: Dictionary, live: Dictionary, k_text: String) -> String:
	var kind: String = act["a"]
	var num := k_text.trim_suffix(" 重量")
	if kind in ["fall", "glue_fall", "fall_as"]:      # 括号里「每有 1 金币，重量 +0.7」（Gemini 小样，统筹 12-27）
		return "重量 +%s" % num
	if kind == "gas":
		return "减重 +%s" % num
	if kind == "pour":
		return "快进 +" + k_text
	var verb: String = {"grow": "那一堆再重 %s", "nail": "多固定 %s 重量", "stash": "多攒 %s 重量", "knock": "多削掉 %s 重量",
		"swallow": "多吃掉 %s 重量", "push": "多推 %s 重量", "carry": "多搬 %s 重量", "turn": "多变 %s 重量",
		"boost_next": "下一个块再重 %s", "boost_all": "以后的块再重 %s"}.get(kind, "")
	if verb != "":
		return verb % num
	if k_text.ends_with(" 秒"):
		return "%s再多 %s" % [{"goo": "减速", "lid": "封住", "open": "加速"}.get(kind, ""), k_text]
	return "再多 %s 重量" % num


## 按快进的秒数取几成（统筹 12-27：物品身上不说「水」）：折成每秒的实数，
## 「每被快进 1 秒，存 8 重量」「快进过头时：每多 1 秒，放一个重 4 的方块」。被快进的按自己的格数折，别的按 1 格。
const PER_SECOND := {"wet": "每被快进 1 秒", "spill": "每多 1 秒", "spill_own": "每多 1 秒", "waste_own": "每浪费 1 秒"}


static func _per_second(act: Dictionary) -> Dictionary:
	var on := str(cx.get("on", "wet"))
	var cells := maxi(1, int(cx.get("cells", 1))) if on == "wet" else 1
	var each := int(act["take_pct"]) * cells * 10      # 1 秒 = 格数 × 1000 滴，按 1/10 算值，再取 take_pct%（×10 留一位小数）
	return {"n_text": frac(each, 10), "pre": str(PER_SECOND.get(on, "每被快进 1 秒")),
		"limits": PackedStringArray(["不超过 %s 重量" % unit(int(act.get("n", 0)), "")])}


## take_pct 写到这么大：攒着一点就拿满 top，等于「攒着东西时固定多加」
const FLAT_TAKE := 1000


## 按什么算（钱、晚数、那一下……）的那一段：{n_text, tail, limits}。
static func _per(act: Dictionary, live: Dictionary, u: String, n: int) -> Dictionary:
	var per: Dictionary = parts()["targets"]["per"].get(act["per"], {"k": "+{k}", "p": "{p}"}).duplicate()
	if act["per"] == "cups" and not act.has("k10") and not act.has("top"):
		return _per_second(act)
	if act["per"] == "cups":                         # 按快进的秒数算的：「被快进的秒数的 6%」
		per["p"] = str(cx.get("ev", "被快进的秒数")) + "的 {p}"
	if act["per"] == "event":                        # 「那一下」说成触发它的那样东西：「掉进水的块重量的 50%」
		var noun := str(cx.get("ev", "那一下"))
		per["k"] = str(per["k"]).replace("那一下", noun)
		var stash: bool = act["a"] == "stash"            # 「攒下滚过去那颗圆球 60% 的重量」「重量是掉进水那些块的 50%」
		if stash and noun == "放下那个块":
			noun = "那个块"                              # 「攒下放下那个块」两个「下」连着断不开句（第八轮试玩，镜子）
		per["p"] = (noun + " {p} 的重量") if stash and not noun.ends_with("水") else (noun + "的 {p}")
		if act["a"] == "boost_next" and noun.ends_with("块"):   # 「下一个块加重，加掉水块重量的 50%」
			per["p"] = noun + "重量的 {p}"
	var out := {"limits": PackedStringArray()}
	if act.has("k10"):
		var k10 := int(live.get("k10", act["k10"]))
		var k_text := ""
		if u == "cup":
			var to_self: bool = act.get("who", default_who(act["a"])) == "self"
			var kk := k10 if to_self else T.fdiv(k10 * (100 - rule("leak_pct")), 100)   # 灌过去也漏两成
			k_text = (frac(kk, 10000) if kk >= 1000 else "%.2f" % (kk / 10000.0)) + " 秒"   # 不到 0.1 秒的写两位小数
		else:
			var div: int = {"sec": 10, "call": 10}.get(u, 1)
			k_text = (str(k10 / 10) if k10 >= 100 and div == 1 else frac(k10, 10 * div)) + (unit_word(u) if u != "" else " 重量")
		out["tail"] = "，" + str(per["k"]).replace("{k}", k_text)
		if act["per"] in MONEY_PER:                  # 金币类写进句子：「每有 1 金币，方块再重 0.7」
			out["tail"] = "，%s，%s" % [MONEY_PER[act["per"]], _more(act, live, k_text)]
			out["inline"] = true
	elif act.has("top") and act["per"] == "stash" and int(act["take_pct"]) >= FLAT_TAKE:
		# 攒着一点就加满：不写换算，只写「攒着东西时多封 2 秒」（卡面第二批，暖水瓶）
		var verb: String = {"goo": "多减速", "lid": "多封", "open": "多加速"}.get(act["a"], "再多")
		out["tail"] = "，攒着东西时%s %s%s" % [verb, unit(int(act["top"]), u), unit_word(u) if u != "" else " 重量"]
		return out
	elif act.has("top"):
		out["tail"] = "，" + take_text(per, int(act["take_pct"]), u)
		out["limits"].append("这样最多多加 %s%s" % [unit(int(act["top"]), u), unit_word(u) if u != "" else " 重量"])   # 第五轮盲读：「加成最高」读成总数
	elif int(act["take_pct"]) == 100 and act["per"] == "stash":   # 「把攒的变成气泡，最高 33 重」（攒的不用掉，第三轮审查 3）
		out["n_text"] = "攒的"
		out["limits"].append("不超过 %s%s" % [unit(n, u), unit_word(u) if u != "" else " 重量"])
	elif int(act["take_pct"]) == 100 and act["per"] == "event" and str(per["p"]).ends_with("的 {p}"):
		out["n_text"] = str(per["p"]).trim_suffix("的 {p}")       # 「削掉对方最重一堆同样多的重量，最高 13 重」
		out["all"] = true
		out["limits"].append("不超过 %s%s" % [unit(n, u), unit_word(u) if u != "" else " 重量"])
	else:
		out["n_text"] = str(per["p"]).replace("{p}", pct(int(act["take_pct"])))
		out["limits"].append("不超过 %s%s" % [unit(n, u), unit_word(u) if u != "" else " 重量"])
	if act["per"] == "stash" and not act["a"] in ["dump", "puff", "hand"]:   # 按攒的算、又不是放攒的：攒的不会用掉
		out["limits"].append("攒的不会用掉")
	if act.has("per_max") and not (act["per"] == "money" and int(act["per_max"]) >= 20):
		var pm: Dictionary = parts()["targets"]["per_max"]
		out["limits"].append(str(pm.get(act["per"], pm.get("_", "算到 {m} 为止"))).replace("{m}", str(act["per_max"])))
	return out


## 「再加几成」跨单位时（方块的重量折成秒），写成「每 100 重量 +0.9 秒」。
static func take_text(per: Dictionary, take: int, u: String) -> String:
	var k_tpl := str(per.get("k", ""))
	if u in ["cup", "sec"] and k_tpl.contains("每 1 "):
		var base := 100 if u == "cup" else 10
		var raw := T.fdiv(take * base, 100)
		return k_tpl.replace("每 1 ", "每 %d " % base).replace("{k}", unit(raw, u) + unit_word(u))
	return "再加上" + str(per["p"]).replace("{p}", pct(take))


const TAG_CHARS := ["沿", "尖", "招", "容", "滑"]
const TAG_NAMES := ["挡板", "尖刺", "嘲讽", "大容量", "防减速"]


## 标签名：几个字的写成「挡板、尖刺和防减速」。
static func tag_name(chs: String) -> String:
	var names := PackedStringArray()
	for ch in chs:
		var k := TAG_CHARS.find(ch)
		names.append(TAG_NAMES[k] if k >= 0 else ch)
	if names.size() <= 1:
		return "".join(names)
	return "、".join(names.slice(0, names.size() - 1)) + "和" + names[names.size() - 1]
