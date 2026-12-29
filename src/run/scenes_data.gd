class_name RunScenesData
## 场面数据：读剧情线的 data/story/scenes/；读不到当场报错，不换旧稿。
## 管读、挑得出哪段（when）、绑变量（bind）。动词归 RunVerbs。

const STORY_DIR := "res://data/story/scenes/"
const CLUE_CAP := 2
## 第一局专用、往后不出的场面。数据里写 "first_run_only": true 也算；这张表是数据补上之前的兜底。
const FIRST_RUN_ONLY := ["day1_filler"]


static func load_scenes() -> Array:
	var out := _read_dir(STORY_DIR)
	if out.is_empty():
		push_error("场面数据读不到：%s 里没有场面" % STORY_DIR)
	return out


static func _read_dir(path: String) -> Array:
	var out: Array = []
	var dir := DirAccess.open(path)
	if dir == null:
		return out
	var names := Array(dir.get_files())
	names.sort()
	for f in names:
		if not str(f).ends_with(".json"):
			continue
		var d: Variant = RunData.read_json(path + str(f), {})
		if d is Dictionary and d.has("id") and d.has("choices"):
			out.append(d)
	return out


static func by_id(id: String) -> Dictionary:
	for sc in RunData.get_all()["scenes"]:
		if str(sc["id"]) == id:
			return sc
	return {}


## 这一刻挑得出的场面（不含结局场面、绑变量失败的、线索给满了的）。
static func eligible(state: Dictionary) -> Array:
	var out: Array = []
	for sc in RunData.get_all()["scenes"]:
		if str(sc.get("kind", "")) == "ending":
			continue
		if _ok(state, sc) and not bind(state, sc).has("_fail"):
			out.append(sc)
	return out


static func _ok(state: Dictionary, sc: Dictionary) -> bool:
	var id := str(sc["id"])
	if state["seen"].has(id):
		return false
	if str(sc.get("kind", "")) == "once_ever" and state.get("seen_ever", []).has(id):
		return false
	if (bool(sc.get("first_run_only", false)) or FIRST_RUN_ONLY.has(id)) and int(state.get("hist", {}).get("runs", 0)) > 0:
		return false
	var w: Dictionary = sc.get("when", {})
	var days: Array = w.get("day", [1, 8])
	var day := int(state["day"])
	if day < int(days[0]) or day > int(days[-1]):
		return false
	if not _flags_ok(state, w):
		return false
	if not _cast_ok(state, sc.get("cast", [])):
		return false
	for cond in w.get("shelf", []):
		if not shelf_ok(state, cond):
			return false
	if w.get("history") is Dictionary and not RunHistory.ok(state, w["history"]):
		return false
	if not _extra_ok(state, w):
		return false
	if not _rest_enough(state, sc):
		return false
	if not _clue_room(state, sc):
		return false
	return _verbs_open(state, sc)


## repeat.after_runs（垫子歇晚那段）：到过结局四以后，隔 N 局才再提；没到过之前每局照常（设计 06，2026-12-26 改）。
static func _rest_enough(state: Dictionary, sc: Dictionary) -> bool:
	var rep: Variant = sc.get("repeat")
	if rep is Dictionary and not _repeat_ok(state, sc, rep):
		return false
	if not rep is Dictionary or int(rep.get("after_runs", 0)) <= 0 or not _reached_tonight(state):
		return true
	var last: Variant = state.get("hist", {}).get("seen_last", {}).get(str(sc["id"]), null)
	if last == null:
		return true
	return int(state.get("run_no", 1)) - int(last) >= int(rep["after_runs"])


## 重玩 5：主线少重复。两种写法都在场面的 repeat 里——
## gap_runs / after_seen：这一段进过 after_seen 回以后，隔 gap_runs 局才再出一次；
## short：每局必经、里头有真选择的那几段（又凑一回、今晚照旧）进过 after_seen 回以后只留一句台词，
##   选项照给、照样占一步（version 里换；统筹 12-28：第八晚前「少崩一根钉子」是真选择，不能带过）。
## 跟剧情有因果的（送包裹、水口收货、谈条件）不写这两样，照旧每局出。
static func seen_times(state: Dictionary, id: String) -> int:
	return int(state.get("hist", {}).get("seen_n", {}).get(id, 0))


static func _repeat_ok(state: Dictionary, sc: Dictionary, rep: Dictionary) -> bool:
	var id := str(sc["id"])
	var n := seen_times(state, id)
	if int(rep.get("gap_runs", 0)) > 0 and n >= int(rep.get("after_seen", 2)):
		var last: Variant = state.get("hist", {}).get("seen_last", {}).get(id, null)
		if last != null and int(state.get("run_no", 1)) - int(last) <= int(rep["gap_runs"]):
			return false
	return true


static func _reached_tonight(state: Dictionary) -> bool:
	return state.get("hist", {}).get("endings", []).has("tonight")


## 同一条线索一局至多两次，只管非主线；主线照样记数，但不受它挡（审查二 剧情 0）。
static func _clue_room(state: Dictionary, sc: Dictionary) -> bool:
	if str(sc.get("kind", "")) == "mainline":
		return true
	for c in sc.get("clue", []):
		if int(state.get("clues", {}).get(str(c), 0)) >= CLUE_CAP:
			return false
	return true


## 没放开的东西连灰格子都不露（11 第 4 节）：场面里用到还没教的动词，这段先不出。
const VERB_NEEDS := {"quest_in": "quest", "quest_give": "quest", "nest": "nest", "take_out": "nest", "flaw_off": "flaw",
	"tier_up": "merge", "gain_part": "swap", "lock_inner": "nest", "quest_double": "quest"}


static func _verbs_open(state: Dictionary, sc: Dictionary) -> bool:
	if str(sc.get("kind", "")) == "mainline":
		# 主线不因为一个选项用了没放开的东西整段不出：那一项藏起来，剩下的还够两项就照出（统筹 12-27 写作线第 4 条）
		var n := 0
		var cs: Array = sc.get("choices", [])
		for i in cs.size():
			if choice_open(state, cs[i]) and RunEvents.gate_ok(state, sc, "when_only", i, cs[i]):
				n += 1
		return n >= mini(2, cs.size())
	var text := JSON.stringify(sc.get("choices", []))
	for v in VERB_NEEDS:
		if text.contains("\"%s\"" % v) and not RunRules.unlocked(state, str(VERB_NEEDS[v])):
			return false
	return true


## 这一项用到的东西都放开了没有（换配件第二局才开，这一项第一局不出）。
static func choice_open(state: Dictionary, ch: Dictionary) -> bool:
	var text := JSON.stringify(ch.get("now", [])) + JSON.stringify(ch.get("later", []))
	for v in VERB_NEEDS:
		if text.contains("\"%s\"" % v) and not RunRules.unlocked(state, str(VERB_NEEDS[v])):
			return false
	return true


static func _flags_ok(state: Dictionary, w: Dictionary) -> bool:
	for f in w.get("flags_all", []):
		if not state["flags"].has(f):
			return false
	for f in w.get("flags_none", []):
		if state["flags"].has(f):
			return false
	var any: Array = w.get("flags_any", [])
	if not any.is_empty() and not any.any(func(f): return state["flags"].has(f)):
		# short_ok：一个标记都没有也出，出的是短版（台词、选项里写了 flags_any 的那几句不出；统筹 12-27 写作线第 4 条）
		return bool(w.get("short_ok", false))
	return true


## 这一段该出短版吗：when 里写了 flags_any 和 short_ok，而一个标记都没拿到。
static func is_short(state: Dictionary, sc: Dictionary) -> bool:
	var w: Dictionary = sc.get("when", {}) if sc.get("when") is Dictionary else {}
	var any: Array = w.get("flags_any", [])
	return bool(w.get("short_ok", false)) and not any.is_empty() and not any.any(func(f): return state["flags"].has(f))


## 头一位要在场、没走、没躲着你、说话有人听。旧提手要有往局。「小的」这类不在居民表里的不查。
static func _cast_ok(state: Dictionary, cast: Array) -> bool:
	if cast.is_empty():
		return true
	var lead := str(cast[0])
	if lead == "旧提手":
		return not state.get("past", []).is_empty()
	if RunPeople.get_person(lead).is_empty():
		return true
	return RunPeople.available(state, lead)


## when 里认得的键和取值（契约七第六节的写法：null 不查，数组是允许值，"int" "bool" "str" 查类型）。
## pick_lines 是挑台词的（不是条件），ending 只给结局场面用。
## 不认得的一律当不满足并报错，免得写错的条件被当成「满足」（审查二 剧情 4）。
const WHEN_SPEC := {"day": null, "shelf": null, "flags_all": null, "flags_none": null, "flags_any": null, "history": null,
	"step": [1, 2, 3], "free_cells_min": "int", "free_cells_max": "int", "last_night": ["win", "lose"], "quests_held": null,
	"people_here": null, "flaw_takers_here": "int", "people_flaw": null, "debt": ["grown", "any"], "away_at": "str",
	"pick_lines": "int", "ending": null, "open": ["merge", "nest", "quest", "plank", "lining"], "short_ok": "bool"}
## 物品筛选（when.shelf 的 count、bind 的 filter）认得的键。
const FILTER_SPEC := {"size": "int", "size_min": "int", "size_max": "int", "tag": "str", "fam": "str", "tier": "int",
	"tier_min": "int", "belly": ["空", "托付", "套"], "dent": "str", "flaw": "str", "seg": "str", "id": "str", "quest": null,
	"has_inner": "bool", "nights_min": "int", "expired": "int", "free_cell": null, "to": "str"}
const BIND_PICK := ["first", "choose", "inner_of", "empty_belly", "has_quest", "heaviest", "lightest", "biggest", "smallest",
	"innermost", "outermost", "random", "away_item"]
const BIND_FROM := ["shelf", "bag", "all", "old_handle", "away"]


static func _extra_ok(state: Dictionary, w: Dictionary) -> bool:
	for k in w:
		if not WHEN_SPEC.has(str(k)):
			push_error("场面条件里有不认得的键：%s" % k)
			return false
	if w.has("open") and not RunRules.unlocked(state, str(w["open"])):
		return false
	if w.has("debt") and not debt_ok(state, w["debt"]):
		return false
	if w.has("away_at") and not away_at(state, str(w["away_at"])):
		return false
	if w.has("step") and int(state["step"]) != int(w["step"]):
		return false
	var free: int = RunShelf.free_cells_total(state) - (RunRules.bag_cells(state) - state["bag"].size())
	if w.has("free_cells_min") and free < int(w["free_cells_min"]):
		return false
	if w.has("free_cells_max") and free > int(w["free_cells_max"]):
		return false
	if w.has("last_night"):
		var h: Array = state["history"]
		if h.is_empty():
			return false
		var won := int(h[-1]["winner"]) == 0
		if (str(w["last_night"]) == "win") != won:
			return false
	for q in w.get("quests_held", []):
		if not RunQuests.held(state, q):
			return false
	for p in w.get("people_here", []):
		if not RunPeople.available(state, str(p)):
			return false
	if w.has("flaw_takers_here") and int(w["flaw_takers_here"]) > 0:
		if RunPeople.flaw_takers(state) < int(w["flaw_takers_here"]):
			return false
	var pf: Dictionary = w.get("people_flaw", {}) if w.get("people_flaw") is Dictionary else {}
	for who in pf:
		var f := str(state["people"].get(who, {}).get("flaw", ""))
		if f == "" or (str(pf[who]) != "any" and f != str(pf[who])):
			return false
	return true


## debt：grown 欠着且肚里已长出欠条；any 或 true 欠着；none 或 false 没欠。
static func debt_ok(state: Dictionary, want: Variant) -> bool:
	var d: Variant = state.get("debt")
	var owing := d is Dictionary
	match str(want):
		"grown":
			return owing and int(d.get("iou", 0)) != 0
		"none", "false":
			return not owing
	return owing


## away_at：有一件正离开架子、在这位手里（away 记录里写了 to 的才算）。
static func away_at(state: Dictionary, who: String) -> bool:
	for a in state.get("away", []):
		if away_to(a) == who:
			return true
	return false


## 离开架子的那件在谁手里：先看 to；没有时 back 若是老写法的字典再看它的 to（现在 back 是动词数组）。
static func away_to(a: Dictionary) -> String:
	if str(a.get("to", "")) != "":
		return str(a["to"])
	var back: Variant = a.get("back", {})
	return str(back.get("to", "")) if back is Dictionary else ""


static func shelf_ok(state: Dictionary, cond: Dictionary) -> bool:
	var count: Dictionary = cond.get("count", {})
	var n := 0
	if count.has("free_cell"):
		n = RunShelf.free_cells_total(state)
	else:
		for h in state["shelf"]:
			if match_item(state, h, count):
				n += 1
	var v := int(cond.get("value", 0))
	match str(cond.get("op", ">=")):
		"==":
			return n == v
		">=":
			return n >= v
		"<=":
			return n <= v
		">":
			return n > v
		"<":
			return n < v
	return false


## 一件物品满不满足 filter（verbs.json 的 shelf_keys）。查不了的键当不满足。
static func match_item(state: Dictionary, h: Dictionary, f: Dictionary) -> bool:
	var it := RunData.item(str(h["id"]))
	var cells := int(it.get("cells", 1))
	for k in f:
		var v: Variant = f[k]
		var ok := true
		match str(k):
			"size":
				ok = cells == int(v)
			"size_min":
				ok = cells >= int(v)
			"size_max":
				ok = cells <= int(v)
			"tag":
				ok = str(it.get("tags", "")).contains(str(v))
			"fam":
				ok = str(it.get("fam", "")) == str(v) or str(it.get("fam2", "")) == str(v)
			"tier":
				ok = int(h["tier"]) == int(v)
			"tier_min":
				ok = int(h["tier"]) >= int(v)
			"belly":
				ok = belly_kind(h) == str(v)
			"dent":
				ok = h.get("dents", []).has(str(v))
			"flaw":
				var fl := str(it.get("flaw", ""))
				ok = fl != "" and not bool(h.get("flaw_off", false)) and (str(v) == "any" or fl == str(v))
			"seg":
				ok = RunShelf.seg_name(state, h) == str(v)
			"id":
				ok = str(h["id"]) == str(v)
			"quest":
				ok = str(h.get("quest", "")) != "" and RunQuests.same(str(h["quest"]), v)
			"has_inner":
				ok = h.get("inner") is Dictionary
			"nights_min":
				ok = int(h.get("nights", 0)) >= int(v)
			"expired":
				ok = int(h.get("expired", 0)) >= int(v)
			"quest_dead":
				ok = bool(h.get("quest_dead", false))  # 旧写法，契约七起不再用；剧情线改完可删
			_:
				push_error("物品筛选里有不认得的键：%s" % k)
				ok = false
		if not ok:
			return false
	return true


## 「You have no ... item」里缺的是哪种，按筛选条件写（审查四 1）。返回 [前面的形容词, 后面的从句]。认不出的条件不写。
static func want_parts(f: Dictionary) -> Array:
	var pre: Array = []
	var post: Array = []
	for k in f:
		var v: Variant = f[k]
		match str(k):
			"size":
				pre.append("%d-slot" % int(v))
			"size_min":
				post.append("with %d or more slots" % int(v))
			"size_max":
				post.append("with %s at most" % Plural.of(int(v), "slot"))
			"fam":
				pre.append(RunWords.fam_name(str(v)))
			"tag":
				post.append({"软": "that drops mud", "圆": "that drops balls", "方": "that drops blocks", "气": "that drops bubbles", "沿": "with a wall", "尖": "with a spike", "滑": "that can't be slowed"}.get(str(v), ""))
			"tier":
				pre.append("level %d" % (int(v) + 1))
			"tier_min":
				post.append("at level %d or higher" % (int(v) + 1))
			"belly":
				match str(v):
					"空":
						pre.append("empty")
					"托付":
						post.append("with a delivery inside")
					"套":
						post.append("with something inside")
			"has_inner":
				post.append("with something inside")
			"flaw":
				post.append("with a flaw")
			"quest":
				post.append("with this delivery")
			"id":
				post.append("called %s" % str(RunData.item(str(v)).get("name", "")))
	return [pre, post.filter(func(b): return str(b) != "")]


## 缺东西那一句：「You have no other 2-slot item with a flaw」。什么条件都认不出时写 fitting。
static func none_text(f: Dictionary, other: bool = false) -> String:
	var parts := want_parts(f)
	var pre: Array = parts[0]
	var post: Array = parts[1]
	if pre.is_empty() and post.is_empty():
		pre = ["fitting"]
	var words: Array = (["other"] if other else []) + pre + ["item"]
	if not post.is_empty():
		words.append(" and ".join(post))
	return "You have no " + " ".join(words)


static func belly_kind(h: Dictionary) -> String:
	if bool(h.get("quest_dead", false)):
		return "长死"
	if str(h.get("quest", "")) != "":
		return "托付"
	if h.get("inner") is Dictionary:
		return "套"
	return "空"


## 绑变量：{名字: uid}；inner_of 绑的是宿主 uid，另记 名字.inner=true；choose 先记 0，选的时候再挑。绑不到写 _fail。
static func bind(state: Dictionary, sc: Dictionary) -> Dictionary:
	var out := {}
	var used: Array = []
	var spec_all: Dictionary = sc.get("bind", {}) if sc.get("bind") is Dictionary else {}
	for key in spec_all:
		var spec: Dictionary = spec_all[key]
		var pick := str(spec.get("pick", "first"))
		if pick == "choose":
			if _candidates(state, spec, []).is_empty():
				out["_fail"] = key
				return out
			out[key] = 0
			out[key + ".choose"] = true
			continue
		if pick == "inner_of":
			var host := int(out.get(str(spec.get("of", "")), 0))
			var hh := RunShelf.get_item(state, host)
			if hh.is_empty() or not hh.get("inner") is Dictionary:
				out["_fail"] = key
				return out
			out[key] = host
			out[key + ".inner"] = true
			continue
		var uid := _bind_one(state, spec, used)
		if str(spec.get("from", "")) == "old_handle" and uid != 0:
			# 存档那一局扣下的委托原来要交给谁（「把某某领到缝边来」的 $receiver）
			var who: Variant = RunWords._old_value(state, "quest_to")
			if who != null:
				out[key + ".who"] = str(who)
		if uid == 0 and bool(spec.get("optional", false)):
			out[key] = 0  # 挑不到绑成 0，用到它的选项压暗（契约七第一节）
			continue
		if uid == 0:
			out["_fail"] = key
			return out
		used.append(uid)
		out[key] = uid
	return out


static func _candidates(state: Dictionary, spec: Dictionary, used: Array) -> Array:
	var from := str(spec.get("from", "shelf"))
	var f0: Variant = spec.get("filter", {})
	if from == "shelf" and f0 is Dictionary and (f0.has("quest") or str(f0.get("belly", "")) == "托付"):
		from = "all"  # 找带委托的那件：背包里的也算（17 第二节 5）
	var arr: Array = []
	if from == "shelf" or from == "all":
		arr += state["shelf"]
	if from == "bag" or from == "all":
		arr += state["bag"]
	var f: Dictionary = spec.get("filter", {}) if spec.get("filter") is Dictionary else {}
	return arr.filter(func(h): return not used.has(int(h["uid"])) and match_item(state, h, f))


static func _bind_one(state: Dictionary, spec: Dictionary, used: Array) -> int:
	if str(spec.get("from", "")) == "old_handle":
		return 0 if state.get("past", []).is_empty() else -1
	if str(spec.get("pick", "")) == "away_item" or str(spec.get("from", "")) == "away":
		var to := str(spec.get("filter", {}).get("to", "")) if spec.get("filter") is Dictionary else ""
		for a in state.get("away", []):
			var who := away_to(a)
			if (to == "" or who == to) and not used.has(int(a["item"]["uid"])):
				return int(a["item"]["uid"])
		return 0
	var arr := _candidates(state, spec, used)
	match str(spec.get("pick", "first")):
		"empty_belly":
			arr = arr.filter(func(h): return belly_kind(h) == "空")
		"has_quest":
			arr = arr.filter(func(h): return str(h.get("quest", "")) != "")
	if arr.is_empty():
		return 0
	arr.sort_custom(func(a, b): return int(a["cell"]) > int(b["cell"]))  # 从外往里
	var best: Dictionary = arr[0]
	var pick := str(spec.get("pick", "first"))
	for h in arr:
		match pick:
			"heaviest":
				if _weight(h) > _weight(best):
					best = h
			"lightest":
				if _weight(h) < _weight(best):
					best = h
			"biggest":
				if RunShelf.cells_of(h) > RunShelf.cells_of(best):
					best = h
			"smallest":
				if RunShelf.cells_of(h) < RunShelf.cells_of(best):
					best = h
			"innermost":
				if int(h["cell"]) < int(best["cell"]):
					best = h
	if pick == "random":
		best = arr[RunRng.roll(state, "event", arr.size())]
	return int(best["uid"])


## 单块分量：按这一档落块动作的数字估，没有落块的按预算。
static func _weight(h: Dictionary) -> int:
	var it := RunData.item(str(h["id"]))
	return RunNumbers.power(it, int(h["tier"])) * 100 / maxi(1, 20 / maxi(2, int(it["secs"])))


## 选项压暗的理由（契约七第一、三节），空串是不压暗。骨架在拼选项时和 need 一起问它。
## - 用到的 bind 变量挑不到（optional 绑成 0）：NOT_HELD。
## - 收下的托付收件人这一局没来、也没有 to_else 能顶：「Pole isn't here this run」。
## - 这一局已经收过同一件托付：TAKEN。
const NOT_HELD := "You don't have it"
const TAKEN := "You already took this"


static func choice_dim(state: Dictionary, ch: Dictionary, bind: Dictionary) -> String:
	var text := JSON.stringify(ch)
	for key in bind:
		if not str(key).contains(".") and int(bind[key]) == 0 and not bool(bind.get(str(key) + ".choose", false)) \
				and (text.contains("\"$%s\"" % key) or text.contains("{%s}" % key)):
			return NOT_HELD
	for v in ch.get("now", []):
		if not v is Dictionary or not v.has("quest_in"):
			continue
		var x: Variant = v["quest_in"]
		var q := RunQuests.resolve(x.get("quest") if x is Dictionary else x)
		if q.is_empty():
			continue
		if state.get("offered", []).has(int(q.get("n", 0))) or state.get("quests", []).any(func(r): return str(r["id"]) == str(q.get("id", ""))):
			return TAKEN
		var to := str(q.get("to", ""))
		if RunMap.recipient(state, q).is_empty() and not ["", "没写", "任选"].has(to) and not to.begins_with("$"):
			return "%s isn't here this run" % RunWords.who_show(to)
	return ""


## 又见面了（契约七第五节）：见过的场面按上回选的第几项换掉 stage 和 lines，选项照旧。
## 没记录的走 seen_again；fengkou_bundle 这类写了 repeat.from_4th 的，第四次起用它。
static func version(state: Dictionary, sc: Dictionary) -> Dictionary:
	var id := str(sc.get("id", ""))
	if not state.get("seen_ever", []).has(id):
		return sc
	var hist: Dictionary = state.get("hist", {})
	var out := sc.duplicate()
	var rep: Variant = sc.get("repeat")
	if rep is Dictionary and rep.get("short") is Dictionary and seen_times(state, id) >= int(rep["short"].get("after_seen", 2)):
		out["stage"] = str(rep["short"].get("stage", sc.get("stage", "")))   # 重玩 5：见过两回以后只留一句，选项照旧
		out["lines"] = rep["short"].get("lines", [])
		return out
	if rep is Dictionary and rep.get("from_4th") is Dictionary and int(hist.get("seen_n", {}).get(id, 0)) >= 3:
		out["stage"] = str(rep["from_4th"].get("stage", sc.get("stage", "")))
		out["lines"] = rep["from_4th"].get("lines", [])
		return out
	if rep is Dictionary and int(rep.get("after_runs", 0)) > 0 and _reached_tonight(state) and rep.get("lines") is Array:
		out["lines"] = rep["lines"]  # 到过结局四以后再提，只说 repeat 那一句
		return out
	var last: Variant = hist.get("picks", {}).get(id, null)
	if last != null and sc.get("again") is Array:
		for a in sc["again"]:
			if a is Dictionary and a.get("last", []).has(int(last)):
				out["stage"] = str(a.get("stage", sc.get("stage", "")))
				out["lines"] = a.get("lines", [])
				return out
	var sa: Variant = sc.get("seen_again")
	if sa is Dictionary and str(sa.get("stage", "")) != "":
		out["stage"] = str(sa["stage"])
		out["lines"] = sa.get("lines", [])
	return out


## 选完一段场面时骨架调它：记下这次选的第几项（0 起），并进 meta 给下回 version 用。
static func record_pick(state: Dictionary, scene_id: String, i: int) -> void:
	var picks: Dictionary = state["meta_delta"].get("picks", {})
	picks[scene_id] = i
	state["meta_delta"]["picks"] = picks
