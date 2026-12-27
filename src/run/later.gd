class_name RunLater
## 场面里的 later：什么时候、在哪儿看得见。到点做 do 里的动词，或者出一句 say。
## 触发点见 AFTER（冒号结尾的是前缀）。$变量（returned:$big、due_eve:$q）在排进来时就换成那件的 uid。

## 认得的 after、until（契约七第六节）。数据写了别的，当场 push_error，这条不排。
const AFTER_SPEC := ["now", "next_step", "next_morning", "in_days:", "day:", "night:", "stall:", "meet:", "delivered:", "expired:",
	"night8", "next_run", "returned:", "debt_due", "debt_grown", "due_eve:", "rack", "morning"]
const UNTIL_SPEC := ["once", "run_end", "next_run", "day:", ""]
## later 一条里能写的键。
const KEYS := ["after", "until", "say", "do"]


static func after_ok(after: String) -> bool:
	for a in AFTER_SPEC:
		if (str(a).ends_with(":") and after.begins_with(a) and after.length() > str(a).length()) or after == a:
			return true
	return false


static func until_ok(until: String) -> bool:
	return UNTIL_SPEC.has(until) or (until.begins_with("day:") and until.trim_prefix("day:").is_valid_int())


static func add(state: Dictionary, l: Dictionary, bind: Dictionary, scene_id: String) -> void:
	var after := str(l.get("after", "now"))
	if not after_ok(after) or not until_ok(str(l.get("until", "once"))):
		push_error("later 的 after/until 不认得：%s / %s（%s）" % [after, l.get("until", ""), scene_id])
		return
	if after.contains(":$"):
		var head := after.get_slice(":", 0)
		after = "%s:%d" % [head, RunVerbs.ref(bind, after.get_slice(":", 1))]
	var e := {"after": after, "until": str(l.get("until", "once")), "bind": bind.duplicate(), "scene": scene_id, "day": int(state["day"])}
	for k in l:
		if not ["after", "until"].has(k):
			e[k] = l[k]
	if after == "next_run":
		state["meta_delta"]["later"].append(e)
		return
	if after == "now":
		_run(state, e)
		return
	state["later"].append(e)


## 某个触发点到了：把对得上的都做掉，一次性的删掉。
static func fire(state: Dictionary, trigger: String) -> void:
	var m := RunFlow.later_begin(state)
	_fire(state, trigger)
	RunFlow.later_end(state, m)


static func _fire(state: Dictionary, trigger: String) -> void:
	var day := int(state["day"])
	var keep: Array = []
	var due: Array = []
	var eve: Array = []
	if trigger == "morning":
		for r in state.get("quests", []):
			if int(r["due"]) > 0 and int(r["due"]) - 1 == day:
				eve.append("due_eve:%d" % int(r["uid"]))
	for e in state["later"]:
		var u := str(e.get("until", "once"))
		if u.begins_with("day:") and day > int(u.trim_prefix("day:")):
			continue  # 过了期限，不再出
		if _match(str(e["after"]), trigger, day, int(e["day"])) or eve.has(str(e["after"])):
			due.append(e)
			if str(e["until"]) != "once" and str(e["until"]) != "" and not str(e["after"]).begins_with("in_days") and not str(e["after"]).begins_with("day:"):
				keep.append(e)
		else:
			keep.append(e)
	state["later"] = keep
	for e in due:
		_run(state, e)


static func _match(after: String, trigger: String, day: int, added: int) -> bool:
	if after == trigger:
		return true
	if trigger == "morning":
		if after == "next_morning":
			return day == added + 1
		if after.begins_with("in_days:"):
			return day == added + int(after.split(":")[1])
		if after.begins_with("day:"):
			return day == int(after.split(":")[1])
	if trigger == "rack":
		if after.begins_with("night:"):
			return day == int(after.split(":")[1])
		if after == "night8":
			return day == 8
	return false


static func _run(state: Dictionary, e: Dictionary) -> void:
	var bind: Dictionary = e.get("bind", {})
	if e.get("say") is Dictionary:
		RunVerbs.apply(state, {"say": e["say"]}, bind)
	var d: Variant = e.get("do", null)
	if d is Dictionary:
		if d.has("note"):
			push_error("later 的 do 写的是 note，不是动词（%s）" % e.get("scene", ""))  # 不静默跳过（契约七）
			return
		for k in d:
			RunVerbs.apply(state, {k: d[k]}, bind)
	elif d is Array:
		for v in d:
			RunVerbs.apply(state, v, bind)
	for k in RunVerbs.known():
		if e.has(k) and k != "say":
			RunVerbs.apply(state, {k: e[k]}, bind)
