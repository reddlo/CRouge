extends RefCounted
## 开场小课（23-tutorial 第一节）：真开一个 main.tscn，点 New run，在小课那一页上真挂、真挪，走到第 1 天。
## 存档放临时目录。战斗画面的节奏调快，不然一堂课要等二十多秒。

const Fight := preload("res://src/shell/lesson_fight.gd")

var t: Object
var tree: SceneTree


func _init(runner: Object) -> void:
	t = runner
	tree = runner as SceneTree


func all() -> void:
	sim()
	await whole_lesson()
	await odd_paths()
	await skip_and_never_again()
	await old_save_still_gets_it()
	await replay_from_settings()
	await bots_skip()


## 算那一场的函数：同样的摆法两次结果一样，不同的摆法真的不一样；一样重不沾水，更重才赢。
func sim() -> void:
	var a := Fight.fight(1, 1)
	var b := Fight.fight(1, 1)
	t.ok(JSON.stringify(a.run.log) == JSON.stringify(b.run.log), "小课：同样的摆法算两次日志一样")
	t.ok(not a.run.has("error") and int(a.run.winner) != 0, "小课：两边同一格，一样重，我方赢不了")
	t.ok(Fight.tick_of(a.run.log, "声", 1) < 0, "小课：一样重时谁的桶都装不满")
	var far := Fight.fight(9, 1)
	t.ok(int(far.run.winner) == 0 and Fight.tick_of(far.run.log, "声", 3) > 0, "小课：我方挂最外面，装满三桶赢")
	var d := maxi(Fight.first_drop(far.run.log, 0), Fight.first_drop(far.run.log, 1))
	t.ok(Fight.weights_at(far.run.log, d + 1) == [21, 7], "小课：同一块 7，外面算 21、里面算 7：%s" % [Fight.weights_at(far.run.log, d + 1)])
	t.ok(Fight.factor_of(1) == 1 and Fight.factor_of(5) == 2 and Fight.factor_of(9) == 3, "小课：三段的倍数")
	var item: Dictionary = RunData.item(Fight.ITEM)
	t.ok(str(item.get("fam", "")) == "摞" and int(item.get("cells", 0)) == 1 and str(item.get("tags", "")) == "方", "小课用的是 1 格、掉方块的摞类物品")
	t.ok(load("res://src/shell/main.gd").FIRST_FAMS.has(str(item.get("fam", ""))), "小课用的物品在第一局开的类里")


func _main(tag: String, first: bool = true) -> Node:
	var m: Node = load("res://src/shell/main.tscn").instantiate()
	tree.root.add_child(m)
	m.args["data"] = t.temp_dir(tag)
	m.args["windowed"] = true
	m.args["seed"] = 77
	if not first:
		m.args["no-first"] = true
	for i: int in 3:
		await tree.process_frame
	return m


func _done(m: Node) -> void:
	if m.lock != null:
		m.lock.release()
	m.queue_free()
	await tree.process_frame


func _idle(m: Node) -> void:
	var guard := 0
	while m.busy() and guard < 900:
		await tree.process_frame
		guard += 1
	await tree.process_frame
	await tree.process_frame


## 等小课走到某一拍（战斗画面调快了）。
func _beat(page: Control, name: String) -> bool:
	var end := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < end:
		if str(page.get("beat")) == name:
			return true
		var b: Control = page.get("battle")
		b.set("pace", 16.0)
		await tree.process_frame
	return false


func _open(m: Node) -> Control:
	m.on_action({"do": "new"})
	await _idle(m)
	var page: Control = m.stage.page()
	await tree.process_frame
	return page


func whole_lesson() -> void:
	var m := await _main("lesson")
	t.ok(str(m.shown.get("phase", "")) == "title" and bool(m.shown.body.first), "新装的游戏：标题，点 New run 会先上小课")
	var page := await _open(m)
	t.ok(str(m.shown.get("phase", "")) == "lesson" and m.state.is_empty(), "点 New run：进小课，这时还没开局")
	t.ok(not m.store.has_run(), "小课期间不写一局的存档")
	t.ok(str(page.get("beat")) == "hang", "第一拍：等玩家挂")
	t.ok(not page.zone("item").is_empty() and not page.zone("slot1").is_empty() and not page.zone("skip").is_empty(), "第一拍有那件东西、格子、Skip")
	# 第一拍：拿起来，挂到第 1 格
	page.trigger("item")
	page.trigger("slot1")
	t.ok(str(page.get("beat")) == "first" and int(page.get("my_cell")) == 1, "挂上以后开始播")
	var fight: Dictionary = page.get("fight")
	t.ok(JSON.stringify(RunBattle.run(fight.me, fight.foe, fight.opts).log) == JSON.stringify(fight.run.log), "播的是规则引擎按这个摆法算出来的那一场")
	var b: Control = page.get("battle")
	t.ok(b.get("replay").get("score").get("events").size() == (fight.run.log as Array).size(), "战斗画面拿到的就是这份日志")
	t.ok(await _beat(page, "first_done"), "播到自己掉下一块，停下")
	t.ok(page.guide_report().weights == [7, 0], "板上是我方那一块 7：%s" % [page.guide_report().weights])
	t.ok(float(b.get("frame").get("angle")) > 0.01, "板子往我方歪了")
	# 第二拍：对面挂上同样一件，一样重
	page.trigger("next")
	t.ok(await _beat(page, "move"), "对面挂上同一件，播到两边各掉一块，等玩家挪")
	t.ok(page.guide_report().weights == [7, 7] and absf(float(b.get("frame").get("angle"))) < 0.001, "两边一样重，板子是平的")
	page.trigger("item")
	page.trigger("slot9")
	t.ok(await _beat(page, "heavy_done"), "拖到最外面：我方更重")
	t.ok(page.guide_report().weights == [21, 7] and str(page.get("said_text")).contains("x3"), "同一块在外面算 x3：%s" % page.get("said_text"))
	# 第三拍：装水到赢
	page.trigger("next")
	t.ok(str(page.get("said")) == "watch_bucket", "点了 Next：话换成让他看桶，不是原来那句还挂着")
	var counted := {}
	var b3: Control = page.get("battle")
	var until := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until and str(page.get("beat")) != "won":
		b3.set("pace", 16.0)
		counted[str(page.get("said"))] = int(page.get("pop_n"))
		await tree.process_frame
	t.ok(int(counted.get("one", 0)) == 1 and int(counted.get("two", 0)) == 2, "话跟着桶数走：一桶说 one，两桶说 two（%s）" % [counted])
	t.ok(await _beat(page, "won"), "接着播到装满三桶")
	fight = page.get("fight")
	t.ok(int(fight.run.winner) == 0 and int(b.get("replay").get("state").get("winner")) == 0, "这一场真的是我方赢")
	t.ok(str(page.get("said")) == "three" and str(page.get("said_text")).contains("three"), "第三桶满了直接说赢了：%s" % page.get("said_text"))
	page.set("bye_in", 0.01)
	await tree.process_frame
	await tree.process_frame
	t.ok(str(page.get("said")) == "bye", "停一会儿以后是告别那句")
	# 第四拍：进第 1 天
	page.trigger("next")
	await _idle(m)
	t.ok(not m.state.is_empty() and int(m.state.get("day", 0)) == 1 and str(m.shown.get("phase", "")) == "map", "点一下进第 1 天：%s" % m.shown.get("phase", ""))
	t.ok(bool(m.prefs.get("lesson_done", false)) and bool(m.store.load_settings().get("lesson_done", false)), "上完记进设置")
	# 上不上课，同一个种子开出来的局一模一样
	var plain := await _main("lesson-plain", false)
	plain.on_action({"do": "new"})
	await _idle(plain)
	var a: Dictionary = m.state.duplicate(true)
	var c: Dictionary = plain.state.duplicate(true)
	a.erase("guide")
	c.erase("guide")
	t.ok(JSON.stringify(a) == JSON.stringify(c), "上完小课开的局和不上课开的局逐项一样（同种子）")
	await _done(plain)
	# 第二次点 New run 不再上
	m.to_title()
	await _idle(m)
	t.ok(not bool(m.shown.body.first), "上过了：标题不再带 first")
	await _done(m)


## 走错不了：没放到格子上、只挪一格、一上来就挂最外面。
func odd_paths() -> void:
	var m := await _main("lesson-odd")
	var page := await _open(m)
	page.trigger("item")
	page.drop({})
	t.ok(str(page.get("beat")) == "hang" and int(page.get("my_cell")) == 0, "没放到格子上：东西回原处")
	t.ok(str(page.get("said")) == "miss", "没放到格子上：Mat 说一句（%s）" % page.get("said_text"))
	page.trigger("item")
	page.trigger("slot2")
	await _beat(page, "first_done")
	page.trigger("next")
	await _beat(page, "move")
	page.trigger("item")
	page.trigger("slot3")
	t.ok(await _beat(page, "move") and str(page.get("said")) == "still_even", "只挪到同一段：还是一样重，Mat 让再往外")
	page.trigger("item")
	page.trigger("slot5")
	t.ok(await _beat(page, "heavy_done") and str(page.get("said_text")).contains("x2"), "挪到中间那段：更重，说的是 x2")
	await _done(m)
	var m2 := await _main("lesson-far")
	var page2 := await _open(m2)
	page2.trigger("item")
	page2.trigger("slot8")
	await _beat(page2, "first_done")
	page2.trigger("next")
	t.ok(await _beat(page2, "heavy_done") and str(page2.get("said")) == "far_already", "一上来就挂在外面：对面挂上以后直接更重，不用再挪")
	page2.trigger("next")
	t.ok(await _beat(page2, "won"), "这条路也走得到赢")
	await _done(m2)


func skip_and_never_again() -> void:
	var m := await _main("lesson-skip")
	var page := await _open(m)
	t.ok(str(page.zone("skip").get("action", {}).get("do", "")) == "lesson_skip", "Skip 在画面上")
	page.trigger("skip")
	await _idle(m)
	t.ok(not m.state.is_empty() and int(m.state.get("day", 0)) == 1, "点一次 Skip 直接进第 1 天")
	t.ok(bool(m.store.load_settings().get("lesson_done", false)), "跳过也记下，以后不再自己冒出来")
	m.to_title()
	await _idle(m)
	t.ok(not bool(m.shown.body.first), "跳过以后标题不带 first")
	await _done(m)


## 有旧存档的人点 New run 也看得到小课（以前要求「没有存档」）。
func old_save_still_gets_it() -> void:
	var m := await _main("lesson-old")
	m.meta["runs"] = 2
	m.store.save_run(RunFlow.new_run(5, "plain", 0, {}))
	m.refresh()
	t.ok(bool(m.shown.body.has_save) and bool(m.shown.body.first), "有存档、打过两局、小课没上过：照样先上小课")
	m.on_action({"do": "new"})
	await _idle(m)
	t.ok(str(m.shown.get("phase", "")) == "title" and m._on_choice.is_valid(), "有没打完的局：先问一句")
	m.dialog.chosen.emit(1)
	await _idle(m)
	t.ok(str(m.shown.get("phase", "")) == "lesson", "选了新开：进小课")
	t.ok(not m.store.has_run(), "旧的那局已经另存收走")
	m.on_action({"do": "lesson_skip"})
	await _idle(m)
	t.ok(not m.state.is_empty() and int(m.state.get("run_no", 0)) == 3, "跳过后开新局（第三局，先到选开局那页）")
	await _done(m)


func replay_from_settings() -> void:
	var m := await _main("lesson-replay")
	m.prefs["lesson_done"] = true
	m.on_action({"do": "settings"})
	t.ok(str(m.shown.get("phase", "")) == "settings" and (m.shown.can as Array).has("tutorial"), "设置里有重看")
	m.on_action({"do": "tutorial"})
	await _idle(m)
	t.ok(str(m.shown.get("phase", "")) == "lesson" and str(m.shown.body.then) == "title", "标题上点重看：当场上小课")
	var page: Control = m.stage.page()
	t.ok(str(page.get("beat")) == "hang", "重看从第一拍开始")
	page.trigger("item")
	page.trigger("slot4")
	await _beat(page, "first_done")
	m.on_action({"do": "lesson_skip"})
	await _idle(m)
	t.ok(str(m.shown.get("phase", "")) == "title" and m.state.is_empty(), "重看完回标题，不开局")
	# 再看一遍：又从头来
	m.on_action({"do": "tutorial"})
	await _idle(m)
	t.ok(str(m.stage.page().get("beat")) == "hang" and int(m.stage.page().get("my_cell")) == 0, "第二次重看也从头来")
	m.on_action({"do": "lesson_done"})
	await _idle(m)
	# 一局打到一半点重看：不打断这一局，下回开新局再上
	m.new_run()
	await _idle(m)
	var before: Dictionary = m.state
	m.on_action({"do": "pause"})
	m.on_action({"do": "settings"})
	m.on_action({"do": "tutorial"})
	await _idle(m)
	t.ok(m.state == before and str(m.shown.get("phase", "")) == "settings", "局里点重看：这一局不动")
	t.ok(not bool(m.prefs.get("lesson_done", true)), "局里点重看：下回开新局再上")
	await _done(m)


## 机器人和带 --no-first 的测试默认不上小课。
func bots_skip() -> void:
	var m := await _main("lesson-bot", false)
	m.on_action({"do": "new"})
	await _idle(m)
	t.ok(str(m.shown.get("phase", "")) != "lesson" and not m.state.is_empty(), "--no-first：点 New run 直接开局")
	await _done(m)
	var m2 := await _main("lesson-auto")
	m2.args["autoplay"] = true
	m2.on_action({"do": "new"})
	await _idle(m2)
	t.ok(str(m2.shown.get("phase", "")) != "lesson" and not m2.state.is_empty(), "--autoplay：点 New run 直接开局")
	await _done(m2)
