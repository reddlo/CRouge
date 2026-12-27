class_name RunChoiceMarks
## 选项小字普查（协调者 12-27「闭着眼选」）。给 src/cli/rules_choice_marks.gd 和 tests/run/t_choice_marks.gd 用。
## 每个场面造一个像样的状态开起来（架上四件、30 金币），读页面上每个选项真出的小字，再对着数据数：
##   - 只出 STORY 或 NONE 的选项；整场都只出这两句的场面；
##   - 同场两个选项小字一模一样；
##   - 整场（两项以上的）没有一个看得见得失的选项；
##   - 选项写了标记，却没有任何场面、委托、代码读它。

## 看得见的得失：钱、东西、强化、木板、配件、当晚或这一局的加减、换对手、欠债这些。
const GAIN_VERBS := ["money", "gain_item", "lose_item", "quest_in", "quest_give", "deliver", "gain_part", "gain_plank",
	"dent", "tier_up", "flaw_off", "off_tonight", "bench", "switch", "stall", "debt", "repay", "recall", "away",
	"arch", "foe", "high", "take_out", "nest", "lock_inner", "fam_open", "quest_double", "wild", "plank"]
const FLAG_VERBS := ["flag", "flag_ever"]

static var _ids: Array = []
static var _readers := ""


static func census() -> Dictionary:
	var scenes: Array = []
	for sc in RunData.get_all()["scenes"]:
		if str(sc["id"]).begins_with("ending_"):
			continue
		scenes.append(_one(sc))
	return {"scenes": scenes, "unread": unread_flags()}


static func _one(sc: Dictionary) -> Dictionary:
	var marks: Array = []
	for k in 8:
		var s := _state(sc, k)
		RunEvents.start_scene(s, sc)
		if s["now"].get("bind", {}).has("_fail"):
			continue
		var v := RunFlow.view(s)
		if not v["body"].has("choices"):
			continue
		marks = v["body"]["choices"].map(func(c): return "".join(c.get("marks", [])))
		break
	var cs: Array = sc.get("choices", [])
	var opened := not marks.is_empty()
	if not opened:
		# 绑不上（要委托、过期的、带缺陷的那件）：绑定一律当「你挑的物品」算小字
		var s0 := _state(sc, 0)
		var bind := {}
		for key in sc.get("bind", {}):
			bind[key] = 0
			bind[key + ".choose"] = true
		marks = cs.map(func(c): return "".join(RunEvents.marks(s0, c, bind)))
	var rows: Array = []
	for i in cs.size():
		var m: String = str(marks[i]) if i < marks.size() else ""
		rows.append({"text": str(cs[i].get("text", "")), "marks": m, "blind": m == RunMarks.STORY or m == RunMarks.NONE or m == "",
			"gain": _has_gain(cs[i])})
	return {"id": str(sc["id"]), "day": sc.get("when", {}).get("day", []), "choices": rows, "opened": opened}


static func _has_gain(ch: Dictionary) -> bool:
	for v in ch.get("now", []):
		if v is Dictionary and not v.is_empty() and GAIN_VERBS.has(str(v.keys()[0])):
			return true
	for l in ch.get("later", []) if ch.get("later") is Array else []:
		for v in l.get("do", []):
			if v is Dictionary and not v.is_empty() and GAIN_VERBS.has(str(v.keys()[0])):
				return true
	return false


## 和 tests/run/t_review4.gd 的 _state 一样的造法：开到场面的那一天，架上四件，30 金币。
static func _state(sc: Dictionary, k: int) -> Dictionary:
	var s := RunFlow.new_run(500 + k, "plain", 0, {"runs": 6, "past": [{"id": "p", "run": 2, "by_day": {"3": {"items": [{"id": "gundan", "tier": 0, "cell": 1}]}}, "swallowed": {"id": "gundan", "tier": 0}, "quest_to": "撑着", "quest_dent": "jian", "lost_night": 2, "lost_to": "晒两天"}]})
	var d: Variant = sc.get("when", {}).get("day", [3, 7])
	var day := clampi(int(d[0]) if d is Array and not d.is_empty() else 4, 2, 8)
	while int(s["day"]) < day:
		RunFlow.start_day(s)
	s["shelf"] = []
	s["bag"] = []
	s["quests"] = []
	if _ids.is_empty():
		_ids = RunData.items().keys()
		_ids.sort()
	for j in 4:
		RunShelf.place_new(s, RunShelf.new_item(s, str(_ids[(k * 37 + j * 53) % _ids.size()]), (k + j) % 3))
	s["money"] = 30
	if JSON.stringify(sc).contains("\"repay\""):
		s["debt"] = {"repay": 8, "due": int(s["day"]) + 1, "iou": 0}  # 要还账的场面：先欠着一笔
	s["phase"] = "event"
	s["step"] = 1
	return s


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


## 会读标记的地方拼成一大串：场面的 when 和选项的 need/no_flag、委托和别的数据、代码。写标记的那一句不算。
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
	for dir in ["res://data/story/quests/", "res://data/run/", "res://data/systems/"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"):
				parts.append(FileAccess.get_file_as_string(dir + f))
	_scan_gd("res://src/", parts)
	_readers = "\n".join(parts)
	return _readers


static func _scan_gd(dir: String, parts: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and not dir.contains("/cli/"):
			parts.append(FileAccess.get_file_as_string(dir + f))
	for d in DirAccess.get_directories_at(dir):
		_scan_gd(dir + d + "/", parts)


## 普查里算错的：整场只出 STORY/NONE、同场小字相同、两项以上却没有一个看得见得失、没人读的标记。
static func errors(rep: Dictionary) -> Array:
	var out: Array = []
	for sc in rep["scenes"]:
		var rows: Array = sc["choices"]
		if rows.size() < 2:
			continue
		if rows.all(func(r): return bool(r["blind"])):
			out.append("%s：所有选项都只写「会影响之后的剧情」或「没有奖励」" % sc["id"])
		if not rows.any(func(r): return bool(r["gain"])):
			out.append("%s：没有一个选项带看得见的得失" % sc["id"])
		var seen := {}
		for r in rows:
			var m := str(r["marks"])
			if seen.has(m):
				out.append("%s：「%s」和「%s」小字一样：%s" % [sc["id"], seen[m], r["text"], m])
			seen[m] = r["text"]
	for f in rep["unread"]:
		out.append("标记「%s」没有任何地方读" % f)
	return out


static func summary(rep: Dictionary) -> String:
	var n_choice := 0
	var n_blind := 0
	var n_scene_blind := 0
	var n_scene := 0
	for sc in rep["scenes"]:
		var rows: Array = sc["choices"]
		if rows.is_empty():
			continue
		n_scene += 1
		n_choice += rows.size()
		n_blind += rows.filter(func(r): return bool(r["blind"])).size()
		if rows.size() >= 2 and rows.all(func(r): return bool(r["blind"])):
			n_scene_blind += 1
	var errs := errors(rep)
	return "场面 %d 个、选项 %d 个；只出 STORY/NONE 的选项 %d 个，整场都只出这两句的场面 %d 个；没人读的标记 %d 个；算错 %d 条" % [
		n_scene, n_choice, n_blind, n_scene_blind, rep["unread"].size(), errs.size()]
