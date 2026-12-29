class_name RunEnd
## 五个结局（06 第 4 节）和往局阵容入库。
## 赢了以后做得到的几样都摆出来：架上挑一件吞（动了一下）、板底下（今晚我来）、盖子（平）；
## 长死的托付三件以上直接是本户，没得选。


static func enter(s: Dictionary, w: int) -> void:
	s["phase"] = "end"
	var won_last := w == 0 and int(s["day"]) >= int(RunEconomy.e("days")) and int(s["high"]) < int(RunEconomy.e("high_max"))
	var now := {"kind": "end", "won": won_last, "ending": "", "choices": [], "done": false}
	if not won_last:
		now["ending"] = "先住下"
	elif _dead_quests(s) >= 3:
		now["ending"] = "本户"
	else:
		now["choices"] = _choices(s)
	s["now"] = now


static func _dead_quests(s: Dictionary) -> int:
	var n := 0
	for h in s["shelf"]:
		if bool(h.get("quest_dead", false)) or int(h.get("expired", 0)) > 0:
			n += (2 if bool(h.get("quest_double", false)) else 1) * maxi(1, int(h.get("expired", 0)))
	return n


const PICK_FIRST := "Pick one first"


## 几个半句连成一句。
static func _sentence(bits: Array) -> String:
	if bits.is_empty():
		return ""
	var t := ", ".join(bits)
	return t.substr(0, 1).to_upper() + t.substr(1) + "."


static func _choices(s: Dictionary) -> Array:
	var out: Array = []
	if s["flags"].has("垫子.歇过") and (s["flags"].has("你.站正") or RunScenesData.by_id("ending_tonight").is_empty()):
		out.append({"i": out.size(), "kind": "今晚我来", "text": "Under the planks"})
	var others := false
	for h in s["shelf"]:
		if str(h.get("quest", "")) != "":
			others = true
	var done5: Array = s.get("meta_ending5", [])
	if not others and not s["flags"].has("封口.谈成") and not done5.has(str(s["handle"])):
		out.append({"i": out.size(), "kind": "平", "text": "The lid"})
	return out


const SCENE_OF := {"先住下": "ending_settle", "动了一下": "ending_moved", "本户": "ending_household", "今晚我来": "ending_tonight", "平": "ending_flat"}


## 没见过的结局各一句线索（重玩 3）：[{who（显示名）, text}]，按五个结局的次序。seen 是见过的结局名。
static func hints(seen: Array) -> Array:
	var table: Dictionary = RunData.cached_json("res://data/story/ending_hints.json", {})
	var out: Array = []
	for kind in SCENE_OF:
		var row: Variant = table.get(kind)
		if not seen.has(kind) and row is Dictionary and str(row.get("text", "")) != "":
			out.append({"who": RunWords.who_show(str(row.get("who", ""))), "text": str(row["text"])})
	return out


## 结局的字：先用剧情线的结局场面（frames 一张图一段），没有就用 data/run/endings.json。
static func ending_data(kind: String, s: Dictionary = {}) -> Dictionary:
	var id := str(SCENE_OF.get(kind, ""))
	if kind == "平" and int(s.get("hist", {}).get("fengkou_layers", 6)) <= 1:
		id = "ending_flat_last"
	var sc := RunScenesData.by_id(id)
	if not sc.is_empty() and sc.get("frames") is Array and not sc["frames"].is_empty():
		var frames: Array = RunWords.ending_swap(s, id, sc["frames"], s.get("now", {}).get("swallowed", {})) if not s.is_empty() else sc["frames"]
		var lines: Array = []
		for f in frames.slice(1):
			lines.append({"who": "", "text": str(f)})
		lines.append_array(scene_lines(s, sc))
		var last: Variant = sc.get("last", null)
		if last is Dictionary:
			lines.append(last)
		elif last is String and str(last) != "":
			lines.append({"who": "", "text": str(last)})
		return {"kind": kind, "stage": _cause(kind, s, str(frames[0])), "lines": lines}
	for e in RunData.read_json("res://data/run/endings.json", []):
		if str(e["kind"]) == kind:
			var out: Dictionary = e.duplicate(true)
			out["stage"] = _cause(kind, s, str(e.get("stage", "")))
			return out
	return {"kind": kind, "stage": "", "lines": []}


## 先住下的开头按真实原因写（第六轮试玩一 1）：输满三晚照原文；第八晚没拿下（还没输满）把头一句换成第八晚那句。
## 不认字：剧情线和 data/run/endings.json 的约定是头一句单独说「输满三晚，这一局完了」。
static func _cause(kind: String, s: Dictionary, stage: String) -> String:
	if kind != "先住下" or s.is_empty() or int(s.get("high", 0)) >= int(RunEconomy.e("high_max")):
		return stage
	var parts := RunEvents.sentences(stage)
	if parts.is_empty():
		return stage
	var foe := str(s.get("tonight", {}).get("name", ""))
	var head := ("You didn't outweigh %s on Night 8. This run is over." % RunWords.who_show(foe)) if foe != "" else "You lost Night 8. This run is over."
	return head + stage.substr(str(parts[0]).length())


## 结局的 lines 可以带条件（when：flags_all、flags_none、flags_any、shelf、helped_most）和占位符（{helped_most} 这一局帮得最多的那位）；
## 条件不满足、占位符缺数据的那句不出（统筹 12-27 写作线第 6 条）。s 为空（只看数据）时全出、不填。
static func scene_lines(s: Dictionary, sc: Dictionary) -> Array:
	var lines: Array = []
	var ls: Array = sc.get("lines", [])
	for k in ls.size():
		var l: Variant = ls[k]
		if not l is Dictionary:
			lines.append({"who": "", "text": str(l)})
			continue
		if not s.is_empty() and not RunEvents.gate_ok(s, sc, "lines", k, l):
			continue
		var text: Variant = RunWords.fill_line(s, str(l.get("text", ""))) if not s.is_empty() else str(l.get("text", ""))
		if text == null:
			continue
		var row: Dictionary = (l as Dictionary).duplicate()
		row.erase("when")
		row["text"] = text
		lines.append(row)
	return lines


## pick 吞一件（动了一下）；choose 板底下或盖子；next 收尾（先住下、本户，或选完以后）。
static func act(s: Dictionary, what: String, a: Dictionary) -> String:
	var now: Dictionary = s["now"]
	if bool(now["done"]):
		return "This run is over"
	match what:
		"pick":
			if not bool(now["won"]) or str(now["ending"]) != "":
				return "You can't do that now"
			var i := int(a.get("i", -1))
			if i < 0 or i >= s["shelf"].size():
				return "That's not on the shelf"
			now["ending"] = "动了一下"
			now["swallowed"] = s["shelf"][i].duplicate(true)
		"choose":
			var cs: Array = now["choices"]
			var i := int(a.get("i", -1))
			if str(now["ending"]) != "" or i < 0 or i >= cs.size():
				return "No such choice"
			now["ending"] = str(cs[i]["kind"])
		"next":
			if str(now["ending"]) == "":
				return PICK_FIRST
	if str(now["ending"]) != "":
		_finish(s)
	return ""


static func _finish(s: Dictionary) -> void:
	var now: Dictionary = s["now"]
	now["done"] = true
	var kind := str(now["ending"])
	var delta: Dictionary = s["meta_delta"]
	delta["seen"] = s["seen"].duplicate()
	delta["end"] = {"kind": kind, "handle": s["handle"], "rank": s["rank"], "won": bool(now["won"]),
		"day": s["day"], "high": s["high"], "run": s["run_no"], "scraps": int(s.get("scraps", 0)),
		"delivered": int(s.get("delivered", 0)), "tier3_made": int(s.get("tier3_made", 0)),
		"nested_night": int(s.get("nested_night_max", 0)), "counts": RunSave.run_counts(s), "ransom": s["flags"].has("提手.赎回") or s["flags"].has("先押着.放了提手")}
	if kind == "动了一下":
		delta["past"] = past_record(s, now.get("swallowed", {}))
	if kind == "先住下":
		delta["last_shelf"] = last_shelf(s)
	delta["nights"] = s["history"].size()
	# 重玩 4：赢下第八晚时架上有哪几件（图鉴记「带它赢过」）
	delta["won_shelf"] = (s["shelf"] as Array).map(func(h): return str(h["id"])) if bool(now["won"]) else []
	delta["fams"] = (s.get("fams", []) as Array) + ([str(s["fam5"])] if str(s.get("fam5", "")) != "" else [])   # 下一局挑一类时，至少给一类这一局没开过的
	var held: Array = []
	for r in s["quests"]:
		held.append(str(r["id"]))
	delta["held_quests"] = held


## 结局一散在晒场的那几件：架上最沉的三件（大的先，同大的沉档先），存进 meta 给下一局「买回你上一局架上的」。
static func last_shelf(s: Dictionary) -> Array:
	var arr: Array = s["shelf"].duplicate(true)
	arr.sort_custom(func(a, b): return RunShelf.cells_of(a) * 10 + int(a["tier"]) > RunShelf.cells_of(b) * 10 + int(b["tier"]))
	var out: Array = []
	for h in arr.slice(0, 3):
		out.append({"id": str(h["id"]), "tier": int(h["tier"])})
	return out


## 往局的你说的那句：全从记录里的编号拼（旧记录里存的中文句子不用）。
## owed 是没送的那件委托的名字；旧记录只记得要送给谁，不知道是哪一件。
static func past_line(p: Dictionary, owed: String = "") -> String:
	var bits: Array = []
	var sw := str(RunData.item(str(p.get("swallowed", {}).get("id", ""))).get("name", "")) if p.get("swallowed") is Dictionary else ""
	if sw != "":
		bits.append("I swallowed %s" % sw)
	if int(p.get("lost_night", 0)) > 0 and str(p.get("lost_to", "")) != "":
		bits.append("lost night %d to %s" % [int(p["lost_night"]), RunWords.who_show(str(p["lost_to"]))])
	if owed != "":
		bits.append("I never delivered %s" % owed)
	elif str(p.get("quest_to", "")) != "":
		bits.append("I never made my last delivery")
	return _sentence(bits)


static func past_origin(p: Dictionary, owed: String = "") -> String:
	var line := past_line(p, owed)
	return "You, run %d. %s" % [int(p.get("run", 0)), line if line != "" else "Made it to Night 8."]


## 往局阵容：每晚的架子按天存，第三局起来当对手。说的话从存档拼，没数据的半句不说（06 第 5.2 节）。
static func past_record(s: Dictionary, swallowed: Dictionary) -> Dictionary:
	var by_day := {}
	for r in s["history"]:
		by_day[str(r["day"])] = {"items": r["lineup"]}
	var owe: Array = []
	for h in s["shelf"]:
		if str(h.get("quest", "")) != "":
			owe.append(str(RunQuests.by_id(str(h["quest"]), s).get("name", "")))
	var hint := str(RunData.item(str(swallowed.get("id", "gundan"))).get("fam", ""))
	var lost_night := 0
	var lost_to := ""
	for r in s["history"]:
		if int(r["winner"]) == 1:
			lost_night = int(r["day"])
			lost_to = str(r["foe"])
	var quest_to := ""
	var quest_dent := ""
	for h in s["shelf"]:
		if str(h.get("quest", "")) != "" and quest_to == "":
			var q := RunQuests.by_id(str(h["quest"]), s)
			quest_to = str(q.get("to", ""))
			quest_dent = str(q.get("dent", ""))
	var rec := {"id": "past_%d_%d" % [int(s["run_no"]), int(s["seed"])], "run": int(s["run_no"]), "by_day": by_day,
		"lost_night": lost_night, "lost_to": lost_to, "quest_to": quest_to, "quest_dent": quest_dent,
		"swallowed": swallowed, "hint": hint}
	var owed := str(owe[0]) if not owe.is_empty() else ""
	rec["line"] = past_line(rec, owed)
	rec["origin"] = past_origin(rec, owed)
	return rec
