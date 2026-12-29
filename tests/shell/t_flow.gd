extends RefCounted
## 主入口的流程（审查外壳 0、6、7、8、9）：真开一个 main.tscn，存档放临时目录。

var t: Object
var tree: SceneTree


func _init(runner: Object) -> void:
	t = runner
	tree = runner as SceneTree


func all() -> void:
	await refuse_bad_state()
	await confirm_new()
	await meta_fail_keeps_run()
	await second_instance()
	await pause_resume_battle()
	await new_battle_first_frame()
	await speed_remembered()
	await no_after_page()
	await seed_per_run()
	await editor_never_touches_player_dir()
	sound_glue()


func _main(tag: String) -> Node:
	var m: Node = load("res://src/shell/main.tscn").instantiate()
	tree.root.add_child(m)
	m.args["data"] = t.temp_dir(tag)
	m.args["no-first"] = true
	m.args["windowed"] = true
	for i: int in 3:
		await tree.process_frame
	return m


func _done(m: Node) -> void:
	if m.lock != null:
		m.lock.release()
	m.queue_free()
	await tree.process_frame


## 第 0 条：动作算出来的状态缺东西时，不换上、不存盘、弹出错面板。
func refuse_bad_state() -> void:
	var m := await _main("refuse")
	m.new_run()
	var before: Dictionary = m.state
	var on_disk := str(RunSave.read_json(RunSave.run_path(m.store.dir)).data.get("phase", ""))
	m._pending = {"do": "choose", "i": 0}
	m._on_done("act", {"ok": true, "state": {"v": 1, "phase": "map"}, "events": []})
	t.ok(m.state == before, "坏状态不换上")
	t.ok(str(RunSave.read_json(RunSave.run_path(m.store.dir)).data.get("phase", "")) == on_disk, "坏状态不存盘")
	t.ok(m.crash.visible, "坏状态弹出错面板")
	await _done(m)


## 12-27 事故后补：编辑器引擎下不带 --data 启动、开新局、存盘、写错误日志，user://heavyend/ 下的文件一个都不动。
func editor_never_touches_player_dir() -> void:
	t.ok(OS.has_feature("editor"), "测试是用编辑器引擎跑的")
	t.ok(RunSave.home() == "user://dev/", "编辑器引擎的用户目录是 user://dev/")
	var before := _stamps("user://heavyend/")
	var m: Node = load("res://src/shell/main.tscn").instantiate()
	m.args = {"no-first": true, "windowed": true}   # 故意不给 data
	tree.root.add_child(m)
	m.args.erase("data")
	for i: int in 3:
		await tree.process_frame
	t.ok(str(m.store.dir).begins_with("user://dev/"), "没带 --data 时存档在 user://dev/ 下：%s" % m.store.dir)
	m.new_run()
	m.store.save_settings(m.prefs)
	var report: String = m.guard.write_report([{"text":"测试：编辑器引擎的日志","stack":""}] as Array[Dictionary],{})
	t.ok(report.begins_with(ProjectSettings.globalize_path(str(m.store.dir).path_join("logs/"))), "错误日志写在存档目录的 logs/ 下：%s" % report)
	if report != "":
		DirAccess.remove_absolute(report)
	await _done(m)
	# 带 --data 的：崩溃日志写进那个目录的 logs/
	var m2 := await _main("logs")
	var report2: String = m2.guard.write_report([{"text":"测试：带 --data 的日志","stack":""}] as Array[Dictionary],{})
	t.ok(report2.begins_with(ProjectSettings.globalize_path(str(m2.args["data"]).path_join("logs/"))), "带 --data 时日志没跟存档走：%s" % report2)
	await _done(m2)
	t.ok(_stamps("user://heavyend/") == before, "user://heavyend/ 下的文件有变动")


static func _stamps(root: String) -> Dictionary:
	var out := {}
	var dir := DirAccess.open(root)
	if dir == null:
		return out
	for f: String in dir.get_files():
		out[root.path_join(f)] = FileAccess.get_modified_time(root.path_join(f))
	for sub: String in dir.get_directories():
		out.merge(_stamps(root.path_join(sub)))
	return out


## 17 后补：--seed 只定第一局，之后每局加上打完的局数，第二局不跟第一局一样。
func seed_per_run() -> void:
	var m := await _main("seed")
	m.args["seed"] = 77
	m.meta["runs"] = 0
	m.new_run()
	await _idle(m)
	var first := int(m.state.seed)
	m.meta["runs"] = 1
	m.new_run()
	await _idle(m)
	t.ok(first == 77, "第一局用 --seed")
	t.ok(int(m.state.seed) != first, "第二局的种子跟第一局不同")
	await _done(m)


## 开局、继续在后台线程算（换页不卡），等它算完。
func _idle(m: Node) -> void:
	var guard := 0
	while m.busy() and guard < 600:
		await tree.process_frame
		guard += 1
	await tree.process_frame


## 第 6 条：有局在打时点「新的一局」先问；选「收起它」才开新的，旧的另存。
func confirm_new() -> void:
	var m := await _main("new")
	m.new_run()
	await _idle(m)
	m.state = {}
	m.on_action({"do": "new"})
	t.ok(m.dialog.is_open(), "有局时点新的一局要问")
	t.ok(m.state.is_empty(), "问的时候不开新局")
	m.dialog._pick(1)
	await _idle(m)
	t.ok(not m.state.is_empty(), "选「开始新游戏」才开")
	var files := Array(DirAccess.get_files_at(m.store.dir))
	t.ok(files.any(func(n: String) -> bool: return n.begins_with("abandoned-")), "旧的那局另存了")
	await _done(m)


## 第 7 条：记录没存成就不删打完的局，下次开机补并一次，不并两遍。
func meta_fail_keeps_run() -> void:
	var m := await _main("settle")
	var s := RunFlow.new_run(9, "plain", 0, {})
	s["phase"] = "end"
	s["now"] = {"done": true, "ending": "", "won": false}
	m.state = s
	var runs := int(m.meta.get("runs", 0))
	m.store.save_run(s)  # 打完那一下之前，每一步都存过
	RunSave.test_fault = "store"
	m._settle_run()
	RunSave.test_fault = ""
	t.ok(FileAccess.file_exists(RunSave.run_path(m.store.dir)), "记录没存成，打完的局留在盘上")
	t.ok(int(m.meta.get("runs", 0)) == runs, "记录没存成，内存里也不算多一局")
	m._settle_pending()
	t.ok(int(m.store.load_meta().get("runs", 0)) == runs + 1, "下次开机补并")
	t.ok(not m.store.has_run(), "补并以后打完的局清掉")
	m.state = s
	m._settle_run()
	t.ok(int(m.store.load_meta().get("runs", 0)) == runs + 1, "同一局不并两遍")
	await _done(m)


## 第 8 条：同一份存档已经有一个开着，第二个不许开。
func second_instance() -> void:
	var dir: String = t.temp_dir("lock")
	var pid := OS.create_process("ping", ["-n", "6", "127.0.0.1"])
	var f := FileAccess.open(dir.path_join("instance.lock"), FileAccess.WRITE)
	f.store_string(str(pid))
	f.close()
	var L: Script = load("res://src/shell/lock.gd")
	t.ok(not L.new(dir).take(), "别的进程开着、锁是新的，第二个拿不到")
	OS.kill(pid)
	await tree.create_timer(0.5).timeout
	t.ok(L.new(dir).take(), "那个进程没了，锁可以拿")


## 第 9 条（和战斗画面 1、声音 0 同一处）：战斗看到一半暂停再回来，停在原来那一刻、原来的倍速。
func pause_resume_battle() -> void:
	var m := await _main("pause")
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/battles/day3-1.json"))
	var s := RunFlow.new_run(5, "plain", 0, {})
	s["phase"] = "battle"
	s["now"] = {"me": rec.me, "foe": rec.foe, "opts": {"line": int(rec.line), "nails": int(rec.nails)}, "kind": "night", "foe_name": "x"}
	m.state = s
	m.refresh()
	for i: int in 60:
		await tree.process_frame
		if m.stage.battle_ready():
			break
	var bv: Control = m.stage.page()
	t.ok(bv != null and bv.has_method("seek_seconds"), "战斗画面起来了")
	if bv == null or not bv.has_method("seek_seconds"):
		await _done(m)
		return
	bv.set_speed(4.0)
	bv.seek_seconds(6.0)
	m.on_action({"do": "pause"})
	m.on_action({"do": "settings"})
	m.on_action({"do": "back"})
	t.ok(m.stage.page() != null and str(m.stage.page().get_meta("phase", "")) == "pause", "设置回去还是暂停单")
	var base_visible: bool = bv.visible
	t.ok(base_visible, "暂停单底下垫的还是战斗，不是设置页")
	m.on_action({"do": "resume"})
	t.ok(absf(float(bv.clock) - 6.0) < 0.05, "回来停在原来那一刻（%.2f）" % float(bv.clock))
	await tree.process_frame
	t.ok(float(bv.speed) == 4.0, "回来还是原来的倍速")
	await _done(m)


## 第七轮试玩：战斗倍速记住上次选的，下一场照用，存进设置；没选过（第一局第一场）是 1 倍。
func speed_remembered() -> void:
	var m := await _main("speed")
	var put := func(name: String) -> Control:
		var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/battles/%s.json" % name))
		var s := RunFlow.new_run(5, "plain", 0, {})
		s["phase"] = "battle"
		s["now"] = {"me": rec.me, "foe": rec.foe, "opts": {"line": int(rec.line), "nails": int(rec.nails)}, "kind": "night", "foe_name": "x"}
		m.state = s
		m.refresh()
		return m.stage.page()
	var first: Control = put.call("day3-1")
	t.ok(float(first.speed) == 1.0, "第一场是 1 倍（%s）" % first.speed)
	first.set_speed(4.0)
	var second: Control = put.call("day5-0")
	t.ok(float(second.speed) == 4.0, "第二场照上一场选的 4 倍开（%s）" % second.speed)
	var saved: Dictionary = m.store.load_settings()
	t.ok(float(saved.get("battle_speed", 0)) == 4.0, "倍速存进了设置（%s）" % saved.get("battle_speed"))
	await _done(m)


## 第三轮 2：点「压」以后第一帧就是这一场：不许留上一场的收场，也不许是一张空白页。
func new_battle_first_frame() -> void:
	var m := await _main("fight")
	var put := func(name: String) -> void:
		var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/battles/%s.json" % name))
		var s := RunFlow.new_run(5, "plain", 0, {})
		s["phase"] = "battle"
		s["now"] = {"me": rec.me, "foe": rec.foe, "opts": {"line": int(rec.line), "nails": int(rec.nails)}, "kind": "night", "foe_name": "x"}
		m.state = s
		m.refresh()
	put.call("day3-1")
	var bv: Control = m.stage.page()
	t.ok(bv.has_method("seek_seconds") and bool(bv.ready_to_play), "第一场：换到战斗页的同一帧就装好了，不是空白页")
	bv.seek_seconds(float(bv.replay.score.duration))  # 上一场看完了
	put.call("day8-1")
	var want: Array = m.stage._battle.get("run", {}).get("log", [])
	t.ok(not want.is_empty() and bv.replay.score.events == want, "第二场：换到战斗页的同一帧装的就是这一场，不是上一场")
	t.ok(float(bv.clock) < 0.01, "第二场：从开场画起（%.2f）" % float(bv.clock))
	await _done(m)


## 主人 12-26 意见：战后分析页撤掉。打完就停在战斗画面的收场，点「继续」往下走；接着打存档停在战后的也一样。
func no_after_page() -> void:
	var m := await _main("noafter")
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/battles/day3-1.json"))
	var s := RunFlow.new_run(5, "plain", 0, {})
	s["phase"] = "battle"
	s["now"] = {"me": rec.me, "foe": rec.foe, "opts": {"line": int(rec.line), "nails": int(rec.nails)}, "kind": "night", "foe_name": "x",
		"sum": {"winner": 0, "reason": "数满", "ticks": 100, "words": [], "timeline": [], "turns": [], "shares": []}}
	m.state = s
	m.refresh()
	var bv: Control = m.stage.page()
	var r := RunFlow.act(m.state, {"do": "next"})
	t.ok(r.ok and str(r.state.phase) == "result", "打完进到结果那一步")
	m.state = r.state
	m.refresh()
	var page: Control = m.stage.page()
	t.ok(page == bv, "结果那一步还是战斗画面，不换战后分析页")
	t.ok(not m.stage._pages.has("result"), "战后分析页一次都没建")
	t.ok(absf(float(page.clock) - float(page.replay.score.duration)) < 0.01, "停在这一场的收场")
	# 正常打完（第六轮试玩一 3）：结果那一步停住、盖上胜负，等点「继续」才往下走，几倍速都一样
	m.state = s
	m.refresh()
	m.on_action({"do": "next"})
	for i: int in 120:
		await tree.process_frame
		if not m.busy() and str(m.state.get("phase", "")) == "result":
			break
	for i: int in 30:
		await tree.process_frame
	t.ok(str(m.state.get("phase", "")) == "result", "打完停在结果那一步（现在是 %s）" % m.state.get("phase", ""))
	var shown: Control = m.stage.page()
	t.ok(shown.has_method("outcome_shown") and bool(shown.call("outcome_shown")), "结果那一步盖着胜负，等点继续")
	m.on_action({"do": "next"})
	for i: int in 120:
		await tree.process_frame
		if not m.busy() and str(m.state.get("phase", "")) not in ["battle", "result"]:
			break
	t.ok(str(m.state.get("phase", "")) not in ["battle", "result"], "点了继续才往下走（现在是 %s）" % m.state.get("phase", ""))
	await _done(m)


class FakeAudio extends Node:
	var calls: Array = []
	func set_music(id: String) -> void: calls.append(["set_music", id])
	func set_battle_paused(p: bool) -> void: calls.append(["paused", p])
	func end_battle() -> void: calls.append(["end_battle"])
	func battle_event(_e: Dictionary) -> void: calls.append(["event"])
	func set_volume(_t: String, _v: float) -> void: pass


class FakeBattle extends Control:
	var playing := false
	var clock := 3.0


## 声音 0、4、7：暂停冻住不收场；结局收场不重放；战后页淡出音乐。（逐步那条归声音线）
func sound_glue() -> void:
	var S: Script = load("res://src/shell/sound.gd")
	var snd: Node = S.new()
	var fake := FakeAudio.new()
	snd.audio = fake
	snd._battle = FakeBattle.new()
	snd.on_view({"phase": "pause", "body": {}}, null)
	t.ok(fake.calls.has(["paused", true]) and not fake.calls.has(["end_battle"]), "战斗中开暂停单：冻住，不收场")
	snd._battle.free()
	snd._battle = null
	fake.calls.clear()
	snd.on_view({"phase": "end", "body": {"done": true}}, null)
	t.ok(not fake.calls.any(func(c: Array) -> bool: return c[0] == "set_music"), "结局收场后不再放结局曲")
	snd.on_view({"phase": "result", "body": {}}, null)
	t.ok(fake.calls.has(["set_music", ""]), "战后页把音乐淡出")
	fake.free()
	snd.free()
