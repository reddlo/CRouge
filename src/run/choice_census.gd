class_name RunChoiceMarks
## 选项小字普查（协调者 12-27「闭着眼选」，盲评 docs/reports/2026-12-27-event-blind.md 补漏）。
## 给 src/cli/rules_choice_marks.gd 和 tests/run/t_choice_marks.gd 用。
## 每个场面在它可能出现的每一天、三种状态（两种随手摆的架子、一种按场面要的东西专门摆的架子）各开一遍，
## 读页面上每个选项真出的小字，再对着数据数（任何一天、任何一种状态出错都算）：
##   - 只出 STORY 或 NONE 的选项；整场都只出这两句的场面；
##   - 两项以上的场面，没有一个选项写明好处（花钱、交东西、少逛一处这类纯代价不算好处）；
##   - 选项给了东西，小字却没写（坏处占满两句把好处挤掉了）；
##   - 同场两个选项小字一样；一个花了代价、另一个不花，去掉代价以后小字一样（花钱白花）；
##   - 选项写了标记，却没有任何场面、委托、代码读它。

const FLAG_VERBS := ["flag", "flag_ever"]
## 写出来算「代价」的动词：交东西、今晚不上场、少逛一处、送走（花钱、欠债按 is_loss 算）。
## 躲你、不开门这类是后果不是花出去的，不算代价。
const COST_VERBS := ["lose_item", "off_tonight", "bench", "step", "away", "quest_give", "lock_inner"]

static var _ids: Array = []
static var _readers := ""


static func census() -> Dictionary:
	var scenes: Array = []
	for sc in RunData.get_all()["scenes"]:
		if str(sc["id"]).begins_with("ending_"):
			continue
		scenes.append(_one(sc))
	return {"scenes": scenes, "unread": unread_flags()}


## 一场：每一天 × 每种状态开一遍，留下每次的小字和这一次的错。
static func _one(sc: Dictionary) -> Dictionary:
	var runs: Array = []
	for day in days_of(sc):
		for how in ["随手一", "随手二", "按需"]:
			var s := _open(sc, day, how)
			if s.is_empty():
				continue
			runs.append(_read(sc, s, day, how))
	var errs: Array = []
	for r in runs:
		for e in r["errs"]:
			if not errs.has(e):
				errs.append(e)
	var first: Array = runs[0]["choices"] if not runs.is_empty() else []
	var body: Dictionary = runs[0]["body"] if not runs.is_empty() else {}
	var names: Dictionary = runs[0]["names"] if not runs.is_empty() else {}
	var replies: Array = runs[0]["replies"] if not runs.is_empty() else []
	return {"id": str(sc["id"]), "day": sc.get("when", {}).get("day", []), "opened": not runs.is_empty(), "body": body, "names": names, "replies": replies,
		"runs": runs.size(), "choices": first, "errs": errs}


## 场面可能出现的天：when.day 的区间，没写的算第 2 到第 7 天。
static func days_of(sc: Dictionary) -> Array:
	var d: Variant = sc.get("when", {}).get("day", [2, 7])
	var a := 2
	var b := 7
	if d is Array and not d.is_empty():
		a = int(d[0])
		b = int(d[d.size() - 1])
	var out: Array = []
	for i in range(clampi(a, 1, 8), clampi(b, 1, 8) + 1):
		out.append(i)
	return out


## 开到第几天、摆好架子、开这场；绑不上返回空字典。
static func _open(sc: Dictionary, day: int, how: String) -> Dictionary:
	var k := 1 if how == "随手二" else 0
	var s := _base(sc, day, k)
	if how == "按需":
		_fit(s, sc)
	else:
		for j in 4:
			RunShelf.place_new(s, RunShelf.new_item(s, str(_ids[(k * 37 + j * 53 + day * 11) % _ids.size()]), (k + j) % 3))
	RunEvents.start_scene(s, sc)
	if s["now"].get("bind", {}).has("_fail"):
		return {}
	return s


static func _base(sc: Dictionary, day: int, k: int) -> Dictionary:
	var s := RunFlow.new_run(500 + k + day * 7, "plain", 0, {"runs": 6, "past": [{"id": "p", "run": 2, "by_day": {"3": {"items": [{"id": "gundan", "tier": 0, "cell": 1}]}}, "swallowed": {"id": "gundan", "tier": 0}, "quest_to": "撑着", "quest_dent": "jian", "lost_night": 2, "lost_to": "晒两天"}]})
	while int(s["day"]) < day:
		RunFlow.start_day(s)
	s["shelf"] = []
	s["bag"] = []
	s["quests"] = []
	if _ids.is_empty():
		_ids = RunData.items().keys()
		_ids.sort()
	s["money"] = 30
	if JSON.stringify(sc.get("choices", []).map(func(c): return c.get("now", []))).contains("{\"repay\"") or JSON.stringify(sc.get("when", {})).contains("debt"):
		s["debt"] = {"repay": 8, "due": int(s["day"]) + 1, "iou": 0}  # 要还账的场面：先欠着一笔
	s["phase"] = "event"
	s["step"] = 1
	return s


## 按场面要的摆：when.shelf 的每条数量、每个从架上绑的 filter，各摆够满足它的物品；要寄存的先寄一件。
static func _fit(s: Dictionary, sc: Dictionary) -> void:
	var wants: Array = []
	for c in sc.get("when", {}).get("shelf", []):
		if c is Dictionary and c.get("count") is Dictionary:
			for i in maxi(1, int(c.get("value", 1))):
				wants.append(c["count"])
	for key in sc.get("bind", {}):
		var b: Dictionary = sc["bind"][key]
		if str(b.get("from", "")) == "shelf" and b.get("filter") is Dictionary and not wants.has(b["filter"]):
			wants.append(b["filter"])
	var outer: Array = []
	for f in wants:
		var h := _item_for(s, f)
		if h.is_empty():
			continue
		if str(f.get("seg", "")) == "梢":
			outer.append(h)  # 外侧的最后摆
		else:
			RunShelf.place_new(s, h)
	for j in 2:
		RunShelf.place_new(s, RunShelf.new_item(s, str(_ids[7 + j * 5]), 0))
	for h in outer:
		# 外侧要的：挪到最外几格，压着的别的物品收进背囊
		var size := int(RunData.item(str(h["id"])).get("cells", 1))
		var at := RunRules.shelf_cells(s) - size + 1
		for o in s["shelf"].duplicate():
			if int(o["cell"]) + int(RunData.item(str(o["id"])).get("cells", 1)) - 1 >= at:
				s["shelf"].erase(o)
				s["bag"].append(o)
		RunShelf.place_new(s, h)
		h["cell"] = at
	for key in sc.get("bind", {}):
		var b: Dictionary = sc["bind"][key]
		if str(b.get("from", "")) == "away":
			var h := RunShelf.new_item(s, str(_ids[11]), 1)
			RunShelf.place_new(s, h)
			RunAway.send(s, h, 3, [], str(b.get("filter", {}).get("to", "")), {})


## 找一件满足 filter 的物品（不看段位）：先按死的条件挑，再把托付、套着、过期、挂过几晚这些活的条件补上。
static func _item_for(s: Dictionary, f: Dictionary) -> Dictionary:
	var fixed := f.duplicate()
	fixed.erase("seg")
	for tier in [int(f.get("tier", f.get("tier_min", 0)))]:
		for id in _ids:
			var h := RunShelf.new_item(s, str(id), tier)
			match str(f.get("belly", "")):
				"托付":
					h["quest"] = "changding"
				"套":
					h["inner"] = {"id": "gundan", "tier": 0}
			if f.has("expired"):
				h["expired"] = int(f["expired"])
				h["quest"] = "changding"
			if f.has("nights_min"):
				h["nights"] = int(f["nights_min"])
			if RunScenesData.match_item(s, h, fixed):
				return h
	return {}


## 读这一次开出来的页面：每个选项的小字、好处、代价，查出这一次的错。
static func _read(sc: Dictionary, s: Dictionary, day: int, how: String) -> Dictionary:
	var v := RunFlow.view(s)
	var bind: Dictionary = s["now"].get("bind", {})
	var cs: Array = sc.get("choices", [])
	var shown: Array = v["body"].get("choices", [])
	var rows: Array = []
	var by_i := {}
	for c in shown:
		by_i[int(c["i"])] = c
	for i in cs.size():
		if not by_i.has(i):
			continue  # 这次没亮出来的选项（要填的那件没绑上）不算
		var ms: Array = by_i[i].get("marks", [])
		var parts := _parts(s, cs[i], bind)
		rows.append({"text": str(cs[i].get("text", "")), "marks": "".join(ms), "list": ms,
			"blind": ms.is_empty() or ms == [RunMarks.STORY] or ms == [RunMarks.NONE],
			"good": parts["good"].filter(func(t): return ms.has(t)), "good_all": parts["good"], "cost": parts["cost"]})
	var where := "%s（第 %d 天，%s）" % [sc["id"], day, how]
	var errs: Array = []
	if rows.size() >= 2:
		if rows.all(func(r): return bool(r["blind"])):
			errs.append("%s：所有选项都只写「会影响之后的剧情」或「没有奖励」" % where)
		if not rows.any(func(r): return not (r["good"] as Array).is_empty()):
			errs.append("%s：没有一个选项写明好处" % where)
	for r in rows:
		# 给了东西一句都没写才算错；好处多于两句时只写最前面的，不算漏
		if not (r["good_all"] as Array).is_empty() and (r["good"] as Array).is_empty():
			errs.append("%s：「%s」给了%s，小字没写" % [where, r["text"], r["good_all"][0]])
	var seen := {}
	for r in rows:
		var m := str(r["marks"])
		if seen.has(m) and rows.size() >= 2:
			errs.append("%s：「%s」和「%s」小字一样：%s" % [where, seen[m], r["text"], m])
		seen[m] = r["text"]
	for a in rows:
		if (a["cost"] as Array).is_empty():
			continue
		var rest: Array = (a["list"] as Array).filter(func(t): return not (a["cost"] as Array).has(t))
		for b in rows:
			if b == a or not (b["cost"] as Array).is_empty():
				continue
			if rest == b["list"] or (rest.is_empty() and ((b["list"] as Array) == [RunMarks.NONE] or (b["list"] as Array) == [RunMarks.STORY])):
				errs.append("%s：「%s」花了代价，换来的和不花的「%s」一样" % [where, a["text"], b["text"]])
	var replies: Array = []
	for c in cs:
		var rp: Variant = c.get("reply")
		replies.append({"who": str(rp.get("who", "")) if rp is Dictionary and rp.get("who") != null else "",
			"text": RunEvents.fill(s, str(rp.get("text", "")), bind) if rp is Dictionary else "",
			"aside": RunEvents.fill(s, str(rp.get("aside", "")), bind) if rp is Dictionary else ""})
	var names := {}
	for key in bind:
		if not str(key).contains("."):
			names[key] = RunMarks._n(s, bind, "$" + str(key))
	return {"day": day, "how": how, "where": where, "choices": rows, "errs": errs, "body": v["body"], "names": names, "replies": replies}


## 一个选项的好处、代价各会写成哪几句（和小字同一套生成）。
static func _parts(s: Dictionary, ch: Dictionary, bind: Dictionary) -> Dictionary:
	var good: Array = []
	var cost: Array = []
	for v in ch.get("now", []):
		if not v is Dictionary or v.is_empty():
			continue
		var k := str(v.keys()[0])
		var t := RunMarks.of(s, v, bind)
		if k == "help":
			t = RunMarks.GOOD + RunMarks._story_text(s, k, v[k]) if RunMarks._story_text(s, k, v[k]) != "" else ""
		if t == "":
			continue
		if RunMarks.is_good(k, v[k]):
			good.append(t)
		elif k == "away" and t.contains(" perk"):
			good.append(t)  # 寄存：送走是代价，回来时的强化是好处，算好处
		elif (RunMarks.is_loss(k, v[k]) and k != "person") or COST_VERBS.has(k):
			cost.append(t)
	for l in ch.get("later", []) if ch.get("later") is Array else []:
		if not l is Dictionary:
			continue
		var lm: Array = RunMarks._later_marks(s, [l], bind)
		if l.get("do", []).any(func(v): return v is Dictionary and not v.is_empty() and RunMarks.is_good(str(v.keys()[0]), v.values()[0])):
			for m in lm:
				if not bool(m["loss"]):
					good.append(str(m["text"]))
	return {"good": good, "cost": cost}


## 选项里写的标记，没有一处读：场面的 when / need、委托、别的数据表、代码里都找不到它。
static func unread_flags() -> Array:
	var text := readers_text()
	var out: Array = []
	for f in written_flags():
		if not text.contains("\"%s\"" % f):
			out.append(f)
	return out


## 选项写下的标记 → 写它的场面。
static func written_flags() -> Dictionary:
	var out := {}
	for sc in RunData.get_all()["scenes"]:
		for ch in sc.get("choices", []):
			for v in ch.get("now", []):
				if v is Dictionary and not v.is_empty() and FLAG_VERBS.has(str(v.keys()[0])):
					var f := str(v.values()[0])
					if not out.has(f):
						out[f] = []
					out[f].append(str(sc["id"]))
	return out


## 会读标记的地方拼成一大串：场面的 when 和选项的 need、委托和别的数据、代码。写标记的那一句不算。
static func readers_text() -> String:
	if _readers != "":
		return _readers
	var parts: Array = []
	for sc in RunData.get_all()["scenes"]:
		parts.append(JSON.stringify(sc.get("when", {})))
		for a in sc.get("again", []):
			parts.append(JSON.stringify(a.get("if", {})))
		for ch in sc.get("choices", []):
			parts.append(JSON.stringify(ch.get("need", [])))
			parts.append(JSON.stringify(ch.get("when", {})))
		for ln in sc.get("lines", []):
			if ln is Dictionary:
				parts.append(JSON.stringify(ln.get("when", {})))
	for dir in ["res://data/story/quests/", "res://data/run/", "res://data/systems/"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"):
				parts.append(FileAccess.get_file_as_string(dir + f))
	_scan_gd("res://src/", parts)
	_readers = "\n".join(parts)
	return _readers


static func _scan_gd(dir: String, parts: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and not dir.contains("/cli/") and f != "choice_census.gd":
			parts.append(FileAccess.get_file_as_string(dir + f))
	for d in DirAccess.get_directories_at(dir):
		_scan_gd(dir + d + "/", parts)


## 普查里算错的：每场每天每种状态的错，再加开不起来的场面、没人读的标记。
static func errors(rep: Dictionary) -> Array:
	var out: Array = []
	for sc in rep["scenes"]:
		if not bool(sc["opened"]) and sc["choices"].is_empty():
			out.append("%s：哪一天、哪种状态都开不起来" % sc["id"])
		out.append_array(sc["errs"])
	for f in rep["unread"]:
		out.append("标记「%s」没有任何地方读" % f)
	return out


static func summary(rep: Dictionary) -> String:
	var n_choice := 0
	var n_blind := 0
	var n_scene_blind := 0
	var n_scene := 0
	var n_runs := 0
	var n_shut := 0
	var n_nogood := 0
	for sc in rep["scenes"]:
		n_runs += int(sc["runs"])
		if not bool(sc["opened"]):
			n_shut += 1
		var rows: Array = sc["choices"]
		if rows.is_empty():
			continue
		n_scene += 1
		n_choice += rows.size()
		n_blind += rows.filter(func(r): return bool(r["blind"])).size()
		if rows.size() >= 2 and rows.all(func(r): return bool(r["blind"])):
			n_scene_blind += 1
		if (sc["errs"] as Array).any(func(e): return str(e).contains("没有一个选项写明好处")):
			n_nogood += 1
	var errs := errors(rep)
	return "场面 %d 个（开了 %d 次，开不起来 %d 个）、选项 %d 个；只出 STORY/NONE 的选项 %d 个，整场都只出这两句的场面 %d 个；某天没有一个选项写明好处的场面 %d 个；没人读的标记 %d 个；算错 %d 条" % [
		n_scene, n_runs, n_shut, n_choice, n_blind, n_scene_blind, n_nogood, rep["unread"].size(), errs.size()]
