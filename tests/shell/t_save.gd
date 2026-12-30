extends RefCounted
## 存档的硬毛病（审查 2026-12-26 外壳与存档 1、2、4、3、5、7）。由 run.gd 调用。

var t: Object  # run.gd，有 ok(cond, what) 和 temp_dir(tag)


func _init(runner: Object) -> void:
	t = runner


func all() -> void:
	write_fail_keeps_old()
	bak_fallback()
	move_fail_keeps_original()
	version_single_keep()
	clear_removes_bak()
	validate_rejects_missing()
	old_build_run_rejected()
	meta_past_migrated()
	renamed_items_show_new_names()
	new_save_reads_back_same()
	old_text_only_touches_old_saves()


## 新版存、新版读：逐字段一样。走到的每一页（清早那屏、路口、店、事件、战斗、小结……）都真存真读一次。
## who、fam、kind 这些编号本来就是中文，读档的旧档改写不许碰新版存的档。
func new_save_reads_back_same() -> void:
	var Store: Script = load("res://src/shell/store.gd")
	var bad: Array = []
	var pages := {}
	var mornings := 0
	for seed in [1, 3]:
		var s := RunFlow.new_run(seed, "plain", 0, {})
		var st: Object = Store.new(t.temp_dir("same%d" % seed))
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		for step in 400:
			var want := _disk_text(s)
			st.save_run(s)
			var got: Dictionary = st.load_run()
			pages[str(s["phase"])] = true
			if s.get("morning") is Dictionary:
				mornings += 1
			if JSON.stringify(got) != want:
				bad.append("种子 %d 第 %d 天 %s" % [seed, int(s["day"]), s["phase"]])
				break
			if str(s["phase"]) == "end":
				break
			var v := RunFlow.view(s)
			var r := RunFlow.act(s, BotBrain.decide("greedy", v, rng))
			if not r["ok"]:
				r = RunFlow.act(s, BotBrain.fallback(v))
			if not r["ok"]:
				break
			s = r["state"]
	t.ok(bad.is_empty(), "新版存新版读逐字段一样：%s" % str(bad))
	t.ok(mornings > 0 and pages.has("battle") and pages.has("night") and pages.has("shop"), "清早、战斗、小结、店都走到了 %s" % str(pages.keys()))


## 和真存盘一样：写成字再读回来。
static func _disk_text(s: Dictionary) -> String:
	var j := JSON.new()
	j.parse(JSON.stringify(s, " ", false))
	return JSON.stringify(RunData._ints(j.data))


## 旧版（content 没有语言标记）才改写显示字段；编号字段留着中文。
func old_text_only_touches_old_saves() -> void:
	var s := RunFlow.new_run(9, "plain", 0, {})
	s["morning"] = {"title": "Morning of day 4", "items": [{"what": "plank", "who": "一堆", "fam": "捞", "line": "Pick a plank."}]}
	s["news"] = [{"who": "浅浅", "text": "这一步去不成", "kind": "later"}]
	var kept := s.duplicate(true)
	RunOldText.run(s)
	t.ok(JSON.stringify(s) == JSON.stringify(kept), "新版的档一个字不动")
	# 英文版早几版存的整句：照现在的句式改过来，标色跟着挪，再读一遍不再变
	s["tonight"] = {"name": "响得很", "trick": "When you get heavier, its Old Vine pushes your heaviest pile in."}
	s["now"] = {"options": [{"line": "Has more Big Hits items today."}], "me_cards": [{"says": [{"text": "Every 2s: push 26 of their heaviest pile in (even past the center) and drop it all as a block.", "marks": []}]}]}
	RunOldText.run(s)
	t.ok(s["tonight"]["trick"] == "When you get heavier, its Old Vine pushes in your heaviest pile.", "旧英文的招：%s" % s["tonight"]["trick"])
	t.ok(s["now"]["options"][0]["line"] == "Has more Saving Up items today.", "旧英文的类别名")
	var said: Dictionary = s["now"]["me_cards"][0]["says"][0]
	t.ok(said["text"] == "Every 2s: push in 26 of their heaviest pile (even past the center) and drop all saved weight as a block." \
		and not said["marks"].is_empty(), "旧英文的卡面和标色：%s" % str(said))
	var again := s.duplicate(true)
	RunOldText.run(again)
	t.ok(JSON.stringify(again) == JSON.stringify(s), "改过一遍再读不再变")
	s["tonight"] = kept["tonight"].duplicate(true)
	s["now"] = kept["now"].duplicate(true)
	s["content"] = "0.2.0+324"
	RunOldText.run(s)
	t.ok(s["news"].is_empty(), "旧版的整句中文去掉")
	t.ok(JSON.stringify(s["morning"]) == JSON.stringify(kept["morning"]), "编号字段里的中文不算句子：%s" % str(s["morning"]))
	t.ok(str(s["content"]).ends_with(RunFlow.LANG_MARK), "改过的记上标记")


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## 第 1 条：写失败时不许动正式档和 .bak，要回一句人话。
func write_fail_keeps_old() -> void:
	var dir: String = t.temp_dir("wfail")
	var path := dir.path_join("meta.json")
	RunSave.write_json(path, {"v": 1, "runs": 5})
	RunSave.write_json(path, {"v": 1, "runs": 6})
	RunSave.test_fault = "store"
	var err := RunSave.write_json(path, {"v": 1, "runs": 7})
	RunSave.test_fault = ""
	t.ok(err != "", "写不进去要报错")
	t.ok(int(RunSave.read_json(path).data.get("runs", 0)) == 6, "写失败后正式档还是上一份好的")
	t.ok(int(JSON.parse_string(FileAccess.get_file_as_string(path + ".bak")).get("runs", 0)) == 5, "写失败不动 .bak")
	t.ok(not FileAccess.file_exists(path + ".tmp"), "写失败的临时文件删掉")


## 第 2 条：正式档没了或坏了，先试 .tmp 再试 .bak，用上了要说。
func bak_fallback() -> void:
	var dir: String = t.temp_dir("bak")
	var path := dir.path_join("meta.json")
	RunSave.write_json(path, {"v": 1, "runs": 12})
	RunSave.write_json(path, {"v": 1, "runs": 13})
	DirAccess.remove_absolute(path)
	var r := RunSave.read_json(path)
	t.ok(int(r.data.get("runs", 0)) == 12 and r.ok, "正式档丢了读 .bak")
	t.ok(str(r.get("note", "")) != "", "读了上一版要告诉玩家")
	_write(path, "{坏了")
	var r2 := RunSave.read_json(path)
	t.ok(int(r2.data.get("runs", 0)) == 12, "正式档坏了也退回 .bak")
	var r3 := RunSave.read_json(path)
	t.ok(int(r3.data.get("runs", 0)) == 12, "坏档挪走以后再读不会每次多一份备份")
	var keeps := Array(DirAccess.get_files_at(dir)).filter(func(n: String) -> bool: return n.contains("broken"))
	t.ok(keeps.size() == 1, "坏档只另存一份")


## 统筹补：坏档挪不走（磁盘满）时原档原地留着，不删。
func move_fail_keeps_original() -> void:
	var dir: String = t.temp_dir("mvfail")
	var path := dir.path_join("meta.json")
	_write(path, "{坏了")
	RunSave.test_fault = "rename"
	var r := RunSave.read_json(path)
	RunSave.test_fault = ""
	t.ok(not r.ok and str(r.error).contains("left alone"), "挪不走要说清楚")
	t.ok(FileAccess.file_exists(path), "挪不走时原档还在")


## 统筹补：版本认不得的存档只留一份另存，不再一份 .v99 一份 .broken。
func version_single_keep() -> void:
	var dir: String = t.temp_dir("ver")
	var path := dir.path_join("meta.json")
	_write(path, JSON.stringify({"v": 99, "runs": 3}))
	RunSave.read_json(path)
	RunSave.read_json(path)
	var keeps := Array(DirAccess.get_files_at(dir)).filter(func(n: String) -> bool: return n.ends_with(".keep"))
	t.ok(keeps.size() == 1 and str(keeps[0]).contains(".v99."), "认不得的版本只另存一份（%s）" % [keeps])


## 第 2 条的配套：清掉一局、清掉存档时 .bak 和 .tmp 一起走，否则会复活。
func clear_removes_bak() -> void:
	var dir: String = t.temp_dir("clr")
	RunSave.save_run(dir, {"v": 1, "phase": "map"})
	RunSave.save_run(dir, {"v": 1, "phase": "shop"})
	RunSave.clear_run(dir)
	t.ok(not FileAccess.file_exists(RunSave.run_path(dir) + ".bak"), "一局清掉后 .bak 也不在")
	t.ok(RunSave.read_json(RunSave.run_path(dir)).data.is_empty(), "清掉的一局不会从 .bak 回来")


## 第 4 条：能解析但缺字段的存档要拒收，不能放进去崩。
func validate_rejects_missing() -> void:
	var good := RunFlow.new_run(3, "plain", 0, {})
	t.ok(RunSave.validate_run(good) == "", "刚开的一局能过校验")
	for k: String in ["now", "tonight", "shelf", "phase"]:
		var bad := good.duplicate(true)
		bad.erase(k)
		t.ok(RunSave.validate_run(bad) != "", "少了 %s 要拒收" % k)
	var bad2 := good.duplicate(true)
	bad2["shelf"] = [{"id": "gundan"}]
	t.ok(RunSave.validate_run(bad2) != "", "物品缺 uid/tier/cell 要拒收")


## 第 3 条（统筹定）：day1、day1b 的局不接着打；跨局记录留着，那一局另存，标题上说一句。
func old_build_run_rejected() -> void:
	var Store: Script = load("res://src/shell/store.gd")
	var files := DirAccess.get_files_at("res://tests/shell/old_saves/")
	t.ok(files.size() >= 14, "两个旧包的真存档样例都在（%d 份）" % files.size())
	for f: String in files:
		if not f.ends_with(".json"):
			continue
		var dir: String = t.temp_dir("old")
		DirAccess.copy_absolute("res://tests/shell/old_saves/" + f, RunSave.run_path(dir))
		var s: Object = Store.new(dir)
		var state: Dictionary = s.load_run()
		var said: Array = s.take_errors()
		t.ok(state.is_empty(), "%s：旧包的局不接" % f)
		t.ok(said.size() == 1 and str(said[0]).contains("older version"), "%s：标题上说清楚" % f)
		t.ok(not s.has_run(), "%s：收起来以后标题上「接着压」不亮" % f)
		t.ok(Array(DirAccess.get_files_at(dir)).any(func(n: String) -> bool: return n.contains("old-build")), "%s：那一局另存了" % f)


## 第 5 条：跨局记录里往局阵容带着改名或删掉的物品，要换掉或剔掉。
func meta_past_migrated() -> void:
	var Store: Script = load("res://src/shell/store.gd")
	var dir: String = t.temp_dir("past")
	var meta := RunSave.new_meta()
	meta["past"] = [{"run": 1, "by_day": {"3": {"items": [{"id": "shalou", "tier": 0, "cell": 1}, {"id": "gundan", "tier": 0, "cell": 2}]}}}]
	meta["seen"] = ["shalou", "gundan"]
	RunSave.write_json(RunSave.meta_path(dir), meta)
	var m: Dictionary = Store.new(dir).load_meta()
	var items: Array = m.past[0].by_day["3"].items
	t.ok(items.size() == 1 and items[0].id == "gundan", "往局阵容里删掉的物品剔掉")
	t.ok(not (m.seen as Array).has("shalou"), "见过的里删掉的物品剔掉")


## 12-27 为了图分得开换家什：只改名字、实物、闲话，编号不动。存档和跨局记录里只有编号，读回来以后卡上、图鉴、往局阵容都是新名字。
func renamed_items_show_new_names() -> void:
	var Store: Script = load("res://src/shell/store.gd")
	var want := {"doudi": "Fishing Rod", "douyanban": "Fence", "tiaoshuitong": "Tall Glass", "shiziweng": "Hourglass", "huojie": "Anchor",
		"yaoche": "Cradle", "nimuzi": "Stamp", "mendun": "Lighthouse", "hulupiao": "Easel", "jiedou": "Water Tap",   # 第二份改名（renames2.md）
		"diaolan": "Hot Air Balloon", "wagou": "Drain Pipe", "menkan": "Mouse Trap", "xiantuan": "Ball of Yarn", "taigang": "Spring", "menban": "Big Door",
		"kongtanzi": "Bubble Wand", "wudigang": "Catapult", "migang": "Ice House"}   # 第四份   # 追加四件、第三份
	var dir: String = t.temp_dir("renamed")
	var state := RunFlow.new_run(5, "plain", 0, {})
	var uid := 900
	for id: String in want:
		state["bag"].append({"uid": uid, "id": id, "tier": 0, "cell": 0})
		uid += 1
	var s: Object = Store.new(dir)
	t.ok(s.save_run(state), "改名的几件存得下")
	var back: Dictionary = Store.new(dir).load_run()
	for h: Dictionary in back.get("bag", []):
		if want.has(str(h["id"])):
			t.ok(RunCards.card(h).get("name", "") == want[h["id"]], "读档以后 %s 叫「%s」：%s" % [h["id"], want[h["id"]], RunCards.card(h).get("name", "")])
	var meta := RunSave.new_meta()
	meta["past"] = [{"run": 1, "by_day": {"3": {"items": [{"id": "doudi", "tier": 0, "cell": 1}, {"id": "yaoche", "tier": 0, "cell": 2}]}}}]
	meta["seen"] = ["douyanban", "tiaoshuitong", "mendun"]
	RunSave.write_json(RunSave.meta_path(dir), meta)
	var m: Dictionary = Store.new(dir).load_meta()
	var past: Array = m.past[0].by_day["3"].items
	t.ok(past.size() == 2 and RunCards.card(past[0]).get("name", "") == "Fishing Rod", "往局阵容里的装球袋读回来叫鱼竿")
	t.ok(past.size() == 2 and RunCards.card(past[1]).get("name", "") == "Cradle", "往局阵容里的摇车读回来叫摇篮，不当成旧包删掉的那只摇篮")
	t.ok((m.seen as Array).has("mendun") and RunData.item("mendun").get("name", "") == "Lighthouse", "图鉴里见过的门墩读回来叫灯塔")
	t.ok((m.seen as Array).has("douyanban") and RunData.item("douyanban").get("name", "") == "Fence", "图鉴里见过的斗边板读回来叫栅栏")
