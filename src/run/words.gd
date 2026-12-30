class_name RunWords
## 剧情线写的字：摊主开口（stalls.json、barks.json）、结局换句（ending_lines.json）、第一屏和顶栏（opening.json）。

## 场面文字里除 bind 变量以外能用的占位符（契约七第四节）。缺数据的那一句整句不出。
const FILL := ["dianzi_n", "fengkou_n", "report", "report_item", "knots", "handle_nights", "flaw_nick", "foe", "next_foe",
	"next_trick", "vote:", "dianzi_gap", "old.run", "old.ate", "old.lost_night", "old.lost_to", "old.quest_to", "helped_most"]

static var _cache: Dictionary = {}


static func _json(name: String) -> Dictionary:
	if not _cache.has(name):
		var path := "res://data/story/%s.json" % name
		_cache[name] = RunData.read_json(path, {}) if FileAccess.file_exists(path) else {}
	return _cache[name]


static func opening() -> Dictionary:
	return _json("opening")


## 路口卡片上那一句。
static func stall_map(s: Dictionary, who: String) -> String:
	var arr: Array = _json("stalls").get("people", {}).get(who, {}).get("map", [])
	if arr.is_empty():
		return "A few things on the table."
	return str(arr[RunRng.roll(s, "map", arr.size())]["text"])


## 走进摊子第一句：barks 的 stall 里带条件、条件满足的先挑；挑不到用 stalls 的 open，没读过的先。
## 统筹 12-27：带条件的一局只说一次（按句子本身记，不按填进去的物品名记，免得「某某是空的」换个名字一直说）；
## 说过就落回平常那几句轮着说，同一家连着两次不说同一句。
static func stall_open(s: Dictionary, who: String) -> String:
	var bark: Array = _json("barks").get("people", {}).get(who, {}).get("stall", [])
	for i in bark.size():
		var b: Variant = bark[i]
		if b is Dictionary and b.get("when") is Dictionary and not _said_once(s, who, "stall", i):
			var seen := _when(s, b["when"], who)
			if seen != "":
				var t := fill_text(str(b["text"]).replace("{seen}", seen if seen != "*" else "").replace("{flaw_nick}", _flaw_nick(s) if _flaw_nick(s) != "" else "flaw"))
				_say_once(s, who, "stall", i)
				return _last(s, who, "stall", _mark(s, t))
	# 带 trait 的句子说的是特色（「有一件跟你已有的一样」）：特色那天没生效就跳过，免得说没有的事
	var quiet := RunTraits.of(s, who, "*").is_empty()
	var arr: Array = _json("stalls").get("people", {}).get(who, {}).get("open", []).filter(
		func(o): return not (quiet and bool(o.get("trait", false))))
	var texts: Array = arr.map(func(o): return str(o["text"]))
	return _last(s, who, "stall", _rotate(s, who, "stall", texts)) if not texts.is_empty() else "Take a look."


## 不开店的几位（垫子、封口坛）：带条件的招呼到不了摊子上，放到它们露面的场面里，最后接一句（统筹 12-27 写作线第 7 条）。
## 只挑带条件、条件满足、这一局没说过的；挑不到返回空字典，场面照原样。
const SCENE_BARKERS := ["垫子", "封口"]


static func scene_bark(s: Dictionary, who: String) -> Dictionary:
	if not SCENE_BARKERS.has(who):
		return {}
	var bark: Array = _json("barks").get("people", {}).get(who, {}).get("stall", [])
	for i in bark.size():
		var b: Variant = bark[i]
		if not (b is Dictionary and b.get("when") is Dictionary and not (b["when"] as Dictionary).is_empty()) or _said_once(s, who, "stall", i):
			continue
		var seen := _when(s, b["when"], who)
		if seen == "":
			continue
		var filled: Variant = fill_line(s, str(b["text"]).replace("{seen}", seen if seen != "*" else "that one"))
		if filled == null or str(filled).contains("{"):
			continue
		_say_once(s, who, "stall", i)
		return {"who": who, "text": str(filled)}
	return {}


## 平常那几句轮着说：没说过的先；都说过了挑一句跟这一家上回不同的（只有一句就只能是它）。
static func _rotate(s: Dictionary, who: String, kind: String, texts: Array) -> String:
	for t in texts:
		if not _read(s, str(t)):
			return _mark(s, str(t))
	# 都说过了：从上回那句的下一句起轮（不动随机数，免得挪了路口的抽法）
	var last := str(s.get("last_said", {}).get("%s/%s" % [who, kind], ""))
	var at := texts.find(last)
	return str(texts[(at + 1) % texts.size()])


static func _said_once(s: Dictionary, who: String, kind: String, i: int) -> bool:
	return s.get("said_once", []).has("%s/%s/%d" % [who, kind, i])


static func _say_once(s: Dictionary, who: String, kind: String, i: int) -> void:
	if not s.has("said_once"):
		s["said_once"] = []
	s["said_once"].append("%s/%s/%d" % [who, kind, i])


static func _last(s: Dictionary, who: String, kind: String, t: String) -> String:
	if not s.has("last_said"):
		s["last_said"] = {}
	s["last_said"]["%s/%s" % [who, kind]] = t
	return t


## 夜战打完，对手说的一句（统筹 12-27 写作线第 2 条）：barks.json 里那位的 you_win（你赢了它）或 you_lose。
## 规矩同招呼：带条件、条件满足的一局只说一次，先说；说过就落回不带条件的几句轮着说，同一位连着两次不说同一句。
## 占位符缺数据的整句跳过。没写这一位（路边野物、往局的旧提手）返回空字典，画面就不显示。
static func after_fight(s: Dictionary, who: String, won: bool) -> Dictionary:
	var kind := "you_win" if won else "you_lose"
	var arr: Array = _json("barks").get("people", {}).get(who, {}).get(kind, [])
	var plain: Array = []
	for i in arr.size():
		var b: Variant = arr[i]
		if not b is Dictionary:
			continue
		var cond: bool = b.get("when") is Dictionary and not (b["when"] as Dictionary).is_empty()
		if cond and _said_once(s, who, kind, i):
			continue
		var seen := _when(s, b["when"], who) if cond else "*"
		if seen == "":
			continue
		var filled: Variant = fill_line(s, str(b["text"]).replace("{seen}", seen if seen != "*" else "that one"))
		if filled == null or str(filled).contains("{"):
			continue
		if cond:
			_say_once(s, who, kind, i)
			return {"who": who, "show": who_show(who), "text": _last(s, who, "fight", _mark(s, str(filled)))}
		plain.append(str(filled))
	if plain.is_empty():
		return {}
	return {"who": who, "show": who_show(who), "text": _last(s, who, "fight", _rotate(s, who, "fight", plain))}


static func _read(s: Dictionary, t: String) -> bool:
	return s.get("read_lines", []).has(t)


static func _mark(s: Dictionary, t: String) -> String:
	if not s.has("read_lines"):
		s["read_lines"] = []
	s["read_lines"].append(t)
	return t


## 招呼、战后那句认的条件（barks.json 的 when_keys）。写了这张表以外的键报错、这句不出，不当成立（统筹 12-27 写作线第 3 条）。
const BARK_WHEN := ["shelf", "last_night", "sky", "day", "flags_all", "flags_none", "got", "flaw", "runs_min", "open"]


## 条件满足返回「看见的那件」的名字（没有就 *），不满足返回空串。who 是开口的那位（got、flaw 看它自己）。
static func _when(s: Dictionary, w: Dictionary, who: String = "") -> String:
	for k in w:
		if not BARK_WHEN.has(str(k)):
			push_error("招呼的条件不认得：%s（%s）" % [str(k), who])
			return ""
	var seen := "*"
	for cond in w.get("shelf", []):
		if not RunScenesData.shelf_ok(s, cond):
			return ""
		for h in s["shelf"]:
			if RunScenesData.match_item(s, h, cond.get("count", {})):
				seen = str(RunData.item(str(h["id"]))["name"])
				break
	if w.has("last_night"):
		var hist: Array = s["history"]
		if hist.is_empty() or (int(hist[-1]["winner"]) == 0) != (str(w["last_night"]) == "win"):
			return ""
	if w.has("open") and not RunRules.unlocked(s, str(w["open"])):
		return ""  # 没开的东西居民不提（14 第三节）
	if w.has("sky") and not sky_ok(s, str(w["sky"])):
		return ""
	if w.has("day"):
		var d: Array = w["day"]
		if int(s["day"]) < int(d[0]) or int(s["day"]) > int(d[-1]):
			return ""
	for f in w.get("flags_all", []):
		if not s["flags"].has(f):
			return ""
	for f in w.get("flags_none", []):
		if s["flags"].has(f):
			return ""
	if w.has("runs_min") and int(s.get("run_no", 1)) < int(w["runs_min"]):
		return ""
	var me: Dictionary = s.get("people", {}).get(who, {})
	if w.has("flaw"):
		var f := str(me.get("flaw", ""))
		if (f != "" and f != "0") != bool(w["flaw"]):
			return ""  # true：它身上正带着你转给它的缺陷；false：没带
	if w.has("got"):
		var got: Array = me.get("got", [])
		for q in (w["got"] if w["got"] is Array else [w["got"]]):
			var n: int = int(q) if (q is int or q is float) else int(RunQuests.by_id(str(q), s).get("n", -1))
			if not got.has(n):
				return ""  # 编号或托付 id 都认；要它收到过你送的这一件
	return seen


## 天色：early 只认第一步，late 只认第三步（审查二 剧情 10）。
static func sky_ok(s: Dictionary, sky: String) -> bool:
	match sky:
		"early":
			return int(s["step"]) == 1
		"late":
			return int(s["step"]) == 3
	return true


## 契约七第四节的占位符取值。返回 null 是缺数据：这一句整句不出，不拿「那件」顶。
static func fill_value(s: Dictionary, key: String) -> Variant:
	var hist: Dictionary = s.get("hist", {})
	var day := int(s.get("day", 1))
	if key.begins_with("vote:"):
		var total := 39 if s.get("flags", {}).has("一堆.少一粒") else int(s.get("grains", 40))
		var a := key.trim_prefix("vote:")
		var yes := total if a == "all" else int(a)
		return "%d to %d" % [yes, maxi(0, total - yes)]
	if key.begins_with("old."):
		var ov: Variant = _old_value(s, key.trim_prefix("old."))
		if ov != null and key in ["old.quest_to", "old.lost_to"]:
			return who_show(str(ov))  # 给玩家看用显示名；要原名（数据里的 who）的地方直接调 _old_value
		return ov
	match key:
		"dianzi_n":
			return RunEvents.count_words(RunEvents.dianzi_count(s))  # 算法只留骨架那一份（歇过以后从一数起）
		"fengkou_n":
			return RunEvents.count_words(int(hist.get("fengkou_n", 2007)) + day - 1)
		"dianzi_gap":
			# 封口门口的晚数比垫子的数多几（day1_again「去数两个数差几」），按真差填
			var gap := int(hist.get("fengkou_n", 2007)) + day - 1 - RunEvents.dianzi_count(s)
			return RunEvents.count_words(absi(gap))
		"knots":
			return RunEvents.count_words(int(hist["daodao_knots"])) if int(hist.get("daodao_knots", 0)) > 0 else null
		"flaw_nick":
			var nick := _flaw_nick(s)
			return nick if nick != "" else null
		"foe":
			var tn: Dictionary = s.get("tonight", {})
			return RunWords.who_show(str(tn["name"])) if str(tn.get("name", "")) != "" else null
		"next_foe":
			var nf := RunFoes.next_foe(s)
			return RunWords.who_show(str(nf["name"])) if str(nf.get("name", "")) != "" else null
		"next_trick":
			var nt := RunFoes.next_foe(s)
			return str(nt["trick"]) if str(nt.get("trick", "")) != "" else null
		"report", "report_item":
			var rp: Variant = s.get("report", hist.get("report", {}))
			var v := str(rp.get("text" if key == "report" else "item", "")) if rp is Dictionary else ""
			return v if v != "" else null
		"handle_nights":
			var hn := int(hist.get("handle_nights", 0))
			return qty(hn) if hn > 0 else null
		"helped_most":
			var hm := helped_most(s)
			return who_show(hm) if hm != "" else null
	return null


## 这一局你帮得最多的那位（帮人、送到委托都算，state.helps）；一样多取最后帮的那位；一次没帮过是空串。
## 结局里「这局你帮得最多的那位来送你」用（统筹 12-27 写作线第 6 条）。
static func helped_most(s: Dictionary) -> String:
	var helps: Dictionary = s.get("helps", {})
	var best := ""
	var n := 0
	for who in helps:
		var k := int(helps[who])
		if k > n or (k == n and k > 0 and str(who) == str(s.get("last_help", ""))):
			best = str(who)
			n = k
	return best


## 数量念法：一律阿拉伯数字（22 号第 1 节第 6 条）。
static func qty(n: int) -> String:
	return str(n)


## 昨晚那场垫子报的那句（盲评 12-27 改成人话）：接在「Last night,」后面，
## 「when they filled bucket 3, you were 2 lighter」；赢的一边装满最后一桶那一刻，你这边比对方轻（重）多少。
## 那一下晚了的是我这边最久没触发的那件。打平或没有记录返回空（这句整句不出）。
static func battle_report(sum: Dictionary) -> Dictionary:
	var w := int(sum.get("winner", -1))
	if w != 0 and w != 1:
		return {}
	var y := 0
	for c in sum.get("calls", []):
		if int(c["side"]) == w:
			y = maxi(y, int(c["n"]))
	var who := "you" if w == 0 else "they"
	var when := "before anyone filled a bucket" if y <= 0 else "when %s filled bucket %d" % [who, y]
	var p: Array = sum.get("pressure", [0, 0])
	var diff := int(p[0]) - int(p[1]) if p.size() >= 2 else 0
	var text := when + (", you were %d %s" % [absi(diff), "lighter" if diff < 0 else "heavier"] if diff != 0 else ", both sides weighed the same")
	var late := ""
	var idle := -1
	for r in sum.get("shares", []):
		if int(r.get("idle", 0)) > idle:
			idle = int(r.get("idle", 0))
			late = str(r.get("name", ""))
	return {"text": text, "item": late}


## 存档那一局（最近一局的往局记录）的 run、ate、lost_night、lost_to、quest_to、quest_dent。
static func _old_value(s: Dictionary, k: String) -> Variant:
	var past: Array = s.get("past", [])
	if past.is_empty():
		return null
	var p: Dictionary = past[-1]
	match k:
		"run":
			return RunEvents.count_words(int(p.get("run", 0))) if int(p.get("run", 0)) > 0 else null
		"ate":
			var nm := str(RunData.item(str(p.get("swallowed", {}).get("id", ""))).get("name", ""))
			return nm if nm != "" else null
		"lost_night":
			return RunEvents.count_words(int(p["lost_night"])) if int(p.get("lost_night", 0)) > 0 else null
	var v := str(p.get(k, ""))
	return v if v != "" else null


## 把一句里契约七的占位符都换掉。有一处缺数据就返回 null（整句不出）；bind 变量和别的 {…} 原样留着。
static func fill_line(s: Dictionary, text: String) -> Variant:
	var t := text
	for m in RegEx.create_from_string("\\{([a-z_]+(?:[.:][a-z_0-9]+)?)\\}").search_all(text):
		var key := m.get_string(1)
		if not FILL.has(key) and not (key.begins_with("vote:") and FILL.has("vote:")):
			continue
		var v: Variant = fill_value(s, key)
		if v == null:
			return null
		t = t.replace(m.get_string(0), str(v))
	return t


## 结局里换掉的那一句：结局二看吞下的那件，其余看架上最沉的那件。
static func ending_swap(s: Dictionary, scene_id: String, frames: Array, swallowed: Dictionary) -> Array:
	var e: Dictionary = _json("ending_lines").get("endings", {}).get(scene_id, {})
	if e.is_empty():
		return frames
	var h := swallowed if scene_id == "ending_moved" and not swallowed.is_empty() else _heaviest(s)
	if h.is_empty():
		return frames
	var it := RunData.item(str(h["id"]))
	var line := ""
	for key in ["by_id", "by_fam", "by_size"]:
		var table: Variant = e.get(key, {})
		var k := str(h["id"]) if key == "by_id" else (str(it.get("fam", "")) if key == "by_fam" else str(it.get("cells", 1)))
		if table is Dictionary and table.has(k):
			line = str(table[k])
			break
	if line == "":
		return frames
	line = line.replace("{item}", str(it.get("name", "")))
	var out: Array = []
	for f in frames:
		out.append(str(f).replace(str(e.get("replace", "")), str(e.get("prefix", "")) + line) if str(e.get("replace", "")) != "" else f)
	return out


static func _heaviest(s: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for h in s["shelf"]:
		if best.is_empty() or RunShelf.cells_of(h) * 10 + int(h["tier"]) > RunShelf.cells_of(best) * 10 + int(best["tier"]):
			best = h
	return best


## 「没花的 9 枚，开场压 36」。
static func money_note(s: Dictionary) -> String:
	var r := RunData.rules()
	var m := mini(int(s["money"]), int(r.get("money_max", 20)))
	var w := m * int(r.get("money_w", 4))
	return str(opening().get("money_note", "Coins left: {money}. You start with +{weight} weight.")).replace("{money}", str(int(s["money"]))).replace("{weight}", str(w))


## roles.json 之外的说话人（名牌上直接写 who 的那几个）。
const EXTRA_NAMES := {"小的": "Little One", "薄的": "Thin", "厚的": "Thick", "旧提手": "Old Handle", "你": "You", "全场": "Everyone"}


## 居民给玩家看的名字（data/story/roles.json，统筹 12-27）：键是数据里的 who；有 role 写「role show」，没有只写 show。
## 不在 roles.json 里的查 EXTRA_NAMES，再没有原样。
static func who_show(who: String) -> String:
	var p: Dictionary = _json("roles").get("people", {}).get(who, {})
	if p.is_empty():
		var old := RunOldText.past_name(who)  # 旧存档里的「第 N 局的你」
		return old if old != "" else str(EXTRA_NAMES.get(who, who))
	var show := str(p.get("show", who))
	return "%s %s" % [p["role"], show] if str(p.get("role", "")) != "" else show


## 店名（22 号「地点」那段）：复数的两家单写，其余 {who}'s Shop。
const SHOP_NAMES := {"一堆": "The Beans' Shop", "隔代": "The Boxes' Shop"}


static func shop_name(who: String) -> String:
	return str(SHOP_NAMES[who]) if SHOP_NAMES.has(who) else "%s's Shop" % who_show(who)


## 类型（族）给玩家看的名字（22 号第 2 节）：族的编号仍是一个字，界面和字里写这个。
const FAM_NAMES := {"滚": "Rolling", "摞": "Stacking", "粘": "Mud", "顶": "Bubbles", "溢": "Time Skips", "憋": "Saving Up", "套": "Nesting",
	"捎": "Deliveries", "攒": "Coins", "晃": "Swinging", "捞": "Fishing"}


static func fam_name(fam: String) -> String:
	return str(FAM_NAMES.get(fam, fam))


## 钱超过能压板的封顶时写明：「44 coins, only 20 count」；没超是空串（14 第四节）。
static func money_cap_note(s: Dictionary) -> String:
	var cap := int(RunData.rules().get("money_max", 20))
	var m := int(s.get("money", 0))
	return "%s, only %d count" % [Plural.of(m, "coin"), cap] if m > cap else ""


## 功能系统数据里的说明带 {n} {pct} 这类空：能算的算出来，算不出的写 some（11 第 1 节）。
static func fill_text(t: String, n: Variant = null) -> String:
	if n != null:
		t = t.replace("{n}", str(n))
	return RegEx.create_from_string("\\{[a-z_]+\\}").sub(t, "some", true)


## 板材说明里的数：按当天的档、6 秒一格的物品算第一条效果的第一个动作。
static func plank_text(s: Dictionary, id: String) -> String:
	return SysText.plank_text(id, int(s.get("day", 1)))


static func _old_plank_text(s: Dictionary, id: String) -> String:
	var row: Dictionary = SysData.db().get("planks", {}).get(id, {})
	var t := str(row.get("text", ""))
	if not t.contains("{"):
		return t
	var tiers: Array = SysData.rule(SysData.db(), "plank_tier_by_day", [0, 0, 0, 1, 1, 1, 2, 2])
	var tier := int(tiers[clampi(int(s.get("day", 1)) - 1, 0, tiers.size() - 1)])
	var def := {"id": id, "name": row.get("name", id), "cells": 1, "secs": int(SysData.rule(SysData.db(), "plank_secs", 6)), "rain": "none",
		"abil": row.get("abil", []), "tune": int(row.get("tune", 100))}
	var n: Variant = null
	for ab in def["abil"]:
		for a in ab.get("do", []):
			if n == null:
				var v := RunNumbers.act_n(def, tier, a)
				if v > 0:
					n = v
	return fill_text(t, n)


## 架上头一件带毛病的那条毛病的诨名（flaws.json 的 nick，没有就用名字）。
static func _flaw_nick(s: Dictionary) -> String:
	var table: Array = RunData.read_json("res://data/systems/flaws.json", []) if FileAccess.file_exists("res://data/systems/flaws.json") else []
	for h in s["shelf"]:
		var n := int(RunData.item(str(h["id"])).get("flaw", 0))
		if n > 0 and not bool(h.get("flaw_off", false)):
			for f in table:
				if int(f["n"]) == n:
					return str(f.get("nick", f.get("name", "")))
	return ""
