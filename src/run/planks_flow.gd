class_name RunPlanks
## 板材（11 第 5 节）：每段两块，一共六块。清早三选一，可以不拿；铺哪段由玩家选；
## 铺满的段要换下一块，换下来的进 spare，能挪去别段。剧情 gain_plank 买来的也走这里。

const PER_SEG := 2
const SEG_CN := {1: "Inner", 2: "Middle", 3: "Outer"}
const EASY_COUNT := 8
const SHAPES := ["方", "圆", "软", "气"]
## 「和这种形状有关」的例外（原来按中文说明里有没有那个字认：「对方」「我方」也带「方」；概率不许变，照原样列出）。
const NOT_SQUARE := ["kanban", "pingban", "jinban", "baofupi", "shuanban", "chaoban", "dingban", "huichaoban", "gangban", "zhanban", "xianyuban"]
const ALSO_GAS := ["ganban", "louqiban"]


static func row(id: String) -> Dictionary:
	return SysData.db().get("planks", {}).get(id, {})


static func segs_of(id: String) -> Array:
	var out: Array = []
	for x in row(id).get("segs", [1, 2, 3]):
		out.append(int(x))
	return out


## 能出的板材：引擎认得的；第一局只从八块最好懂的里抽（没写 segs、没改臂和声、只有一条效果的头八块）。
static func pool(s: Dictionary) -> Array:
	var all: Array = SysData.db().get("planks", {}).values()
	all.sort_custom(func(a, b): return str(a["id"]) < str(b["id"]))
	var laid: Array = s["planks"].map(func(p): return str(p["id"])) + s.get("plank_spare", []).map(func(p): return str(p["id"]))
	var out: Array = all.filter(func(p): return RunSys.engine_knows(p) and not laid.has(str(p["id"])) and str(p["id"]) != "baofupi")
	if int(s.get("run_no", 1)) <= 1:
		var easy: Array = out.filter(func(p): return not p.has("segs") and not p.has("side") and p.get("abil", []).size() <= 1)
		out = easy.slice(0, EASY_COUNT)
	return out


## 三选一，至少一块和架上最多的形状有关。
static func options(s: Dictionary) -> Array:
	var cands := RunRng.shuffled(s, "event", pool(s))
	var picks: Array = cands.slice(0, 3)
	var shape := _main_shape(s)
	if shape != "" and not picks.any(func(p): return _about(p, shape)):
		for p in cands.slice(3):
			if _about(p, shape):
				if picks.size() >= 3:
					picks[2] = p
				else:
					picks.append(p)
				break
	return picks.map(func(p): return {"id": str(p["id"]), "price": 0})


static func _about(p: Dictionary, shape: String) -> bool:
	var id := str(p.get("id", ""))
	if (str(p.get("tags", "")) + JSON.stringify(p.get("abil", []))).contains(shape):
		return true
	match shape:
		"方":
			return not NOT_SQUARE.has(id)
		"圆":
			return p.get("abil", []).any(func(a): return str(a.get("on", "")).begins_with("roll_"))
		"气":
			return ALSO_GAS.has(id) or p.get("abil", []).any(func(a): return str(a.get("on", "")).begins_with("pop_") or (a.get("do", []) as Array).any(func(d): return str(d.get("a", "")) == "gas"))
	return false


static func _main_shape(s: Dictionary) -> String:
	var n := {}
	for h in s["shelf"]:
		for ch in str(RunData.item(str(h["id"])).get("tags", "")):
			if SHAPES.has(ch):
				n[ch] = int(n.get(ch, 0)) + 1
	var best := ""
	for k in n:
		if best == "" or int(n[k]) > int(n[best]):
			best = k
	return best


static func enter(s: Dictionary, opts: Array, morning: bool, rest: Array) -> void:
	if opts.is_empty() and s.get("plank_spare", []).is_empty():
		if morning:
			RunFlow.enter_map(s)
		else:
			s["now"] = {"after": rest}
			RunFlow.end_step(s)
		return
	s["phase"] = "plank"
	s["now"] = {"kind": "plank", "options": opts, "after": rest, "morning": morning}


static func in_seg(s: Dictionary, seg: int) -> Array:
	return s["planks"].filter(func(p): return int(p["seg"]) == seg)


## 这一块铺这一段行不行：不行的原因给玩家看；满了不算不行（要换下一块）。
static func seg_why(s: Dictionary, id: String, seg: int) -> String:
	if not segs_of(id).has(seg):
		return "Only fits " + " or ".join(segs_of(id).map(func(x): return SEG_CN[int(x)]))
	return ""


## {"do":"lay","i":0,"seg":2,"replace":0} 或 {"do":"lay","spare":0,"seg":1}。
static func lay(s: Dictionary, a: Dictionary) -> String:
	var seg := int(a.get("seg", 0))
	if seg < 1 or seg > 3:
		return "Pick a zone: Inner, Middle or Outer"
	var id := ""
	var from_spare := a.has("spare")
	if from_spare:
		var k := int(a["spare"])
		if k < 0 or k >= s["plank_spare"].size():
			return "No such plank"
		id = str(s["plank_spare"][k]["id"])
	else:
		var opts: Array = s["now"].get("options", [])
		var i := int(a.get("i", -1))
		if i < 0 or i >= opts.size():
			return "No such plank"
		id = str(opts[i]["id"])
	var why := seg_why(s, id, seg)
	if why != "":
		return why
	var here := in_seg(s, seg)
	if here.size() >= PER_SEG:
		if not a.has("replace"):
			return "%s already has 2 planks. Pick one to swap out." % SEG_CN[seg]
		var j := int(a["replace"])
		if j < 0 or j >= here.size():
			return "No such plank"
		var gone: Dictionary = here[j]
		s["planks"].erase(gone)
		s["plank_spare"].append({"id": gone["id"]})
	s["planks"].append({"id": id, "seg": seg})
	s["planks_laid"] = int(s.get("planks_laid", 0)) + 1
	if from_spare:
		s["plank_spare"].remove_at(int(a["spare"]))
	else:
		s["now"]["options"] = []
	return _maybe_done(s)


## 三选一挑过了、换下来的也挪完了，就走；还有换下来的，留在这张画面上挪。
static func _maybe_done(s: Dictionary) -> String:
	if not s["now"]["options"].is_empty() or not s["plank_spare"].is_empty():
		return ""
	return leave(s)


## 不拿了（三选一可以不拿）；换下来没挪的那几块就不要了。
static func leave(s: Dictionary) -> String:
	if not s.get("plank_spare", []).is_empty():
		s["notes"].append("Threw away: %s" % ", ".join(s["plank_spare"].map(func(p): return str(row(str(p["id"])).get("name", p["id"])))))
		s["plank_spare"] = []
	if bool(s["now"].get("morning", false)):
		RunFlow.enter_map(s)
	else:
		var rest: Array = s["now"].get("after", [])
		s["now"] = {"after": rest}
		RunFlow.end_step(s)
	return ""


static func view(s: Dictionary) -> Dictionary:
	var opts: Array = []
	var list: Array = s["now"].get("options", [])
	for i in list.size():
		opts.append(_card(s, str(list[i]["id"]), i))
	var spare: Array = []
	for k in s.get("plank_spare", []).size():
		spare.append(_card(s, str(s["plank_spare"][k]["id"]), k))
	return {"options": opts, "spare": spare, "laid": RunView._laid(s), "per_seg": PER_SEG, "skip": true}


static func _card(s: Dictionary, id: String, i: int) -> Dictionary:
	var r := row(id)
	var why := {}
	for seg in [1, 2, 3]:
		var w := seg_why(s, id, seg)
		if w == "" and in_seg(s, seg).size() >= PER_SEG:
			w = "Full. Swap one out."
		why[str(seg)] = w
	return {"i": i, "id": id, "name": str(r.get("name", id)), "text": RunWords.plank_text(s, id), "segs": segs_of(id), "seg_why": why}
