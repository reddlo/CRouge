extends SceneTree
## 深查三：外壳和画面的衔接。真开 main.tscn（headless，存档在临时目录），照玩家会按的次序按。
##   godot --headless --path . -s tests/deep/shell_deep.gd [-- --only 名字]
## 有没过的退出码 1。

const HUD := preload("res://src/view/battle/battle_hud.gd")
const TMP_ROOT := "user://dev/tmp/shell-deep/"

var fails: Array[String] = []
var count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := ""
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--only" and i + 1 < args.size():
			only = args[i + 1]
	for name: String in ["wild_outcome_after_pause", "pause_dropped_while_busy", "view_is_own_copy", "settle_twice", "kill_between_meta_and_clear",
			"seen_scenes_survive_boot", "seen_items_book", "unsettled_then_new", "no_growth", "no_preview_while_busy", "kill_mid_clear", "stale_confirm_buttons"]:
		if only != "" and only != name:
			continue
		var before := fails.size()
		await call(name)
		print("%s %s" % ["过" if fails.size() == before else "没过", name])
	_wipe(ProjectSettings.globalize_path(TMP_ROOT))
	for f: String in fails:
		print("失败：", f)
	print("外壳深查 %d 条，失败 %d 条" % [count, fails.size()])
	quit(1 if not fails.is_empty() else 0)


func ok(cond: bool, what: String) -> void:
	count += 1
	if not cond:
		fails.append(what)


func temp_dir(tag: String) -> String:
	var d := TMP_ROOT.path_join("%s-%d" % [tag, Time.get_ticks_usec()]) + "/"
	DirAccess.make_dir_recursive_absolute(d)
	return d


static func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	for sub: String in dir.get_directories():
		_wipe(path.path_join(sub))
	DirAccess.remove_absolute(path)


func _main(tag: String, dir: String = "") -> Node:
	var m: Node = load("res://src/shell/main.tscn").instantiate()
	root.add_child(m)
	m.args["data"] = dir if dir != "" else temp_dir(tag)
	m.args["no-first"] = true
	m.args["windowed"] = true
	for i: int in 3:
		await process_frame
	return m


func _done(m: Node) -> void:
	if m.lock != null:
		m.lock.release()
	m.queue_free()
	await process_frame


func _settle(m: Node, frames: int = 120) -> void:
	for i: int in frames:
		await process_frame
		if not m.busy():
			break
	await process_frame


## 一局停在野外战斗的结果那一步（赢了，等着点「继续」）。
func _wild_result(seed: int = 5) -> Dictionary:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/battles/day3-1.json"))
	var s := RunFlow.new_run(seed, "plain", 0, {})
	s["phase"] = "result"
	s["now"] = {"me": rec.me, "foe": rec.foe, "opts": {"line": int(rec.line), "nails": int(rec.nails)}, "kind": "wild", "foe_name": "x",
		"loot": {"id": "gundan", "tier": 0}, "money": 2, "after": [],
		"sum": {"winner": 0, "reason": "数满", "ticks": 100, "words": [], "timeline": [], "turns": [], "shares": []}}
	return s


func _press(bv: Control, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at + bv._stage.position
	bv._gui_input(e)


func _key(bv: Control, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	bv._unhandled_key_input(e)


## 路边战斗打完，结果亮着的时候按 Esc 开暂停单再回来：「继续」还得点得动。
func wild_outcome_after_pause() -> void:
	var m := await _main("wildpause")
	m.state = _wild_result()
	m.refresh()
	var bv: Control = m.stage.page()
	ok(bv.has_method("show_outcome") and bv.outcome_shown(), "结果亮出来了")
	_key(bv, KEY_ESCAPE)
	ok(not m.overlays.is_empty() and str(m.overlays.back()) == "pause", "Esc 开了暂停单")
	m.on_action({"do": "resume"})
	ok(m.overlays.is_empty() and m.stage.page() == bv, "回到结果那一页")
	await create_timer(0.75).timeout
	_press(bv, HUD.OUTCOME_GO.get_center())
	await _settle(m)
	ok(str(m.state.get("phase", "")) != "result", "从暂停单回来以后点「继续」能往下走（现在停在 %s）" % m.state.get("phase", ""))
	await _done(m)


## 上一下还在算的那一帧里按了 Esc：外壳没收这一下，战斗画面不能自己当成「被盖住了」从此不理人。
func pause_dropped_while_busy() -> void:
	var m := await _main("pausedrop")
	var s := _wild_result()
	s["phase"] = "battle"
	m.state = s
	m.refresh()
	var bv: Control = m.stage.page()
	bv.seek_seconds(float(bv.replay.score.duration))
	m.on_action({"do": "next"})          # 打完自己往下走的那一下
	ok(m.busy(), "这一下在后台算")
	_key(bv, KEY_ESCAPE)                  # 同一帧里又按了 Esc
	await _settle(m)
	ok(str(m.state.get("phase", "")) == "result" and m.overlays.is_empty(), "到了结果那一步，暂停单没开")
	await create_timer(0.75).timeout
	_press(bv, HUD.OUTCOME_GO.get_center())
	await _settle(m)
	ok(str(m.state.get("phase", "")) != "result", "结果页的「继续」点得动（现在停在 %s）" % m.state.get("phase", ""))
	await _done(m)


## 画面数据是自己的一份：界面怎么改它，存档里的那份都不动（第一、二局还会把缺陷藏掉）。
func view_is_own_copy() -> void:
	var s := _wild_result()
	s["phase"] = "battle"
	s["now"]["me_cards"] = [RunCards.card({"uid": 0, "id": "gundan", "tier": 0, "cell": 1})]
	s["now"]["foe_cards"] = []
	for it in RunData.items().values():
		if int(str(it.get("flaw", "0"))) > 0:
			s["now"]["foe_cards"].append(RunCards.card({"uid": 0, "id": it["id"], "tier": 0, "cell": 1}))
			break
	ok(not s["now"]["foe_cards"].is_empty() and s["now"]["foe_cards"][0]["flaw"] != null, "找了一件带缺陷的当对手")
	var before := JSON.stringify(s)
	var v := RunFlow.view(s)
	ok(JSON.stringify(s) == before, "看一眼画面，状态一个字没变")
	v["body"]["me"]["items"].clear()
	v["body"]["foe_cards"][0]["name"] = "改过"
	v["shelf"]["items"].clear()
	ok(JSON.stringify(s) == before, "界面改画面数据，改不到状态上")


## 一局打完并进记录以后，同一局再并一次（上次删存档前被关掉）：局数、往局、解锁都只算一次。
func settle_twice() -> void:
	var m := await _main("settle2")
	var s := _finished_run(77)
	m.state = s.duplicate(true)
	m._settle_run()
	var runs := int(m.meta.get("runs", 0))
	var past: int = (m.meta.get("past", []) as Array).size()
	m.state = s.duplicate(true)
	m._settle_run()
	ok(int(m.meta.get("runs", 0)) == runs and (m.meta.get("past", []) as Array).size() == past, "同一局并两次：局数 %d → %d" % [runs, int(m.meta.get("runs", 0))])
	m.state = {}
	await _done(m)


## 记录存好了、这一局的存档还没删，进程就没了：下次开机不能再并一次，也不能把打完的局当成没打完的。
func kill_between_meta_and_clear() -> void:
	var dir := temp_dir("killend")
	var m := await _main("killend", dir)
	var s := _finished_run(91)
	m.state = s.duplicate(true)
	# 照 _settle_run 走到存好记录为止，不删这一局
	var m2: Dictionary = RunSave.merge_meta(m.meta, s)
	m2["merged"] = ["%d-%d" % [int(s["seed"]), int(s["run_no"])]]
	ok(m.store.save_meta(m2), "记录存上了")
	m.store.save_run(s)
	m.state = {}
	await _done(m)
	var again := await _main("killend2", dir)
	ok(int(again.meta.get("runs", 0)) == int(m2["runs"]), "重开以后局数还是 %d（现在 %d）" % [int(m2["runs"]), int(again.meta.get("runs", 0))])
	ok(not again.store.has_run(), "打完的那一局已经收掉，标题上没有「继续」")
	await _done(again)


## 一局真打到头的状态：拿自动玩家打，打到结局那页走完。
func _finished_run(seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var s := RunFlow.new_run(seed, "plain", 0, {})
	for n in 700:
		var v := RunFlow.view(s)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		var a := BotBrain.decide("random", v, rng)
		var r := RunFlow.act(s, a)
		if not r["ok"]:
			r = RunFlow.act(s, BotBrain.fallback(v))
		s = r["state"]
	return s


## 跨局记录里的「见过」记的是见过哪些场面（一局骨架写的）。重开游戏读记录时不能把它们当成不认识的物品剔掉：
## 一辈子只出一次的场面会再出来，「又见面了」的说法也永远轮不到。
func seen_scenes_survive_boot() -> void:
	var Store: Script = load("res://src/shell/store.gd")
	var once := ""
	for sc in RunData.get_all()["scenes"]:
		if str(sc.get("kind", "")) == "once_ever":
			once = str(sc["id"])
			break
	ok(once != "", "数据里有一辈子只出一次的场面")
	# 真打一局，并进记录，存盘
	var s := _finished_run(33)
	s["meta_delta"]["seen"].append(once)
	var meta := RunSave.merge_meta(RunSave.new_meta(), s)
	var n := (meta["seen"] as Array).size()
	ok(n > 1, "这一局见过 %d 段场面" % n)
	var dir := temp_dir("seenboot")
	RunSave.write_json(RunSave.meta_path(dir), meta)
	var back: Dictionary = Store.new(dir).load_meta()
	ok((back["seen"] as Array).size() == n, "重开以后见过的场面还是 %d 段（现在 %d）" % [n, (back["seen"] as Array).size()])
	var next := RunFlow.new_run(34, "plain", 0, back)
	ok((next["seen_ever"] as Array).has(once), "下一局知道「%s」以前出过" % once)
	for sc in RunData.get_all()["scenes"]:
		if str(sc["id"]) == once:
			ok(not RunScenesData._ok(next, sc), "一辈子只出一次的场面，重开以后不再出")


## 图鉴「物品」那一页和结局页的「物品见过几件」：数的得是物品，不是场面。
func seen_items_book() -> void:
	var m := await _main("seenitems")
	m.new_run()
	await _settle(m)
	var book: Dictionary = m.Views.seen(m)
	var ids: Array = (book["items"] as Array).map(func(c: Dictionary) -> String: return str(c["id"]))
	ok(ids.has("gundan"), "开局架上那只木蛋进了图鉴（现在图鉴里有 %s）" % [ids])
	# 一局里见过的场面不算物品
	m.state["seen"].append("某一段场面")
	m.meta["seen"] = ["另一段场面"]
	ok(m.seen_items() == ids.size(), "结局页数的是见过的物品 %d 件（现在数出 %d）" % [ids.size(), m.seen_items()])
	# 存盘重开还在
	var dir: String = m.store.dir
	m.state = {}
	await _done(m)
	var again := await _main("seenitems2", dir)
	var ids2: Array = (again.Views.seen(again)["items"] as Array).map(func(c: Dictionary) -> String: return str(c["id"]))
	ok(ids2.has("gundan"), "重开以后图鉴里还有木蛋")
	await _done(again)


## 打完一局，记录没存上（磁盘满、文件被占），玩家没重开游戏，直接点「新游戏」：
## 那一局得先补并进记录，不能问「还有一局没有完成」再把它当弃掉的局收走——那样这一局的解锁全没了。
func unsettled_then_new() -> void:
	var m := await _main("unsettled")
	var s := _finished_run(55)
	m.state = s.duplicate(true)
	m.store.save_run(s)
	var runs := int(m.meta.get("runs", 0))
	RunSave.test_fault = "store"
	m._settle_run()
	RunSave.test_fault = ""
	m.store.take_errors()
	ok(int(m.meta.get("runs", 0)) == runs and m.store.has_run(), "记录没存上，打完的局留在盘上")
	m.to_title()
	m.on_action({"do": "new"})
	ok(not m.dialog.is_open(), "点新游戏不该问「还有一局没有完成」")
	if m.dialog.is_open():
		m.dialog._pick(1)
	ok(int(m.meta.get("runs", 0)) == runs + 1, "那一局补并进了记录（局数 %d → %d）" % [runs, int(m.meta.get("runs", 0))])
	await _settle(m)  # 新开一局在后台算（外壳线 12-27），等它算完再看
	ok(not m.state.is_empty() and str(m.state.get("phase", "")) != "end", "新的一局开起来了")
	ok(not Array(DirAccess.get_files_at(m.store.dir)).any(func(n: String) -> bool: return n.begins_with("abandoned-")), "打完的局没被当成弃掉的局另存")
	m.state = {}
	await _done(m)


## 一场接一场地打、一页接一页地翻：节点数、没人要的节点、对象数不许一直涨（内存一直涨的根）。
func no_growth() -> void:
	var m := await _main("growth")
	var names := ["day3-1", "day8-1"]
	var recs: Array = []
	for n: String in names:
		recs.append(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/battles/%s.json" % n)))
	var day := RunFlow.new_run(5, "plain", 0, {})
	var marks: Array = []
	for k in 60:
		var rec: Dictionary = recs[k % 2]
		var s := RunFlow.new_run(5 + k, "plain", 0, {})
		s["phase"] = "battle"
		s["now"] = {"me": rec.me, "foe": rec.foe, "opts": {"line": int(rec.line), "nails": int(rec.nails)}, "kind": "night", "foe_name": "x"}
		m.state = s
		m.refresh()
		var bv: Control = m.stage.page()
		bv.seek_seconds(float(bv.replay.score.duration) * 0.5)
		await process_frame
		bv.seek_seconds(float(bv.replay.score.duration))
		m.on_action({"do": "pause"})
		m.on_action({"do": "resume"})
		# 中间夹一页白天的画面，再回来
		m.state = RunFlow.new_run(100 + k, "plain", 0, {})
		m.refresh()
		await process_frame
		await process_frame
		if k == 9 or k == 59:
			marks.append([int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))])
	print("第 10 场后 %s，第 60 场后 %s（节点、没人要的节点、对象、资源）" % [marks[0], marks[1]])
	ok(marks[1][0] - marks[0][0] <= 5, "50 场下来节点多了 %d 个" % (marks[1][0] - marks[0][0]))
	ok(marks[1][1] - marks[0][1] <= 0, "50 场下来没人要的节点多了 %d 个" % (marks[1][1] - marks[0][1]))
	ok(marks[1][2] - marks[0][2] <= 200, "50 场下来对象多了 %d 个" % (marks[1][2] - marks[0][2]))
	m.state = {}
	await _done(m)


## 上一下还在后台线程里算的时候，主线程不许同时算预览：两边会同时写物品表和卡面的缓存。
func no_preview_while_busy() -> void:
	var m := await _main("previewbusy")
	m.new_run()
	await _settle(m)
	var uid := int(m.state["shelf"][0]["uid"])
	var ask: Callable = m.shown["preview"]
	var idle: Dictionary = ask.call({"do": "bag", "uid": uid})
	ok(bool(idle["ok"]), "闲着的时候预览算得出")
	RunLive.built = 0
	RunLive.hits = 0
	m.worker.start("slow", func() -> Dictionary:
		OS.delay_msec(300)
		return {})
	var busy: Dictionary = ask.call({"do": "move", "uid": uid, "cell": 2})
	ok(not bool(busy["ok"]) and RunLive.built + RunLive.hits == 0, "后台在算的时候不算预览（回：%s）" % busy.get("error", ""))
	await _settle(m)
	m.state = {}
	await _done(m)


## 一局打完、记录并好了，正在删这一局的存档时进程没了（只删掉了头一个文件）：
## 重开以后不能从备份里冒出一局「还没打完」的旧进度来。
func kill_mid_clear() -> void:
	var dir := temp_dir("killclear")
	var m := await _main("killclear", dir)
	var s := _finished_run(123)
	var early := RunFlow.new_run(123, "plain", 0, {})
	m.store.save_run(early)          # 先存过早先的一步（它会变成 .bak）
	var last := s.duplicate(true)
	last["now"]["done"] = false
	m.store.save_run(last)           # 打完前的最后一步
	m.state = s.duplicate(true)
	RunSave.test_fault = "kill_mid_remove"
	m._settle_run()
	RunSave.test_fault = ""
	var runs := int(m.meta.get("runs", 0))
	m.state = {}
	await _done(m)
	var again := await _main("killclear2", dir)
	var peek: Dictionary = RunSave.read_json(RunSave.run_path(dir)).data
	ok(peek.is_empty() or str(peek.get("phase", "")) == "end", "重开以后盘上不是早先那一步的旧局（现在是 %s 第 %d 天）" % [peek.get("phase", "没有"), int(peek.get("day", 0))])
	ok(int(again.meta.get("runs", 0)) == runs, "局数没多算")
	await _done(again)


## 热区是上一帧画的。同一帧里先取消了合成确认、又点到确认钮；图鉴里先换了分页、又点到旧分类：都不许报脚本错。
func stale_confirm_buttons() -> void:
	var guard: Object = preload("res://tests/run/err_guard.gd").new()
	OS.add_logger(guard)
	var m := await _main("stale")
	m.new_run()
	await _settle(m)
	var page: Control = m.stage.page()
	for id: String in ["merge", "nest", "exchange"]:
		page.activate({"id": id, "action": {}, "card": {}, "why": "", "lift": false})
	m.on_action({"do": "pause"})
	m.on_action({"do": "seen"})
	await process_frame
	var book: Control = m.stage.page()
	book.select_tab(4)
	book.activate({"id": "family7", "action": {}, "card": {}, "why": "", "lift": false})
	book.select_tab(0)
	book.activate({"id": "family7", "action": {}, "card": {}, "why": "", "lift": false})
	OS.remove_logger(guard)
	ok(guard.hits.is_empty(), "点到过时的按钮报了脚本错：%s" % [guard.hits.slice(0, 2)])
	m.state = {}
	await _done(m)
