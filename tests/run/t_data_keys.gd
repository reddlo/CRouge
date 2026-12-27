extends RefCounted
## 总闸：场面、托付、板材、弯法数据里用到的每个 when、need、do、after、until、bind 键，代码都要认得。
## 名单取代码里的常量（契约七第六节），数据写了代码不认的东西这里就没过；运行时同样当场 push_error。
## run_tests.gd 的 t_data_keys 调 run_all。

var errs: Array = []


func run_all(ok: Callable) -> void:
	errs = []
	for f in _files("res://data/story/scenes/"):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
		for sc in (d if d is Array else [d]):
			_scene(f.get_file(), sc)
	for f in _files("res://data/story/quests/"):
		var q: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
		for k in ["on_deliver", "on_expire"]:
			_verbs("%s.%s" % [f.get_file(), k], q.get(k, []) if q is Dictionary else [])
	_planks()
	_handles()
	ok.call(errs.is_empty(), "数据里的键代码都认得（%d 处不认得）：%s" % [errs.size(), errs.slice(0, 8)])


func _files(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		errs.append("读不到 %s" % dir)
		return out
	for n in d.get_files():
		if n.ends_with(".json"):
			out.append(dir + n)
	return out


func _bad(where: String, what: String) -> void:
	errs.append("%s：%s" % [where, what])


func _scene(file: String, sc: Variant) -> void:
	if not sc is Dictionary:
		return
	var id := "%s/%s" % [file, sc.get("id", "?")]
	_when(id + ".when", sc.get("when", null))
	for name in (sc.get("bind", {}) if sc.get("bind") is Dictionary else {}):
		var b: Dictionary = sc["bind"][name]
		if not RunScenesData.BIND_PICK.has(str(b.get("pick", "first"))):
			_bad(id, "bind.%s.pick 不认得：%s" % [name, b.get("pick")])
		if b.has("from") and not RunScenesData.BIND_FROM.has(str(b["from"])):
			_bad(id, "bind.%s.from 不认得：%s" % [name, b["from"]])
		_filter(id + ".bind." + str(name), b.get("filter", {}))
	for i in sc.get("choices", []).size():
		var ch: Dictionary = sc["choices"][i]
		var w := "%s.choices[%d]" % [id, i]
		_when(w + ".when", ch.get("when", null))
		for n in ch.get("need", []):
			for k in n:
				if not RunVerbs.NEED_SPEC.has(k):
					_bad(w, "need 不认得：%s" % k)
				else:
					var e := RunVerbs.check_value(RunVerbs.NEED_SPEC[k], n[k], "need." + k)
					if e != "":
						_bad(w, e)
				if k == "has":
					_filter(w + ".need.has", n[k])
		_verbs(w + ".now", ch.get("now", []))
		for l in ch.get("later", []):
			_later(w + ".later", l)
	for l in sc.get("lines", []):
		if l is Dictionary:
			_when(id + ".lines.when", l.get("when", null))


func _when(where: String, w: Variant) -> void:
	if not w is Dictionary:
		return
	for k in w:
		if not RunScenesData.WHEN_SPEC.has(k):
			_bad(where, "when 不认得：%s" % k)
	if w.get("history") is Dictionary:
		for k in w["history"]:
			if not RunHistory.HISTORY_SPEC.has(k):
				_bad(where, "history 不认得：%s" % k)
	if w.get("shelf") is Array:
		for c in w["shelf"]:
			if c is Dictionary:
				_filter(where + ".shelf", c.get("count", {}))


func _filter(where: String, f: Variant) -> void:
	if not f is Dictionary:
		return
	for k in f:
		if not RunScenesData.FILTER_SPEC.has(k):
			_bad(where, "筛选键不认得：%s" % k)


func _verbs(where: String, arr: Variant) -> void:
	if arr is Dictionary:
		arr = [arr]
	if not arr is Array:
		return
	for v in arr:
		if not v is Dictionary:
			continue
		for k in v:
			if not RunVerbs.DO_SPEC.has(k):
				_bad(where, "动词不认得：%s" % k)
				continue
			var e := RunVerbs.check_value(RunVerbs.DO_SPEC[k], v[k], "do." + k)
			if e != "":
				_bad(where, e)
			if k == "away" and v[k] is Dictionary and v[k].get("back") is Array:
				for b in v[k]["back"]:
					for bk in b:
						if not RunVerbs.BACK.has(bk):
							_bad(where, "away.back 不认得：%s" % bk)


func _later(where: String, l: Variant) -> void:
	if not l is Dictionary:
		return
	for k in l:
		if not RunLater.KEYS.has(k):
			_bad(where, "later 的键不认得：%s" % k)
	if not RunLater.after_ok(str(l.get("after", "now"))):
		_bad(where, "after 不认得：%s" % l.get("after"))
	if not RunLater.until_ok(str(l.get("until", "once"))):
		_bad(where, "until 不认得：%s" % l.get("until"))
	var d: Variant = l.get("do", null)
	if d is Dictionary and d.has("note"):
		_bad(where, "do 里写的是给人看的 note，不是动词")
	elif d != null:
		_verbs(where + ".do", d)
	if l.has("say"):
		var e := RunVerbs.check_value(RunVerbs.DO_SPEC["say"], l["say"], "say")
		if e != "":
			_bad(where, e)


## 板材：每条本事的 on 是触发零件、do 的 a 是动作零件（data/parts）。
func _planks() -> void:
	var parts: Dictionary = RunData.get_all()["parts"]
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/planks.json"))
	for p in (rows if rows is Array else []):
		for a in p.get("abil", []):
			if not parts["triggers"].has(str(a.get("on", ""))):
				_bad("planks/" + str(p.get("id")), "on 不认得：%s" % a.get("on"))
			for d in a.get("do", []):
				if not parts["actions"].has(str(d.get("a", ""))):
					_bad("planks/" + str(p.get("id")), "动作不认得：%s" % d.get("a"))


## 弯法：rule 里的每个键，src 里要有代码读它。
func _handles() -> void:
	var code := ""
	for dir in ["res://src/systems/", "res://src/run/", "res://src/rules/"]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for n in d.get_files():
			if n.ends_with(".gd"):
				code += FileAccess.get_file_as_string(dir + n)
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/handles.json"))
	for h in (rows if rows is Array else []):
		for k in h.get("rule", {}):
			if not code.contains("\"%s\"" % k):
				_bad("handles/" + str(h.get("id")), "rule 的键没有代码读：%s" % k)
