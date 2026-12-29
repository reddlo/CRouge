## 卡片句子的一半：一个动作说成什么、对谁（docs/design/22-english.md 第 2 节）。整句的拼法在 phrase.gd。
## 说法全在 data/parts/*.json，这里只按动作的参数挑写法、填数、换单位、配单复数。只读数据，不碰节点。
class_name PhraseActs
extends RefCounted

const T := preload("res://src/rules/types.gd")
const IO := preload("res://src/rules/data_io.gd")
const CatalogT := preload("res://src/rules/catalog.gd")

const SHAPE_NAME := ["block", "ball", "mud", "bubble"]
const SHAPE_MANY := ["blocks", "balls", "mud", "bubbles"]
const SHAPE_Q := ["a block", "a ball", "mud", "a bubble"]     # mud 不可数，前面不加 a
## 对象随场上变的物品目标：照做这类不写折好的力道（审查二 卡面 11）
const DYNAMIC_WHO := ["fullest", "slowest", "opp_fast1", "opp_fast2", "opp_fast3", "opp_full", "opp_outer", "actor"]
const SEG_NAME := {"near": "inner", "mid": "middle", "tip": "outer", "away": "middle or outer", "any": ""}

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
		"sec", "call":
			return frac(n, 10)
	return str(n)


static func unit_word(u: String) -> String:
	return "s" if u in ["cup", "sec"] else ""


## 数前面用 a 还是 an：8、11、18、8x、8xx 念出来是元音开头。
static func a_an(n_text: String) -> String:
	var whole := n_text.get_slice(".", 0)
	return "an" if whole.begins_with("8") or whole in ["11", "18"] else "a"


## 第几次：1st、2nd、3rd、4th、11th。
static func nth(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dth" % n
	return str(n) + str({1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th"))


## 「a 44 block」「38 mud」「a 94 bubble」。
static func one_piece(shape: int, n_text: String) -> String:
	return "%s mud" % n_text if shape == T.SF else "%s %s %s" % [a_an(n_text), n_text, SHAPE_NAME[shape]]


## 几件事连起来：「A and B」「A, B, and C」。前一段里自己有逗号，或后一段换了主语，and 前加逗号。
static func join_and(list: Array) -> String:
	if list.size() <= 1:
		return "" if list.is_empty() else str(list[0])
	var xs := _with_you(list)
	if xs.size() == 2:
		var comma := str(xs[0]).contains(",") or str(xs[0]).contains(" and ") or not is_order(str(xs[1]))
		return "%s%s and %s" % [xs[0], "," if comma else "", xs[1]]
	return "%s, and %s" % [", ".join(xs.slice(0, xs.size() - 1)), xs[-1]]


## 前面已经换了主语（the item on the right skips……）、后一件又是「做什么」的，补上 you；是自己的，写 this item。不然读成那件物品在做。
static func _with_you(xs: Array) -> Array:
	var out: Array = []
	for x in xs:
		var t := str(x)
		if not out.is_empty() and not is_order(str(out[0])):
			t = "you " + t if is_order(t) else ("this item " + t.substr(3) if t.begins_with("it ") else t)
		out.append(t)
	return out


## 这一段是「做什么」（drop、push……）还是「谁怎么样」（the item on the right skips……）。
const SUBJECTS := ["the", "it", "its", "all", "both", "they", "your", "their", "new", "nothing", "pieces", "each", "you", "skips", "this", "that", "those"]


static func is_order(t: String) -> bool:
	var head := t.get_slice(" ", 0)
	return not head in SUBJECTS and not head.is_valid_int()


# ---------- 水 ----------

## 水（滴）折成秒：一格物品一秒接一杯（1000 滴），几格就几倍快。cells ≤ 0 是不知道多大，按 1 格算。
static func water_secs(drops: int, cells: int) -> String:
	return frac(drops, 1000 * maxi(1, cells))


# ---------- 对谁、落在哪 ----------

static func item_name(key: String) -> String:
	return str(parts()["targets"]["items"].get(key, key))


## 放在动词后面：自己写 itself。
static func item_obj(key: String) -> String:
	return "itself" if key == "self" else item_name(key)


## 一件一件说：「each item next to it」；本来就是一件的照写。
static func item_each(key: String) -> String:
	return str(parts()["targets"]["each"].get(key, item_name(key)))


static func is_many(key: String) -> bool:
	return parts()["targets"]["each"].has(key)


## 写明是我方的哪件：「your item on the right」。对方倒退、我方快进的那种句子用。
static func item_mine(key: String) -> String:
	var t := item_name(key) if key != "self" else "this item"
	for pair in [["the items ", "your items "], ["the item ", "your item "], ["all items ", "all your items "], ["3 timed items ", "3 of your timed items "]]:
		if t.begins_with(pair[0]):
			return pair[1] + t.substr(pair[0].length())
	return t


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


## 哪一堆：「your heaviest pile」「their heaviest outer pile」「your inner blocks」「the heaviest pile below」「that pile」。
static func pile_text(spec: Variant, default_side: String) -> String:
	if spec is String:
		return "that pile"
	var own: bool = spec.get("side", default_side) == "own"
	var seg: String = spec.get("seg", "any")
	var shape: String = spec.get("shape", "any")
	var what: String = "" if shape == "any" else str(SHAPE_NAME[T.SHAPE_NAMES.find(shape)]) + " "
	var pick := "lightest" if spec.get("pick", "") == "light" else "heaviest"
	var where := str(SEG_NAME.get(seg, ""))
	if shape != "any" and seg in ["here", "near", "mid", "tip"]:   # 一段里同一种块只有一堆，不用说「最重的」
		var many := str(SHAPE_MANY[T.SHAPE_NAMES.find(shape)])
		if seg == "here":
			return "the %s %s" % [many, "below" if own else "across from it"]
		return "%s %s %s" % ["your" if own else "their", where, many]
	if seg == "here":
		return "the %s pile %s" % [pick, "below" if own else "across from it"]
	return "%s %s %s%spile" % ["your" if own else "their", pick, where + " " if where != "" else "", what]


## 动块动作的宾语：「27 of their heaviest pile」。写的是「最多动这么多」。
static func pile_np(spec: Variant, default_side: String, n_text: String) -> String:
	return "%s of %s" % [n_text, pile_text(spec, default_side)]


## 放块的地方，接在块后面，前面带空格；默认下方不写。
static func land(act: Dictionary) -> String:
	var seg: String = act.get("seg", "here")
	if seg == "here" or act.get("slip", 0):
		return str(cx.get("here", ""))
	return str(parts()["targets"]["land"].get(seg, ""))


static func _zone(seg: String, own: bool) -> String:
	if seg == "here":
		return "the zone below" if own else "the zone across from it"
	if seg == "heavy":
		return "your heaviest zone" if own else "their heaviest zone"
	return "%s %s zone" % ["your" if own else "their", SEG_NAME.get(seg, seg)]


static func target(act: Dictionary) -> String:
	var kind: String = act["a"]
	match kind:
		"fall", "dump", "fish", "fall_as", "glue_fall":
			return land(act)
		"gas", "puff":
			var own: bool = act.get("side", "opp") == "own"
			var seg: String = act.get("seg", "heavy")
			if seg == "heavy":
				return "your heaviest pile" if own else "their heaviest pile"
			return _zone(seg, own)
		"knock", "push", "turn", "nail", "crack", "swallow":
			return pile_text(act.get("pile", {}), "opp")
		"gather", "carry":
			return pile_text(act.get("pile", {}), "own")
		"grow":
			return "that pile"
		"arm_up", "arm_down":
			return _zone(act.get("seg", "tip"), kind == "arm_up")   # 少算一次动的总是对方那头
		"gas_drift":
			return "your bubbles" if act.get("side", "opp") == "own" else "their bubbles"
		"pin":
			return _zone(act.get("seg", "here"), act.get("side", "own") == "own")
		"drain":
			return item_name(act.get("from", "front"))
	return item_name(act.get("who", default_who(kind)))


# ---------- 一个动作 ----------

## 动作说成什么。live 是 PhraseLive 算好的「现在真会是多少」（n、resolved、why、tpl、shape、kk、k10、cells）。
## 返回 {text, paren, tail, pre, after}：paren 写进这个动作后面的括号，tail 用逗号接在后面（up to 40），
## pre 是「每被快进 1 秒」这种句首，more 是同一个动作的第二件事，after 是跟在这一句后面的整句（When the slow ends, ……）。
static func act_text(act: Dictionary, live: Dictionary = {}) -> Dictionary:
	var kind: String = act["a"]
	var who: String = act.get("who", default_who(kind))
	var out := {"text": "", "paren": PackedStringArray(), "tail": PackedStringArray(), "pre": "", "more": "", "after": PackedStringArray()}
	if live.has("copy_text"):                        # 架上的复制：会复制到的每件事都写（第三轮审查 31）
		out["text"] = "copy %s %s" % [item_obj(who), live["why"]]
		out["paren"].append(str(live["copy_text"]))
		return out
	var pa: Dictionary = parts()["actions"].get(kind, {})
	var n: int = live.get("n", act.get("n", 0))
	var has_per: bool = act.has("per") and not live.get("resolved", false)
	var u: String = pa.get("unit", "")
	var tpl := _template(act, live, pa, n, has_per)
	if kind == "tide":
		n = absi(n)
	if live.has("tpl"):
		u = ""                                       # 换了说法（照它放一个 N 的方块），N 是重量
	var n_text := unit(n, u)
	if u == "cup":                                   # 快进、倒退几秒：按对象格数折秒，不知道多大按 1 格；扣掉路上漏的
		n_text = _arrive_text(n, who, live) if kind == "pour" else water_secs(n, _cells_of(act.get("from", "front"), live, "from_cells"))
	n_text = str(live.get("n_text", n_text))
	if pa.has("limit"):
		out["paren" if kind == "glue_fall" else "tail"].append(_kk(str(pa["limit"]), act, live).replace("{n}", unit(n, u)))
	if kind == "copy" and who in DYNAMIC_WHO:
		out["paren"].append(str(pa["limit_dyn"]))
	if has_per:
		var got := _per(act, live, u, n, pa)
		n_text = got.get("n_text", n_text)
		tpl = got.get("tpl", tpl)
		out["pre"] = got.get("pre", "")
		out["paren"].append_array(got["paren"])
		out["tail"].append_array(got["tail"])
	elif live.has("per_now"):                        # 实算卡：主句写现在的数，「+0.7 per coin」照留，写上现在加了多少
		var got := _per(act, live, u, n, pa)
		out["paren"].append_array(got["paren"])
		out["tail"].append_array(got["tail"])
		if int(live["per_now"]) > 0:
			var now := _arrive_text(int(live["per_now"]), who, live) if u == "cup" else unit(int(live["per_now"]), u)
			out["paren"].append("now +%s%s" % [now, unit_word(u)])
	var text := _fill(tpl, act, live, n, n_text, who)
	if pa.has("card_more"):                          # 一个动作两件事（倒退几秒 + 快进几秒）：分开给，句子长时能拆
		out["more"] = _fill(str(pa["card_more"]), act, live, n, n_text, who)
	if kind == "goo":
		text = _goo_text(text, act, n, n_text, has_per, out)
	if kind == "pour" and not has_per and int(cx.get("cap", 0)) > 0 and int(act.get("n", 0)) >= int(cx["cap"]) * CatalogT.POUR_MAX_PCT / 100:
		out["paren"].append("the max")                # 一次快进不超过自己容量的九成：再升级、装配件也不会多（第五轮试玩）
	if kind == "push" and act.get("over", 0) and str(act.get("pile", {}).get("seg", "any")) != "near":
		out["paren"].append("even past the center")   # 别的推到中心就停，这几件能一直推到另一边
	if act.get("slip", 0):
		out["paren"].append(str(parts()["targets"]["land"]["slip"]))
	if live.has("why"):
		out["paren"].append(str(live["why"]))
	out["text"] = text
	return out


## 挑写法：同一个动作按对象、哪一方、是不是实数各有一种说法。
static func _template(act: Dictionary, live: Dictionary, pa: Dictionary, n: int, has_per: bool) -> String:
	var kind: String = act["a"]
	var who: String = act.get("who", default_who(kind))
	var key := "card"
	if live.has("tpl"):
		key = str(live["tpl"])
	elif kind == "tide" and n < 0:
		key = "card_neg"
	elif kind == "pour" and act.get("use", "") == "own":
		key = "card_own"
	elif kind == "prick" and n:
		key = "card_n"
	elif kind == "push" and act.get("dir", "in") == "out" and str(act.get("pile", {}).get("seg", "") if act.get("pile", {}) is Dictionary else "") == "tip":
		key = "card_sink"                            # 外侧再往外推就掉水（校尺念读：「推向外侧」读不懂）
	elif kind == "push" and act.get("over", 0) and str(act.get("pile", {}).get("seg", "")) == "near":
		key = "card_over"                            # 内侧的再往里推，就过中心到另一边了
	elif kind == "push" and str(act.get("pile", {}).get("seg", "") if act.get("pile", {}) is Dictionary else "") == "here":
		key = "card_far"                             # 「below in」连着读不通：方向写在前面
	elif act.get("side", "") == "opp" and pa.has("card_opp"):
		key = "card_opp"
	elif act.get("pull", 0):
		key = "card_pull"
	elif kind == "roll_clock" and act.get("set", "") == "ripe":
		key = "card_ripe"
	elif kind == "copy" and who in DYNAMIC_WHO:
		key = "card_dyn"
	elif int(act.get("ticks", 0)) >= rule("end_tick") and pa.has("card_whole"):
		key = "card_whole"
	elif kind == "hand" and n >= 9999:
		key = "card_all"                             # v 9999 就是全部
	elif kind == "dump" and who != "self":
		key = "card_other"
	elif kind == "dump" and cx.get("saves", false):
		key = "card_it"                              # 卡上写着 save、eat 的：全放下来就说 drop it all（22 第 2 节）
	elif who == "self" and pa.has("card_self"):
		key = "card_self"
	elif has_per and not act.has("k10") and not act.has("top") and act["per"] != "cups":
		key = "card_per"
	return str(pa.get(key, pa.get("card", kind)))


static func _kk(t: String, act: Dictionary, live: Dictionary) -> String:
	return t.replace("{kk}", str(live.get("kk", frac(int(act.get("k10", 0)), 10))))


## 把写法里的 {空} 填上。
static func _fill(tpl: String, act: Dictionary, live: Dictionary, n: int, n_text: String, who: String) -> String:
	var kind: String = act["a"]
	var shape: int = live.get("shape", act.get("shape", 0)) if kind != "gas" and kind != "puff" else T.GS
	if kind in ["fall", "glue_fall"] and act.get("seg", "") in ["spread", "ends"]:
		return _spread(shape, act["seg"] == "spread", n_text)
	if kind in ["gas", "puff"] and act.get("seg", "") == "spread":
		var sides := "your" if act.get("side", "opp") == "own" else "their"
		if n_text.is_valid_float() and kind == "gas":
			return "add 3 bubbles under all 3 of %s zones, %s total" % [sides, n_text]
		return "add 3 bubbles worth %s under all 3 of %s zones" % ["all saved weight" if kind == "puff" else n_text, sides]
	var many := is_many(who)
	var from: String = act.get("from", "front")
	var subject := item_mine(who) if kind == "drain" else item_name(who)
	var text := tpl.replace("{one}", one_piece(shape, n_text)).replace("{a}", a_an(n_text)).replace("{n}", n_text)
	text = text.replace("{pn}", pile_np(act.get("pile", {}), "own" if kind in ["gather", "carry"] else "opp", n_text))
	text = text.replace("{who}", subject).replace("{each}", item_each(who))
	text = text.replace("{s}", "" if many else "s").replace("{es}", "" if is_many(from) else "es").replace("{has}", "have" if many else "has")
	text = text.replace("{from}", item_name(from)).replace("{inwho}", "" if who == "self" else " " + item_each(who))
	if kind == "drain":
		text = text.replace("{m}", _arrive_text(n, who, live))
	text = text.replace("{obj}", item_obj(who) if kind in ["goo", "lid", "open", "wipe", "copy", "hand", "pour"] else target(act))
	text = text.replace("{land}", land(act)).replace("{ticks}", unit(int(act.get("ticks", 0)), "sec"))
	text = text.replace("{qshape}", SHAPE_Q[shape]).replace("{ns}", "" if n_text == "1" else "s")
	if kind == "push":
		text = text.replace("to the other side", "to your side" if act.get("pile", {}) is Dictionary and act["pile"].get("side", "opp") == "opp" else "to their side")
	text = text.replace("{to}", SHAPE_MANY[act["to"]] if act.get("to", null) is int else "")
	text = text.replace("{dir}", str(act.get("dir", "in"))).replace("{tag}", tag_name(str(act.get("tag", ""))))
	text = text.replace("{k}", str(parts()["targets"]["traits"].get(act.get("k", ""), act.get("k", ""))))
	text = text.replace("{side}", "your" if act.get("side", "own" if kind == "prick" else "opp") == "own" else "their")
	text = text.replace("item to trigger triggers", "item triggers")
	if text.contains("{give}"):
		text = text.replace("{give}", one_piece(T.SQ, str(T.fdiv(n * int(act.get("give", 50)), 100))))
	return text


## 分到几段各放一份，写总数：「drop 3 blocks, one per zone, 90 total」。
static func _spread(shape: int, all_zones: bool, n_text: String) -> String:
	if shape == T.SF:
		return "drop %s mud over %s" % [n_text, "all 3 zones" if all_zones else "the inner and outer zones"]
	return "drop %d %s, %s, %s total" % [3 if all_zones else 2, SHAPE_MANY[shape],
		"one per zone" if all_zones else "inner and outer", n_text]


## 减速：一次最多 goo_cap 拍，写封顶后的真数；多出来的当场变成多重的泥巴，直接写出来（第五轮试玩：卡上不许有假数）。
static func _goo_text(text: String, act: Dictionary, n: int, n_text: String, has_per: bool, out: Dictionary) -> String:
	var cap := rule("goo_cap")
	var cap_text := unit(cap, "sec")
	var tiers: Array = CatalogT.default_catalog().prices.get("tier", [100, 100, 100, 100])
	var tier_pct := int(tiers[clampi(int(cx.get("tier", 0)), 0, tiers.size() - 1)])
	if n > cap or (has_per and n >= cap):
		text = text.replace("for %ss" % n_text, "for %ss" % cap_text)
	if has_per:
		if n >= cap:                                  # 底数已经到顶：再按攒的、按金币加也不会更久
			out["paren"].clear()
			out["tail"].clear()
			out["paren"].append("the max")
		else:
			out["paren"].append("%ss at most, the rest drops as mud" % cap_text)
		return text
	if n > cap:
		var spill := T.fdiv(rule("goo_spill") * (n - cap) * tier_pct, 100 * rule("ticks_per_sec"))
		if spill > 0:
			out["more"] = "drop %d mud" % spill
		else:
			out["paren"].append("the max")
	if act.get("keep", 0):                           # 写了 keep 的：减速结束时在我方放一团（统筹 12-27）
		var w := T.fdiv(rule("goo_w_per_sec") * mini(n, cap) * tier_pct, 100 * 10)
		if w > 0:
			out["after"].append("When the slow ends, drop %d mud" % w)
	return text


## 灌过去到手几秒（第三轮审查 1）：水每走一步漏两成。上了架的按真实对象的距离和格数（PhraseLive 给 dist），
## 几件不一样时写「1.8-2.9」；没上架的、对象随场变的按隔一格、1 格算；给自己的不漏。
static func _arrive_text(n: int, who_key: String, live: Dictionary) -> String:
	if live.has("dist") and not (live["dist"] as Array).is_empty():
		var got: Array = []
		for d in live["dist"]:
			var v := water_secs(arrive(n, int(d[0])), int(d[1]))
			if not v in got:
				got.append(v)
		got.sort_custom(func(x, y): return float(x) < float(y))
		return got[0] if got.size() == 1 else "%s-%s" % [got[0], got[-1]]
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


# ---------- 按什么算 ----------

## 按快进的秒数取几成：折成每秒的实数，写成句首「For every 1s it skips ahead」。
const PER_SECOND := {"wet": "For every 1s it skips ahead", "spill": "For every 1s of its extra time",
	"spill_own": "For every 1s of your extra time", "waste_own": "For every 1s of your wasted time"}
## take_pct 写到这么大：攒着一点就拿满 top，等于「攒着东西时固定多加」
const FLAT_TAKE := 1000


## 按什么算（钱、晚数、那一下……）的那一段：{n_text, tpl, pre, paren, tail}。
static func _per(act: Dictionary, live: Dictionary, u: String, n: int, pa: Dictionary) -> Dictionary:
	var per_key: String = act["per"]
	var words: Dictionary = parts()["targets"]["per"].get(per_key, {"k": "+{k}", "p": "{p}"})
	var out := {"paren": PackedStringArray(), "tail": PackedStringArray()}
	var top := "up to %s%s" % [unit(n, u), unit_word(u)]
	if act.has("k10"):
		out["paren"].append(str(words["k"]).replace("{k}", _k_text(act, live, u)))
	elif act.has("top") and per_key == "stash" and int(act["take_pct"]) >= FLAT_TAKE:
		out["paren"].append("+%s%s if it has saved weight" % [unit(int(act["top"]), u), unit_word(u)])
		return out
	elif act.has("top"):
		out["paren"].append(_take_text(words, int(act["take_pct"]), u))
		out["paren"].append("up to +%s%s" % [unit(int(act["top"]), u), unit_word(u)])
	elif per_key == "cups":
		var on := str(cx.get("on", "wet"))
		var cells := maxi(1, int(cx.get("cells", 1))) if on == "wet" else 1
		out["n_text"] = frac(int(act["take_pct"]) * cells * 10, 10)   # 1 秒 = 格数 × 1000 滴，按 1/10 算值，再取 take_pct%
		out["pre"] = str(PER_SECOND.get(on, PER_SECOND["wet"]))
		out["tail"].append(top)
	elif per_key == "event":                          # 「那一下」就是触发它的那样东西，前面刚说过，写 it
		var all := int(act["take_pct"]) == 100
		out["n_text"] = "all of it" if all else "%s of %s" % [pct(int(act["take_pct"])), "it" if act["a"] in ["fall", "gas"] else "its weight"]
		out["tpl"] = str(pa.get("card_event_all" if all else "card_event", pa.get("card_per", pa.get("card", ""))))
		out["tail"].append(top)
	else:
		out["n_text"] = "its saved weight" if per_key == "stash" and int(act["take_pct"]) == 100 else str(words["p"]).replace("{p}", pct(int(act["take_pct"])))
		out["tail"].append(top)
	if per_key == "stash":                            # 按攒的算、又不是放攒的：攒的不会用掉
		out["paren"].append("keeps the saved weight")
	if act.has("per_max") and not (per_key == "money" and int(act["per_max"]) >= 20):
		var pm: Dictionary = parts()["targets"]["per_max"]
		out["paren"].append(str(pm.get(per_key, pm["_"])).replace("{m}", str(act["per_max"])))
	return out


## 每份加多少：「0.7」「0.2s」。灌过去也漏两成；不到 0.1 秒的写两位小数。
static func _k_text(act: Dictionary, live: Dictionary, u: String) -> String:
	var k10 := int(live.get("k10", act["k10"]))
	if u == "cup":
		var to_self: bool = act.get("who", default_who(act["a"])) == "self"
		var kk := k10 if to_self else T.fdiv(k10 * (100 - rule("leak_pct")), 100)
		return (frac(kk, 10000) if kk >= 1000 else "%.2f" % (kk / 10000.0)) + "s"
	var div: int = {"sec": 10, "call": 10}.get(u, 1)
	return (str(k10 / 10) if k10 >= 100 and div == 1 else frac(k10, 10 * div)) + unit_word(u)


## 「再加几成」跨单位时（方块的重量折成秒），写成「+0.9s per 100 weight of blocks below」。
static func _take_text(words: Dictionary, take: int, u: String) -> String:
	if u in ["cup", "sec"]:
		var base := 100 if u == "cup" else 10
		return str(words["k"]).replace("{k}", unit(T.fdiv(take * base, 100), u) + unit_word(u)).replace("per weight", "per %d weight" % base).replace("per saved", "per %d saved" % base)
	return "+" + str(words["p"]).replace("{p}", pct(take))


const TAG_CHARS := ["沿", "尖", "招", "容", "滑"]
const TAG_NAMES := ["Wall", "Spike", "Bait", "Roomy", "No Slow"]


## 标签名：几个字的写成「Wall, Spike and No Slow」。
static func tag_name(chs: String) -> String:
	var names := PackedStringArray()
	for ch in chs:
		var k := TAG_CHARS.find(ch)
		names.append(TAG_NAMES[k] if k >= 0 else ch)
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, names.size() - 1)) + " and " + names[names.size() - 1]
