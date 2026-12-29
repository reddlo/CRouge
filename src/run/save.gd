class_name RunSave
## 存档（契约 4-run 第 3 节）：run.json 一局，meta.json 跨局，past/<编号>.json 往局阵容。
## 先写临时文件再改名，留一份上一版（.bak）。版本认不得：说清楚、另存备份、不删。

const V := 1


## 用户目录只认这一个函数（存档、日志、窗口图标、单开锁都从这里来）：
## 导出的正式包用 user://heavyend/；用编辑器引擎跑的（测试、脚本、截图、自动打、审查脚本）一律在 user://dev/，
## 没带 --data 也碰不到玩家的存档（12-27 08:53 一次审查脚本没带 --data，写到了主人的真存档）。
static func home() -> String:
	return "user://dev/" if OS.has_feature("editor") else "user://heavyend/"


## 测试和脚本的临时目录：user://dev/tmp/<名字>/（只在编辑器引擎下用）。
static func scratch(name: String) -> String:
	return "user://dev/tmp/".path_join(name)+"/"


static func run_path(dir: String) -> String:
	return dir.path_join("run.json")


static func meta_path(dir: String) -> String:
	return dir.path_join("meta.json")


## 测试用：模拟写盘失败（"store" 写不进、"reread" 写进去了但读回来不对）。正式运行时永远是空串。
static var test_fault: String = ""  # "store"、"reread"、"rename"、"kill_mid_remove"（删存档删到一半）


## 写一个 JSON 文件。返回空串是成功，否则是一句说明。
## 先写 .tmp，写完核对（写入成功、无 IO 错误、读回来长度一样且能解析），三样都过才把正式档轮换成 .bak、
## 再把 .tmp 改名过来。任何一样不过：删掉 .tmp，正式档和 .bak 一个字都不动。
static func write_json(path: String, data: Dictionary) -> String:
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		var e := DirAccess.make_dir_recursive_absolute(dir)
		if e != OK:
			return "Couldn't make the save folder (error %d)" % e
	var tmp := path + ".tmp"
	var text := JSON.stringify(data, " ", false)
	var why := _write_tmp(tmp, text)
	if why != "":
		DirAccess.remove_absolute(tmp)
		return why
	if FileAccess.file_exists(path):
		var bak := path + ".bak"
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		var e1 := DirAccess.rename_absolute(path, bak)
		if e1 != OK:
			DirAccess.remove_absolute(tmp)
			return "Save failed: couldn't keep the last save (error %d). Your old save is unchanged." % e1
	var e2 := DirAccess.rename_absolute(tmp, path)
	if e2 != OK:
		return "Save failed (error %d). The last save is still there and loads next time." % e2
	return ""


static func _write_tmp(tmp: String, text: String) -> String:
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "Save failed: couldn't write the save file (error %d). Your old save is unchanged." % FileAccess.get_open_error()
	var stored := f.store_string(text) and test_fault != "store"
	f.flush()
	var io := f.get_error()
	f.close()
	if not stored or io != OK:
		return "Save failed: the disk may be full or the file in use (error %d). Your old save is unchanged." % io
	var back := FileAccess.get_file_as_string(tmp)
	if test_fault == "reread" or back.length() != text.length() or JSON.parse_string(back) == null:
		return "Save failed: the new file didn't check out. Your old save is unchanged."
	return ""


## 读一个 JSON 文件：{"ok","data","error","note"}。没有文件 ok=true、data 为空。
## 正式档没了或坏了：坏的挪成 .broken.keep（只挪一次），再依次试 .tmp 和 .bak，用上了在 note 里说一句。
static func read_json(path: String) -> Dictionary:
	var main := _parse(path)
	if main.ok:
		return main
	var why: String = main.error
	if FileAccess.file_exists(path):
		var moved := _move_aside(path, str(main.get("tag", "broken")))
		if moved == "":
			# 挪不动（磁盘满、被占着）：原档原地留着，不删，也不往下退，免得之后存盘把它盖掉
			return {"ok": false, "data": {}, "error": "The save file %s and couldn't be set aside. It was left alone (%s)." % [why, path.get_file()], "note": ""}
		why = "The save file %s. A copy was kept as %s." % [why, moved.get_file()]
	for alt: String in [path + ".tmp", path + ".bak"]:
		var r := _parse(alt)
		if r.ok and not (r.data as Dictionary).is_empty():
			r["note"] = "The save file was lost or damaged. Loaded the last backup."
			if why != "":
				r["note"] += " " + why
			return r
	if why == "":
		return {"ok": true, "data": {}, "error": "", "note": ""}
	return {"ok": false, "data": {}, "error": why, "note": ""}


## 读一个文件本身：不存在算「没有」（ok=false、error 为空）。坏了的回 tag，由 read_json 统一挪走一次。
static func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "data": {}, "error": "", "note": ""}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		return {"ok": false, "data": {}, "error": "is damaged (can't read line %d)" % j.get_error_line(), "note": "", "tag": "broken"}
	var data: Variant = RunData._ints(j.data)
	if not data is Dictionary:
		return {"ok": false, "data": {}, "error": "has the wrong format", "note": "", "tag": "broken"}
	var v := int(data.get("v", 0))
	if v != V:
		return {"ok": false, "data": {}, "error": "is from another version (%d, this game reads %d)" % [v, V], "note": "", "tag": "v%d" % v}
	return {"ok": true, "data": data, "error": "", "note": ""}


## 把认不得的存档改名挪开（不复制再删：磁盘满时复制会失败，原档就没了）。回挪到哪儿；挪不动回空串。
static func _move_aside(path: String, tag: String) -> String:
	var keep := "%s.%s.keep" % [path, tag]
	var n := 1
	while FileAccess.file_exists(keep):
		n += 1
		keep = "%s.%s.%d.keep" % [path, tag, n]
	if test_fault == "rename" or DirAccess.rename_absolute(path, keep) != OK:
		return ""
	return keep


## 删掉一个存档连同它的 .bak 和 .tmp（清掉的东西不许从备份里复活）。
## 先删备份再删正式档：删到一半进程没了，剩下的是正式档（最新的那份），不会是从 .bak 里冒出来的旧局（深查 9）。
static func remove_all(path: String) -> void:
	for p: String in [path + ".bak", path + ".tmp", path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
			if test_fault == "kill_mid_remove":
				return


static func save_run(dir: String, state: Dictionary) -> String:
	return write_json(run_path(dir), state)


static func load_run(dir: String) -> Dictionary:
	return read_json(run_path(dir))


static func clear_run(dir: String) -> void:
	var r := read_json(run_path(dir))
	if not (r.data as Dictionary).is_empty():
		write_json(dir.path_join("last_run.json"), r.data)
	remove_all(run_path(dir))


## 一局的必需键和类型（审查外壳 4）：能解析但缺东西的存档放进去会在发行包里直接崩。回空串是合格。
const RUN_ARRAYS := ["shelf", "bag", "planks", "quests", "history"]
const RUN_DICTS := ["now", "tonight", "rng", "meta_delta"]


static func validate_run(s: Dictionary) -> String:
	if not RunFlow.CAN.has(str(s.get("phase", ""))):
		return "unknown screen %s" % s.get("phase", "(none)")
	for k: String in RUN_ARRAYS:
		if not s.get(k) is Array:
			return "missing %s" % k
	for k: String in RUN_DICTS:
		if not s.get(k) is Dictionary:
			return "missing %s" % k
	for k: String in ["seed", "day", "money", "high"]:
		if not (s.get(k) is int or s.get(k) is float):
			return "missing %s" % k
	for key: String in ["shelf", "bag"]:
		for h: Variant in s[key]:
			if not h is Dictionary:
				return "%s has something that isn't an item" % key
			for f: String in ["id", "uid", "tier", "cell"]:
				if not (h as Dictionary).has(f):
					return "an item in %s is missing %s" % [key, f]
	return ""


static func new_meta() -> Dictionary:
	return {"v": V, "content": RunFlow.content_version(), "runs": 0, "past": [], "seen": [], "flags": [],
		"unlocked": ["plain"], "rank_open": 0, "endings": [], "ending5": [], "high3": 0, "reached8": [],
		"held_quests": [], "places": {}, "fam_open_next": [], "later_next": [], "seen_last": {}, "last_shelf": [], "seen_n": {}, "picks": {}, "report": {}, "handle_nights": 0, "last_fams": [], "unlocked_new": [],
		"won_with": [], "handle_best": {}}


static func load_meta(dir: String) -> Dictionary:
	var r := read_json(meta_path(dir))
	if not r["ok"]:
		return {"ok": false, "data": new_meta(), "error": r["error"], "note": ""}
	var m: Dictionary = r["data"] if not (r["data"] as Dictionary).is_empty() else new_meta()
	for k in new_meta():
		if not m.has(k):
			m[k] = new_meta()[k]
	return {"ok": true, "data": m, "error": "", "note": str(r.get("note", ""))}


## 一局完了，把它留下的东西并进跨局存档。返回新的 meta，不改传进来的。
static func merge_meta(meta: Dictionary, state: Dictionary) -> Dictionary:
	var m := meta.duplicate(true)
	var d: Dictionary = state.get("meta_delta", {})
	var end: Dictionary = d.get("end", {}) if d.get("end") is Dictionary else {}
	m["runs"] = int(m["runs"]) + 1
	var last: Dictionary = m.get("seen_last", {})
	var seen_n: Dictionary = m.get("seen_n", {})
	for x in d.get("seen", []):
		if not m["seen"].has(x):
			m["seen"].append(x)
		last[str(x)] = int(m["runs"])  # 这一段最后出现在第几局，选场面时最久没见的先来
		seen_n[str(x)] = int(seen_n.get(str(x), 0)) + 1
	m["seen_last"] = last
	m["seen_n"] = seen_n
	var picks: Dictionary = m.get("picks", {})
	for k in d.get("picks", {}):
		picks[str(k)] = int(d["picks"][k])  # 每段上回选的第几项（契约七第五节）
	m["picks"] = picks
	for x in d.get("flags", []):
		if not m["flags"].has(x):
			m["flags"].append(x)
	if d.get("past") is Dictionary:
		m["past"].append(d["past"])
		while m["past"].size() > int(RunEconomy.e("past_keep")):
			m["past"].pop_front()
	if not end.is_empty():
		m["endings"].append(str(end["kind"]))
		_unlocks(m, end)
	m["held_quests"] = d.get("held_quests", [])
	if d.has("dianzi_last"):
		m["dianzi_last"] = int(d["dianzi_last"])  # 垫子上一局最后报的数，下一局从它往下接
	m["report"] = d.get("report", {}) if d.get("report") is Dictionary else {}
	# 提手撑过几晚：到过结局四（今晚我来）以后，每局打过的晚数都记上（{handle_nights}）
	var before: Array = meta.get("endings", [])  # 这一局走到结局四的那几晚不算，从下一局起
	if before.has("今晚我来"):
		m["handle_nights"] = int(m.get("handle_nights", 0)) + int(d.get("nights", 0))
	m["last_shelf"] = d.get("last_shelf", [])  # 只留上一局的；不是结局一就空
	for p in d.get("places", []):
		var pl: Dictionary = m.get("places", {})
		pl[str(p["where"])] = clampi(int(pl.get(str(p["where"]), 0)) + int(p["d"]), -2, 2)
		m["places"] = pl
	var fo: Array = []
	for f in d.get("fam_open", []):
		for k in int(f["runs"]):
			fo.append(str(f["fam"]))
	m["fam_open_next"] = fo
	m["later_next"] = d.get("later", [])
	m["last_fams"] = d.get("fams", [])
	# 重玩 4：带着赢过第八晚的物品；每种开局打赢过的最高一档。只记，不给奖励
	if not end.is_empty() and bool(end.get("won", false)):
		var won: Array = (m.get("won_with", []) as Array).duplicate()
		for id in d.get("won_shelf", []):
			if not won.has(str(id)):
				won.append(str(id))
		m["won_with"] = won
		var best: Dictionary = (m.get("handle_best", {}) as Dictionary).duplicate()
		var hk := str(end.get("handle", "plain"))
		best[hk] = maxi(int(best.get(hk, -1)), int(end.get("rank", 0)))
		m["handle_best"] = best
	return m


## 解锁用的累计数（重玩 2：从「一局里做成」改成「累计做成」）：合出几件 4 级、装过几个配件、完成几个委托、
## 把几件放进别的物品里、赢下几晚。这一局贡献多少：
static func run_counts(state: Dictionary) -> Dictionary:
	var won := 0
	for h in state.get("history", []):
		if int(h.get("winner", -1)) == 0:
			won += 1
	return {"tier4": int(state.get("tier3_made", 0)), "parts": int(state.get("swaps", 0)), "delivered": int(state.get("delivered", 0)),
		"nests": int(state.get("nests", 0)), "nights_won": won}


## 记录里的累计数。旧记录没有这一项的，能补的补上：拆过几件当装过几个配件；赢过第八晚的局每局至少赢了六晚。
static func tally_of(meta: Dictionary) -> Dictionary:
	var out := {"tier4": 0, "parts": 0, "delivered": 0, "nests": 0, "nights_won": 0}
	if meta.get("tally") is Dictionary:
		for k in out:
			out[k] = int(meta["tally"].get(k, 0))
		return out
	out["parts"] = int(meta.get("scraps", 0))
	for e in meta.get("endings", []):
		if str(e) != "先住下":
			out["nights_won"] += 6
	return out


## 还没解锁的开局各差多少，最近的排前头：[{id, name, have, need, left（还差几的那句）}]。
## state 给了、而且这一局还没并进记录的，把这一局的也算上（结局页当场看）。
static func unlock_rows(meta: Dictionary, state: Dictionary = {}) -> Array:
	var t := tally_of(meta)
	var merged: Array = meta.get("merged", [])
	var runs := int(meta.get("runs", 0))
	if not state.is_empty() and not merged.has("%d-%d" % [int(state.get("seed", 0)), int(state.get("run_no", 0))]):
		var c := run_counts(state)
		for k in t:
			t[k] = int(t[k]) + int(c.get(k, 0))
		runs += 1
	var out: Array = []
	for h in RunSys.handles():
		var need: Variant = h.get("need")
		if (meta.get("unlocked", []) as Array).has(str(h["id"])) or not need is Dictionary:
			continue
		var have := mini(int(t.get(str(need["key"]), 0)), int(need["n"]))
		var left := str(need.get("left", "{n} more to go")).replace("{n}", str(int(need["n"]) - have))
		var row := {"id": str(h["id"]), "name": str(h["name"]), "have": have, "need": int(need["n"]), "left": left,
			"part": float(have) / maxf(1.0, float(need["n"]))}
		# 兜底：打完够多局也开（合成、双配件靠累计太慢时）。写成「还差 1 个配件，或者再打 3 局」
		var cap := int(need.get("or_runs", 0))
		if cap > 0:
			row["runs_left"] = maxi(0, cap - runs)
			row["left"] = "%s, or play %s" % [left, Plural.of(int(row["runs_left"]), "more run")]
			row["part"] = maxf(float(row["part"]), float(mini(runs, cap)) / float(cap))
		out.append(row)
	out.sort_custom(func(a, b): return float(a["part"]) > float(b["part"]))
	return out


## 六种提法的解锁（data/systems/handles.json 的 need）。已经解锁的不收回。
static func _unlocks(m: Dictionary, end: Dictionary) -> void:
	var handle := str(end["handle"])
	if int(end["day"]) >= 8 and not m["reached8"].has(handle):
		m["reached8"].append(handle)
	if int(end["high"]) >= 3:
		m["high3"] = int(m["high3"]) + 1
	var won := bool(end["won"])
	if won:
		m["rank_open"] = maxi(int(m["rank_open"]), int(end["rank"]) + 1)
	if str(end["kind"]) == "平" and not m["ending5"].has(handle):
		m["ending5"].append(handle)
	m["scraps"] = int(m.get("scraps", 0)) + int(end.get("scraps", 0))
	var t := tally_of(m)
	var c: Dictionary = end.get("counts", {}) if end.get("counts") is Dictionary else {}
	for k in t:
		t[k] = int(t[k]) + int(c.get(k, 0))
	m["tally"] = t
	var fresh: Array = []
	for hd in RunSys.handles():
		var id := str(hd["id"])
		var need: Variant = hd.get("need")
		var ok: bool = need is Dictionary and (int(t.get(str(need["key"]), 0)) >= int(need["n"]) \
			or (int(need.get("or_runs", 0)) > 0 and int(m.get("runs", 0)) >= int(need["or_runs"])))
		if id == "ding" and bool(end.get("ransom", false)):
			ok = true
		if ok and not m["unlocked"].has(id):
			m["unlocked"].append(id)
			fresh.append(id)
	m["unlocked_new"] = fresh   # 这一局刚解锁的（结局页写一句）
