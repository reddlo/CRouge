class_name RunLater
## 场面里的 later：什么时候、在哪儿看得见。到点做 do 里的动词，或者出一句 say。
## 触发点：now、next_step、next_morning、in_days:N、day:N、night:N、stall:谁、meet:谁、delivered:N、expired:N、night8、next_run。


static func add(state: Dictionary, l: Dictionary, bind: Dictionary, scene_id: String) -> void:
	var after := str(l.get("after", "now"))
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
	var day := int(state["day"])
	var keep: Array = []
	var due: Array = []
	for e in state["later"]:
		if _match(str(e["after"]), trigger, day, int(e["day"])):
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
			return
		for k in d:
			RunVerbs.apply(state, {k: d[k]}, bind)
	elif d is Array:
		for v in d:
			RunVerbs.apply(state, v, bind)
	for k in RunVerbs.KNOWN:
		if e.has(k) and k != "say":
			RunVerbs.apply(state, {k: e[k]}, bind)
