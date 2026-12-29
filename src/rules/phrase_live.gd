## 卡片上写「这件现在的样子」：换过件、套着东西、带凹痕和托付、板材加成都算进去，
## 拼出来的数就是它上场以后真会落的数（试玩第 5 条）。照做、套里那件、敞开、加快这类有折扣的直接写折后。
## 做法：用规则层自己把这一边摆上架（和真打同一份代码），再按每件身上的数拼句子。
class_name PhraseLive
extends RefCounted

const T := preload("res://src/rules/types.gd")
const IO := preload("res://src/rules/data_io.gd")
const Battle_ := preload("res://src/rules/battle.gd")
const Core := preload("res://src/rules/b_core.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")

## 开场就定死、不随场上变的「按什么算」
const STATIC_PER := ["money", "nights", "losses", "delivered", "spent", "gaps", "inners"]
## 挑哪一件随场上变的物品目标
const DYNAMIC_WHO := PhraseT.DYNAMIC_WHO


## 一边阵容（契约三的样子，可以带 def、inner、凹痕开关、板材）→ 每件一张卡片的 lines 和主数。
## 返回 [{cell, id, plank, lines, n}]，阵容有错时返回 [{error}]。
static func side_cards(side: Dictionary, cat: RefCounted = null) -> Array:
	if cat == null:
		cat = CatalogT.default_catalog()
	var b := Core.new()
	var err := Battle_.setup(b, IO.norm(side), {"cells": 9, "items": []}, {"line": 1000}, cat)
	if err != "":
		b.release()
		return [{"error": err}]
	var out: Array = []
	for u in b.units[0] + b.planks[0]:
		out.append(unit_card(b, u))
	b.release()
	return out


## 换件、套、升档、装衬之前：同一格「现在」和「之后」两张卡并排。cell 是那件的最里一格（板材写 -1 再加 plank_index）。
static func preview(now_side: Dictionary, after_side: Dictionary, cell: int, plank_index: int = -1) -> Dictionary:
	return {"now": _pick(side_cards(now_side), cell, plank_index),
		"after": _pick(side_cards(after_side), cell, plank_index)}


static func _pick(cards: Array, cell: int, plank_index: int) -> Dictionary:
	var k := 0
	for c in cards:
		if c.has("error"):
			return c
		if plank_index < 0 and not c["plank"] and c["cell"] == cell:
			return c
		if plank_index >= 0 and c["plank"]:
			if k == plank_index:
				return c
			k += 1
	return {"error": "Nothing in slot %d." % cell}


## 单件卡：不看架上邻居的场合（摊上的货、背囊、战利品、野物，审查二 卡面 0）。
## bi 是阵容里的一件（契约三的样子：id、tier，可带 def、inner、belly、pct、flat、dry、fade 这些）；
## extra 是这一边的 money、ctx（按钱、按晚数算的件要用）。把它单独摆一格建出来，按它自己身上的数拼；
## 不写段名、倍数和此刻快慢，其余和上了架的卡同一个出口。返回 {lines, terms, n}，阵容有错时 {error}。
static func single_card(bi: Dictionary, extra: Dictionary = {}, cat: RefCounted = null) -> Dictionary:
	if cat == null:
		cat = CatalogT.default_catalog()
	var one := bi.duplicate(true)
	one["cell"] = 1
	var side := {"cells": 9, "items": [one]}
	for k in ["money", "ctx"]:
		if extra.has(k):
			side[k] = extra[k]
	var b := Core.new()
	var err := Battle_.setup(b, IO.norm(side), {"cells": 9, "items": []}, {"line": 1000}, cat)
	if err != "" or b.units[0].is_empty():
		b.release()
		return {"error": err if err != "" else "It doesn't fit."}
	var u: T.Unit = b.units[0][0]
	var card := _card(b, u, {"tags": u.tags, "dry": u.dry, "fade": u.fade, "inner_fixed": u.inner_pct > 0})
	b.release()
	return card


static func unit_card(b: Core, u: T.Unit) -> Dictionary:
	var card := _card(b, u, context(b, u))
	card["cell"] = u.cell
	card["id"] = u.c.id
	card["name"] = u.c.name
	card["plank"] = u.is_plank
	return card


static func _card(b: Core, u: T.Unit, cx: Dictionary) -> Dictionary:
	PhraseT.begin_cx(u.c, cx)
	var ov := overrides(b, u, u.c, false, 100)
	var inner_ov: Array = []
	if u.inner != null:
		inner_ov = overrides(b, u, u.inner, true, b.inner_power(u))
	var card := PhraseT.card_of(u.c, ov, u.inner, inner_ov, cx)
	var lines: Array = card["lines"]
	return {"says": card["says"], "lines": lines, "terms": card["terms"], "n": main_number(lines),
		"every": str(card.get("every", "")), "badges": card.get("badges", [])}   # 卡头小标签：一直有的本事（第五轮试玩）            # 卡头写的「每 N 秒」：真正按时触发的那个，和正文一致


## 上了架的场合：多久一次按此刻的真实快慢（加快、最短间隔都算），跨两段的写各一半。
static func context(b: Core, u: T.Unit) -> Dictionary:
	var arms := [b.board.arms[u.side * 3], b.board.arms[u.side * 3 + 1], b.board.arms[u.side * 3 + 2]]
	var cx := {"arms": arms, "tags": u.tags, "dry": u.dry, "fade": u.fade, "inner_fixed": u.inner_pct > 0}
	if u.c.cap > 0:
		var rate := mini(100 + u.speed, b.rate_cap)
		var fill := (u.c.secs * 1000 + rate - 1) / rate
		var gap := (u.c.base_ticks * 100 + b.rate_cap - 1) / b.rate_cap
		cx["every"] = "Every %ss" % PhraseT._frac(maxi(fill, gap), 10)
	if u.segs.size() > 1 and not u.is_plank:
		cx["here"] = ", half in each zone below"
	return cx


## 数为什么和物品表不一样：至多两条，「80% power, plank +20%」。
static func _why(b: Core, u: T.Unit, pct: int, bonus: bool) -> String:
	var out := PackedStringArray()
	if pct != 100:
		out.append("%s power" % _pct_text(pct))
	var eb := b.empty_bonus(u)
	if eb:
		out.append("plank +%s" % _pct_text(eb))
	if u.plank != 100:
		out.append("plank +%s" % _pct_text(u.plank - 100))
	if u.belly != 100:
		out.append("parts +%s" % _pct_text(u.belly - 100))
	if u.pct != 0:
		out.append("perk %s%s" % ["+" if u.pct > 0 else "-", _pct_text(absi(u.pct))])
	if bonus and u.flat_all + u.flat_next:
		out.append("each piece +%d" % (u.flat_all + u.flat_next))
	return ", ".join(out.slice(0, 2))


static func _pct_text(p: int) -> String:
	return PhraseT.cheng(p)


## 卡上的主数：第一行「做什么」里头一个数（大多是落多少）。没有数是 -1。
static func main_number(lines: Array) -> int:
	if lines.is_empty():
		return -1
	# 句子整句写在 on 里（「Every 3s: drop a 30 ball.」），冒号后面才是做什么；「at 80% power」这种百分数不算（深查 3）
	var text := str(lines[0].get("do", ""))
	if text == "":
		var on := str(lines[0].get("on", ""))
		text = on.substr(on.find(": ") + 1)
	var nums := RegEx.create_from_string("([0-9]+)(?:\\.[0-9]+)?(%?)").search_all(text)
	for m in nums:
		if m.get_string(2) == "":
			return m.get_string(1).to_int()
	return -1 if nums.is_empty() else nums[0].get_string(1).to_int()


## 每个口每个动作「现在真会是多少」。borrowed：套着的、照做的（不吃加值，按 pct 出力）。
static func overrides(b: Core, u: T.Unit, c: T.Compiled, borrowed: bool, pct: int) -> Array:
	var res: Array = []
	var full_bonus := not borrowed               # 接满那一下，加值只给头一个落块动作
	for ab in c.abils:
		var a: T.Ability = ab
		var bonus := not borrowed and (a.on != "full" or full_bonus)
		var row: Array = []
		for act in a.acts:
			var lv := _live(b, u, act, pct, bonus)
			if act["a"] in ["fall", "fall_as", "glue_fall"]:
				if bonus and a.on == "full":
					full_bonus = false
				bonus = false
			row.append(lv)
		res.append(row)
	return res


## 照做的全部（第三轮审查 31）：它接满时会做的每一口、每个动作，按我的档次、出 power 的力折好；
## 带条件的写在前面「右边没有物品时，……」，复制不了的（本身是复制）不写。没有可写的返回 {}。
static func _copied_all(b: Core, u: T.Unit, x: T.Unit, power: int) -> Dictionary:
	var c: T.Compiled = b.catalog.recompile(x.c, u.c.tier)
	var mul := (100 + u.pct + b.empty_bonus(u)) * u.belly * u.plank
	var parts := PackedStringArray()
	var keep_cx := PhraseT.A.cx.duplicate()
	for ab in c.abils:
		var a: T.Ability = ab
		if a.on != "full" or a.has_copy:
			continue
		var ovs: Array = []
		for act in a.acts:
			var n := b.amount(u, act, null, power)
			if act["a"] in ["fall", "fall_as", "glue_fall"]:
				n = T.fdiv(n * mul, 1000000)
			ovs.append({"n": n, "resolved": true})
		var row := PhraseT.ability_row(a, ovs)
		var body := PhraseT.A.join_and(Array(row["acts"])).replace(" (", ", ").replace(")", "")   # 这一段要放进括号里，自己不再带括号
		parts.append(body if row["conds"].is_empty() else "%s, %s" % [" and ".join(row["conds"]), body])
	PhraseT.A.cx = keep_cx
	if parts.is_empty():
		return {}
	return {"copy_text": PhraseT.A.join_and(Array(parts)), "why": "at %s power" % _pct_text(power)}


## 照做：它接满时头一个落块，用我的料、按我的档次、出 power 的力，真会落多少。没有落块就只写力道。
static func _copied_fall(b: Core, u: T.Unit, x: T.Unit, power: int) -> Dictionary:
	var c: T.Compiled = b.catalog.recompile(x.c, u.c.tier)
	for ab in c.abils:
		if ab.on != "full" or ab.has_copy:
			continue
		for act in ab.acts:
			if act["a"] == "fall" and (not act.has("per") or act["per"] in STATIC_PER):
				var n := b.amount(u, act, null, power)
				return {"n": T.fdiv(n * (100 + u.pct + b.empty_bonus(u)) * u.belly * u.plank, 1000000), "tpl": "card_fall",
					"why": "%s power" % _pct_text(power),
					"shape": act.get("shape", T.SQ)}
		break
	return {"n": power}


static func _live(b: Core, u: T.Unit, act: Dictionary, pct: int, bonus: bool) -> Dictionary:
	var kind: String = act["a"]
	var static_per: bool = not act.has("per") or act["per"] in STATIC_PER
	match kind:
		"fall", "fall_as", "glue_fall":
			var mul := (100 + u.pct + b.empty_bonus(u)) * u.belly * u.plank
			if not static_per:                         # 随场上变的：底数和每份加值都按倍率折好，说法照旧
				var base := T.fdiv(int(act["n"]) * pct, 100) + (u.flat_all + u.flat_next if bonus else 0)
				var dyn := {"n": T.fdiv(base * mul, 1000000)}
				if act.has("k10"):
					dyn["k10"] = T.fdiv(T.fdiv(int(act["k10"]) * pct, 100) * mul, 1000000)
				return dyn
			var n := b.amount(u, act, null, pct)
			if bonus:
				n += u.flat_all + u.flat_next
			var lv := {"n": T.fdiv(n * mul, 1000000), "resolved": true}
			if act.has("per") and act.has("k10"):        # 按金币、晚数加的那句照留，写上现在加了多少（统筹 12-27）
				lv["per_now"] = T.fdiv(_per_now(b, u, act, pct) * mul, 1000000)
				lv["k10"] = T.fdiv(T.fdiv(int(act["k10"]) * pct, 100) * mul, 1000000)   # 每份加的也乘上加成（第三轮审查 37）
			var why := _why(b, u, pct, bonus)
			if why != "":
				lv["why"] = why
			if kind == "glue_fall":                    # 对面每堵一件多的那份，也按倍率折好
				lv["kk"] = PhraseT._frac(T.fdiv(int(act.get("k10", 0)) * pct / 100 * mul, 1000000), 10)
			return lv
		"copy":
			var who := b.items_of(u, act.get("who", "in"))
			if who.is_empty() or not who[0].c.cap:
				return {}
			var power := T.fdiv(mini(int(act["n"]), 100 * u.c.cap / who[0].c.cap) * pct, 100)
			if act.get("who", "in") in DYNAMIC_WHO:     # 对象随场上变的：写物品表的上限（审查二 卡面 11）
				return {}
			var all := _copied_all(b, u, who[0], power)
			return all if not all.is_empty() else _copied_fall(b, u, who[0], power)
		"pour", "drain":                               # 快进、倒退几秒要按对象的格数折（几件大小不一写 -1）
			var lv := {} if pct == 100 or act.has("per") else {"n": b.amount(u, act, null, pct), "why": "%s power" % _pct_text(pct)}
			if act.has("per") and act.has("k10") and static_per:   # 按金币快进的：主句写现在的秒数，加成那句照留
				lv = {"n": b.amount(u, act, null, pct), "resolved": true, "per_now": _per_now(b, u, act, pct)}
			var to: Array = b.items_of(u, act.get("who", "out"))
			if kind == "drain":
				to = to.slice(0, 1)                        # 抽来的只灌给头一件
				lv["from_cells"] = _cells(b.items_of(u, act.get("from", "front")))
			if not act.get("who", "out") in DYNAMIC_WHO:   # 对象随场变的不按此刻那件的格数写（第三轮审查 38）
				lv["cells"] = _cells(to)
			if not act.get("who", "out") in DYNAMIC_WHO and not to.is_empty():
				lv["dist"] = to.map(func(x): return [_steps(u, x), int(x.c.cells)])   # 每件隔几步、几格：按路上漏的折到手秒数
			return lv
		"open", "speed":
			var who := b.items_of(u, act.get("who", "out" if kind == "open" else "self"))
			var n := b.amount(u, act, null, pct)
			if who.is_empty():
				return {"n": n}
			var vals: Array = []                       # 按每件的格数分（第三轮审查 32）；几件不一样写「1-2」
			for x in who:
				var v := maxi(1, T.fdiv(n, x.c.cells))
				if not v in vals:
					vals.append(v)
			vals.sort()
			var unit_k := "sec" if kind == "open" else "pct"
			if vals.size() == 1:
				return {"n": vals[0]}
			return {"n": vals[0], "n_text": "%s-%s" % [PhraseT.A.unit(vals[0], unit_k), PhraseT.A.unit(vals[-1], unit_k)]}
		"shake":
			for x in b.items_of(u, act.get("who", "self")):
				if x.inner != null:
					return {"n": T.fdiv(mini(b.amount(u, act, null, 100), b.inner_power(x)) * pct, 100)}
			return {}
		"cut", "rush", "tide", "trait", "roll_clock":
			return {}
	if not act.has("n"):
		return {}
	if act.has("per"):
		if not static_per:
			return {}
		var got := {"n": b.amount(u, act, null, pct), "resolved": true}
		if act.has("k10"):
			got["per_now"] = _per_now(b, u, act, pct)
		return got
	return {} if pct == 100 else {"n": b.amount(u, act, null, pct), "why": "%s power" % _pct_text(pct)}


## 按金币、晚数这类现在加了多少（不算加成时的差）。
static func _per_now(b: Core, u: T.Unit, act: Dictionary, pct: int) -> int:
	var plain := act.duplicate()
	plain.erase("per")
	return b.amount(u, act, null, pct) - b.amount(u, plain, null, pct)


## 水从 u 走到 x 要几步（和 b_water.pour 一样：紧挨着 1 步，中间每空一格多 1 步）。
static func _steps(u: T.Unit, x: T.Unit) -> int:
	if x == u:
		return 0
	return x.cell - u.last_cell if x.cell > u.cell else u.cell - x.last_cell


## 几件物品的格数：一样大就是那个数，大小不一是 -1，没有是 0（按 1 格算）。
static func _cells(xs: Array) -> int:
	var n := 0
	for x in xs:
		var c: int = x.c.cells
		if n == 0:
			n = c
		elif n != c:
			return -1
	return n
