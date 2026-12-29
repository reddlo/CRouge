extends RefCounted
## 第一局的逐步提示（23-tutorial 第二、三节）：真开 main.tscn、真存档（临时目录），在真的一局里看每条提示出现、收掉。
## 整局走到第 8 晚的那两趟（照提示做、不理提示）另跑：tools/guide/check.py。

const Guide := preload("res://src/shell/guide.gd")
const Text := preload("res://src/shell/guide_text.gd")
const SEED := 6

var t: Object
var tree: SceneTree


func _init(runner: Object) -> void:
	t = runner
	tree = runner as SceneTree


func all() -> void:
	data()
	learned_by_doing()
	old_save_rule()
	same_run_with_or_without()
	await first_day_and_resume()
	await skip_never_again()
	await second_run_none()
	await old_save_from_today()
	await bots_none()


## 数据：每条都写全了，判据外壳都认得，字不超过十个词，指的地方是界面认得的那几种。
func data() -> void:
	var points := ["shelf.last", "options", "goods", "shelf.item", "foe", "battle", "tonight", "shelf.twin", "choices.marks",
		"need", "quests", "parts.lining"]
	var ids := {}
	var probe := RunFlow.new_run(1, "plain", 0, {})
	probe["guide"] = Guide.fresh(1)
	for st: Dictionary in Text.steps():
		var id := str(st.get("id", ""))
		t.ok(id != "" and not ids.has(id), "引导：编号不重复 %s" % id)
		ids[id] = true
		t.ok(str(st.get("text", "")).split(" ", false).size() <= 10, "引导 %s：十个词以内：%s" % [id, st.get("text", "")])
		t.ok(not (st.get("done", []) as Array).is_empty(), "引导 %s：写了做到什么就收" % id)
		t.ok(points.has(str(st.get("point", ""))), "引导 %s：指的地方界面认得：%s" % [id, st.get("point", "")])
		for ph: Variant in st.get("phase", []):
			t.ok(RunFlow.CAN.has(str(ph)), "引导 %s：阶段名是真的：%s" % [id, ph])
		for a: Variant in st.get("done", []):
			var known := false
			for ph: Variant in st.get("phase", []):
				known = known or (RunFlow.CAN[str(ph)] as Array).has(str(a))
			t.ok(known, "引导 %s：done 里的 %s 是那一页真能做的动作" % [id, a])
		t.ok(int(st.get("last", st.get("day", 0))) >= int(st.get("day", 0)) and int(st.get("day", 0)) in range(1, 9), "引导 %s：天数对" % id)
		t.ok(st.has("coach") or str(st.get("text", "")) != "", "引导 %s：有字" % id)
		for k: Variant in st.get("coach", []):
			var keys: Array = [str(k), "freeze"] if str(k) == "slow" else [str(k)]
			t.ok(str(k) in ["roll", "slow", "nails"], "引导 %s：战斗里只停球滚走、被减速或封住、第 8 晚钉子（%s）" % [id, k])
			for key: String in keys:
				t.ok(str(Text.data().get("coach", {}).get(key, "")) != "", "引导 %s：战斗里那句 %s 写了" % [id, key])
		Guide._when(str(st.get("when", "always")), probe)   # 不认识的判据会报警告，下面一起查
	t.ok(ids.size() >= 14, "引导：步骤都在（%d 条）" % ids.size())
	# 和开场小课不说同一句话
	var said: Array = (Text.data().get("lesson", {}).get("say", {}) as Dictionary).values()
	for st: Dictionary in Text.steps():
		t.ok(not said.has(str(st.get("text", ""))), "引导 %s：和小课里的话不重样" % st.id)
	for k: Variant in Text.data().get("coach", {}):
		t.ok(not said.has(str(Text.data()["coach"][k])), "战斗里那句 %s：和小课里的话不重样" % k)


## 做过就不再教（试玩 r46：提示出来之前两人都合过两次了）：这一局里做成过那个动作，不管当时那条亮没亮着，都算学会。
func learned_by_doing() -> void:
	var cases := {"merge": "g09", "nest": "g16", "buy": "g02", "lay": "g14", "swap_part": "g18"}
	for act: String in cases:
		var s := RunFlow.new_run(1, "plain", 0, {})
		s["guide"] = Guide.fresh(1)
		var s2: Dictionary = s.duplicate(true)
		t.ok(str(Guide.hint(s).get("id", "")) != cases[act], "做过就不再教：%s 那条这时没亮着" % cases[act])
		Guide.after(s, {"do": act}, s2)
		t.ok((s2["guide"]["done"] as Array).has(cases[act]) and str(s2["guide"]["how"][cases[act]]) == "done", "做成过 %s：%s 算学会，以后不出" % [act, cases[act]])
	# 往外挪：真挪到倍数更高的一段才算；在同一段里挪不算
	var s := RunFlow.new_run(1, "plain", 0, {})
	s["guide"] = Guide.fresh(1)
	(s["guide"]["done"] as Array).append_array(["g00", "g01"])
	var uid := int(s["shelf"][0]["uid"])
	var near: Dictionary = RunFlow.act(s, {"do": "move", "uid": uid, "cell": 2})["state"]
	Guide.after(s, {"do": "move", "uid": uid, "cell": 2}, near)
	t.ok(not (near["guide"]["done"] as Array).has("g03"), "在同一段里挪：往外挪那条不算学会")
	var far: Dictionary = RunFlow.act(s, {"do": "move", "uid": uid, "cell": 4})["state"]
	Guide.after(s, {"do": "move", "uid": uid, "cell": 4}, far)
	t.ok((far["guide"]["done"] as Array).has("g03"), "挪到倍数更高的一段：往外挪那条算学会")
	# 白天打开看过对手：看对手那两条（白天的、傍晚的）都不出
	var s3 := RunFlow.new_run(1, "plain", 0, {})
	s3["guide"] = Guide.fresh(1)
	Guide.saw(s3, "panel:tonight")
	t.ok((s3["guide"]["done"] as Array).has("g20") and (s3["guide"]["done"] as Array).has("g05"), "白天看过对手：两条都算学会")
	var s4 := RunFlow.new_run(1, "plain", 0, {})
	s4["guide"] = Guide.fresh(1)
	Guide.saw(s4, "zone:foe0")
	t.ok((s4["guide"]["done"] as Array).has("g05") and not (s4["guide"]["done"] as Array).has("g20"), "只在傍晚点过对手的物品：傍晚那条算学会")
	# 第 1 天头一下就去了店里：那时亮着的是钩子那条，「先去店里看看」也算做到，出来不再叫人去（试玩 r47）
	var s5 := RunFlow.new_run(1, "plain", 0, {})
	s5["guide"] = Guide.fresh(1)
	var shop := s5.duplicate(true)
	shop["phase"] = "shop"
	t.ok(str(Guide.hint(s5).get("id", "")) == "g00", "头一屏亮着的是钩子那条")
	Guide.after(s5, {"do": "go", "i": 0}, shop)
	t.ok((shop["guide"]["done"] as Array).has("g01"), "去了店：叫人去店里那条算做到")
	var wild := s5.duplicate(true)
	wild["phase"] = "wild"
	Guide.after(s5, {"do": "go", "i": 0}, wild)
	t.ok(not (wild["guide"]["done"] as Array).has("g01"), "去的不是店：下一步还教")
	# 没做过的不受牵连
	t.ok(not (s3["guide"]["done"] as Array).has("g09") and not (s3["guide"]["done"] as Array).has("g21"), "没做过的照教")


## 旧存档没有引导状态：从当天算起，哪天开始教的算哪天的，前几天的当作学过。
func old_save_rule() -> void:
	var g := Guide.fresh(4)
	for st: Dictionary in Text.steps():
		t.ok((g.done as Array).has(str(st.id)) == (int(st.day) < 4), "第 4 天接上的旧存档：%s（第 %d 天教的）%s" % [st.id, int(st.day), "算学过" if int(st.day) < 4 else "还教"])
	t.ok((Guide.fresh(1).done as Array).is_empty(), "新开的局：一条都没学过")
	t.ok((Guide.fresh(1, ["g09"]).done as Array) == ["g09"], "往局做到过的带进来")
	var s := RunFlow.new_run(1, "plain", 0, {})
	t.ok(Guide.hint(s).is_empty(), "没有引导状态的局：一条不出")
	s["guide"] = Guide.fresh(1)
	t.ok(str(Guide.hint(s).get("id", "")) == "g00", "带引导的新局第一屏：先说今天几个钩子")
	t.ok(str(Guide.hint(s).get("text", "")).begins_with("%d hooks today" % RunRules.shelf_cells(s)), "钩子数照规则表真数：%s" % Guide.hint(s).get("text", ""))
	s["guide"]["off"] = true
	t.ok(Guide.hint(s).is_empty(), "关掉以后一条不出")


## 同一个种子、同样的打法：带不带引导，这一局的每一步状态（货、事件、对手、战斗、随机数）逐项一样。
func same_run_with_or_without() -> void:
	var plain := RunFlow.new_run(SEED, "plain", 0, {})
	var guided := RunFlow.new_run(SEED, "plain", 0, {})
	guided["guide"] = Guide.fresh(1)
	var rng_a := RandomNumberGenerator.new()
	var rng_b := RandomNumberGenerator.new()
	rng_a.seed = 99
	rng_b.seed = 99
	var steps := 0
	var same := true
	var fights := 0
	var shown := {}
	while steps < 400 and str(plain["phase"]) != "end":
		var act_a: Dictionary = BotBrain.decide("greedy", RunFlow.view(plain), rng_a)
		var act_b: Dictionary = BotBrain.decide("greedy", RunFlow.view(guided), rng_b)
		if JSON.stringify(act_a) != JSON.stringify(act_b):
			same = false
			break
		var h := Guide.hint(guided)
		if not h.is_empty():
			shown[str(h.id)] = true
		var ra := RunFlow.act(plain, act_a)
		var rb := RunFlow.act(guided, act_b)
		if bool(ra.ok) != bool(rb.ok):
			same = false
			break
		if bool(ra.ok):
			Guide.after(guided, act_b, rb.state)
			plain = ra.state
			guided = rb.state
			if str(plain["phase"]) == "battle":
				fights += 1
		var copy: Dictionary = guided.duplicate(true)
		copy.erase("guide")
		if JSON.stringify(copy) != JSON.stringify(plain):
			same = false
			break
		steps += 1
	t.ok(same, "带引导和不带引导的局在第 %d 步分了岔（第 %d 天 %s）" % [steps, int(plain.get("day", 0)), plain.get("phase", "")])
	t.ok(steps > 60 and fights >= 3 and int(plain.get("day", 0)) >= 3, "比了 %d 步、%d 场战斗，到第 %d 天" % [steps, fights, int(plain.get("day", 0))])
	t.ok(shown.size() >= 5, "这一路上提示真的出过（%s）" % " ".join(shown.keys()))
	t.ok(not (guided["guide"]["done"] as Array).is_empty(), "引导状态自己在往前走")


func _main(dir: String, extra: Dictionary = {}) -> Node:
	var m: Node = load("res://src/shell/main.tscn").instantiate()
	tree.root.add_child(m)
	m.args["data"] = dir
	m.args["windowed"] = true
	m.args["seed"] = SEED
	m.args.merge(extra, true)
	for i: int in 3:
		await tree.process_frame
	return m


func _done(m: Node) -> void:
	if m.lock != null:
		m.lock.release()
	m.queue_free()
	await tree.process_frame
	await tree.process_frame


func _idle(m: Node) -> void:
	var guard := 0
	while m.busy() and guard < 900:
		await tree.process_frame
		guard += 1
	for i: int in 4:
		await tree.process_frame


func _hint(m: Node) -> String:
	return str(m.shown.get("guide", {}).get("id", "")) if m.shown.get("guide") is Dictionary else ""


## 这一屏的提示真画出来了：牌子在、指的热区在（圈着橙框）；牌子不盖任何字、任何物品、任何能点的东西，没出画面，
## 字没折出孤零零一个词；牌子上有 Hide tips。
func _plate_ok(m: Node, what: String) -> void:
	var page: Control = m.stage.page()
	var plate: Control = page.get("plate")
	t.ok(str(page.get("guide_missing")) == "", "%s：指的地方在画面上" % what)
	t.ok(plate.visible, "%s：牌子画出来了" % what)
	var z: Dictionary = page.zone(page.guided_zone())
	t.ok(not z.is_empty() and (plate.get("ring") as Rect2) == (z.rect as Rect2), "%s：橙框圈着一个真热区（%s）" % [what, page.guided_zone()])
	if bool(plate.get("bare")):
		return   # 只圈不写的那半步
	var over: Array = page.guide_overlaps()
	t.ok(over.is_empty(), "%s：牌子没盖住任何东西（%s）" % [what, "、".join(over)])
	t.ok(not bool(plate.get("crowded")), "%s：这一页找到了空处" % what)
	t.ok(str(page.zone("skip_guide").get("action", {}).get("do", "")) == "skip_guide", "%s：牌子上有 Hide tips" % what)


func _press(m: Node, id: String) -> void:
	m.stage.page().trigger(id)
	await _idle(m)


## 新档开局，第 1 天照提示一步步做；中途退出重进接得上。
func first_day_and_resume() -> void:
	var dir: String = t.temp_dir("guide-day1")
	var m := await _main(dir)
	m.on_action({"do": "new"})
	await _idle(m)
	m.on_action({"do": "lesson_skip"})
	await _idle(m)
	t.ok(Guide.on(m.state) and str(m.shown.get("phase", "")) == "map", "第一局带着引导开局")
	t.ok(_hint(m) == "g00", "第一屏：今天几个钩子（%s）" % _hint(m))
	_plate_ok(m, "g00")
	t.ok(not m.stage.page().zone("guide_ok").is_empty(), "说明类的提示牌子上有 OK")
	t.ok(not m.stage.page().zone("path1").is_empty() and str(m.stage.page().zone("path1").why) == "", "提示亮着时别的照样能点")
	await _press(m, "guide_ok")
	t.ok(_hint(m) == "g01" and (m.state.guide.done as Array).has("g00"), "点 OK：收掉，换成去商店那条（%s）" % _hint(m))
	_plate_ok(m, "g01")
	var shop := -1
	for o: Dictionary in m.shown.body.options:
		if str(o.kind) == RunMap.KIND_SHOP:
			shop = int(o.i)
	t.ok(m.stage.page().guided_zone() == "path%d" % shop, "去商店那条指的是商店那张卡")
	await _press(m, "path%d" % shop)
	await _press(m, "go")
	t.ok(str(m.shown.get("phase", "")) == "shop" and _hint(m) == "g02", "进了商店：点一件再买（%s）" % _hint(m))
	t.ok(str(m.state.guide.how.get("g01", "")) == "done", "去商店那条记成做到了")
	_plate_ok(m, "g02")
	# 退出重进：存档里带着做到哪儿，接上还是这一条
	t.ok((RunSave.read_json(RunSave.run_path(dir)).data.get("guide", {}).get("done", []) as Array).has("g01"), "做到哪儿存进了这一局的存档")
	await _done(m)
	m = await _main(dir)
	t.ok(bool(m.shown.body.has_save), "重进：标题上能继续")
	m.on_action({"do": "continue"})
	await _idle(m)
	t.ok(str(m.shown.get("phase", "")) == "shop" and _hint(m) == "g02", "重进接上：还是买东西那条（%s）" % _hint(m))
	t.ok((m.state.guide.done as Array).has("g00") and (m.state.guide.done as Array).has("g01"), "重进：做过的两条没回来")
	# 点一件：牌子改指 Buy；买下：换成往外拖
	var good := -1
	for i: int in m.shown.body.goods.size():
		if bool(m.shown.body.goods[i].ok) and int(m.shown.body.goods[i].card.cells) <= 2:
			good = i
			break
	await _press(m, "good%d" % good)
	t.ok(m.stage.page().guided_zone() == "buy" and bool(m.stage.page().get("plate").get("bare")), "点了一件：只把 Buy 圈出来，牌子收起，不挡他正在读的说明")
	t.ok((m.stage.page().guide_overlaps() as Array).is_empty(), "圈 Buy 的时候什么也不盖")
	await _press(m, "buy")
	t.ok(_hint(m) == "g03" and str(m.state.guide.how.get("g02", "")) == "done", "买下：换成往外拖（%s）" % _hint(m))
	_plate_ok(m, "g03")
	var spot: Array = Guide.move_out(m.state)
	t.ok(m.stage.page().guided_zone() == "own%d" % int(spot[0]), "往外拖那条指的是刚买的那件")
	m.on_action({"do": "move", "uid": int(spot[0]), "cell": int(spot[1])})
	await _idle(m)
	t.ok(_hint(m) == "" and str(m.state.guide.how.get("g03", "")) == "done", "拖出去了：收掉，这一页没有别的提示")
	t.ok(not m.stage.page().get("plate").visible, "收掉以后牌子不在画面上")
	# 离开商店：第二步的路口教「白天就能看今晚的对手」
	m.on_action({"do": "leave"})
	await _idle(m)
	t.ok(str(m.shown.get("phase", "")) == "map" and int(m.shown.top.step) == 2 and _hint(m) == "g20", "第 1 天第二步：教看对手（%s）" % _hint(m))
	_plate_ok(m, "g20")
	# 这一趟故意不看，后两步随便走，到傍晚前
	var guard := 0
	while str(m.shown.get("phase", "")) != "rack" and guard < 40:
		guard += 1
		var page: Control = m.stage.page()
		if str(page.get("overlay")) != "":
			m.on_action({"do": "news_read"})
			m.on_action({"do": "morning_read"})
			await _idle(m)
		match str(m.shown.get("phase", "")):
			"shop":
				m.on_action({"do": "leave"})
			"map":
				m.on_action({"do": "go", "i": int(m.shown.body.options[0].i)})
			"event":
				m.on_action({"do": "next"} if (m.shown.can as Array).has("next") else {"do": "choose", "i": int(_first_ok(m.shown.body.choices))})
			"pick":
				m.on_action({"do": "leave"} if (m.shown.can as Array).has("leave") else {"do": "pick", "i": 0})
			"wild":
				m.on_action({"do": "leave"})
			_:
				m.on_action({"do": "next"})
		await _idle(m)
	# 第 1 天傍晚一定讲到「要重多少」那个数，圈着它
	t.ok(str(m.shown.get("phase", "")) == "rack" and _hint(m) == "g21", "第 1 天傍晚前先讲要重多少（%s，%s）" % [m.shown.get("phase", ""), _hint(m)])
	_plate_ok(m, "g21")
	t.ok(m.stage.page().guided_zone() == "need" and str(m.shown.body.need_text).contains(str(int(m.shown.body.need_diff))), "橙框圈的是写着 %d 的那一句" % int(m.shown.body.need_diff))
	await _press(m, "guide_ok")
	t.ok(_hint(m) == "g05", "白天没看过对手：傍晚这里再教一次（%s）" % _hint(m))
	_plate_ok(m, "g05")
	t.ok(not (m.state.guide.done as Array).has("g09") and _hint(m) != "g01", "第 1 天不冒别的天的提示，做过的不回来")
	await _press(m, "foe0")
	t.ok(str(m.state.guide.how.get("g05", "")) == "seen" and (m.stage.page().get("guide") as Dictionary).is_empty(), "点了对手的物品：当场收掉")
	# 第一场真的战斗：三句话排好了，到点停下，点一下继续
	m.on_action({"do": "fight"})
	await _idle(m)
	var battle: Control = m.stage.page()
	t.ok(str(m.shown.get("phase", "")) == "battle" and _hint(m) == "g06", "开打：带着战斗里的那几句")
	var keys: Array = (battle.get("coach") as Array).map(func(b: Dictionary) -> String: return str(b.key))
	t.ok(not keys.has("trigger") and not keys.has("fill"), "战斗里不再停「触发了」「桶沾水了」（%s）" % " ".join(keys))
	t.ok(keys.has("roll"), "我方有球：排了「球会滚」那一下（%s）" % " ".join(keys))
	var want: int = keys.size()
	var held: Array = []
	battle.set("pace", 12.0)
	var end := Time.get_ticks_msec() + 30000
	var duration: float = float(battle.get("replay").get("score").get("duration"))
	while Time.get_ticks_msec() < end and float(battle.get("clock")) < duration - 0.01:
		await tree.process_frame
		var hold: Dictionary = battle.get("guide_hold")
		if not hold.is_empty():
			t.ok(not bool(battle.get("playing")), "停下来说「%s」时战斗是停着的" % hold.text)
			var box: Rect2 = battle.Coach.place(battle.get("frame"), battle.get("_items"), hold).box
			t.ok(Rect2(0, 0, 1920, 1080).encloses(box), "战斗里那句没出画面 %s" % box)
			for item: Control in (battle.get("_items") as Dictionary).values():
				t.ok(not box.intersects(item.get_rect()), "战斗里那句没盖住物品")
			for r: Rect2 in battle.taken():
				t.ok(not box.intersects(r) or box.grow(2).encloses(r), "战斗里那句没盖住画面上的字 %s" % r)   # 牌子自己的字不算
			for i: int in 6:
				t.ok(not box.intersects(load("res://src/view/battle/battle_hud.gd").button(i)), "战斗里那句没盖住控制条的按钮")
			held.append(str(hold.key))
			battle._coach_click(Vector2(60, 300))   # 点一下别处：继续
			t.ok((battle.get("guide_hold") as Dictionary).is_empty() and bool(battle.get("playing")), "点一下继续放")
	t.ok(held.size() == want and want >= 1, "排的 %d 句都停过：%s" % [want, " ".join(held)])
	var fresh_run := RunBattle.run(m.state.now.me, m.state.now.foe, m.state.now.opts)
	t.ok(int(fresh_run.winner) == int(m.state.now.sum.winner), "停下来说话不改这一场的胜负")
	m.on_action({"do": "next"})
	await _idle(m)
	t.ok(str(m.state.guide.how.get("g06", "")) == "done", "打完：战斗那条收掉")
	t.ok((m.meta.get("guide", []) as Array).has("g02"), "真做到的记进跨局记录（重开不再教）")
	await _done(m)


static func _first_ok(choices: Array) -> int:
	for c: Dictionary in choices:
		if bool(c.get("ok", true)):
			return int(c.i)
	return 0


## 点牌子上的 Skip：这一局、重进、再开一局都不出。
func skip_never_again() -> void:
	var dir: String = t.temp_dir("guide-skip")
	var m := await _main(dir)
	m.on_action({"do": "new"})
	await _idle(m)
	m.on_action({"do": "lesson_skip"})
	await _idle(m)
	t.ok(_hint(m) == "g00", "跳过小课以后提示照出（两样分开）")
	t.ok(str(m.stage.page().zone("skip_guide").get("action", {}).get("do", "")) == "skip_guide", "牌子上的 Skip 是真热区")
	await _press(m, "skip_guide")
	t.ok(_hint(m) == "" and not m.stage.page().get("plate").visible, "点 Hide tips：牌子没了")
	t.ok(not bool(m.store.load_settings().get("tips", true)), "Hide tips 记进设置（Tips 关）")
	# 设置里能再打开
	m.on_action({"do": "pause"})
	m.on_action({"do": "settings"})
	t.ok(m.shown.body.has("tips") and bool(m.shown.body.tips) == false, "设置里有 Tips，现在是关")
	m.on_action({"do": "setting", "key": "tips", "value": true})
	m.on_action({"do": "back"})
	m.on_action({"do": "resume"})
	await _idle(m)
	t.ok(_hint(m) != "", "设置里打开 Tips：提示回来了（%s）" % _hint(m))
	await _press(m, "skip_guide")
	t.ok(_hint(m) == "", "再点 Hide tips 又关上")
	m.on_action({"do": "go", "i": int(m.shown.body.options[0].i)})
	await _idle(m)
	t.ok(_hint(m) == "", "Skip 以后往下走也不出")
	await _done(m)
	m = await _main(dir)
	m.on_action({"do": "continue"})
	await _idle(m)
	t.ok(_hint(m) == "", "Skip 以后重进不出")
	m.to_title()
	await _idle(m)
	m.store.archive_run()
	m.new_run()
	await _idle(m)
	t.ok(not m.state.has("guide") and _hint(m) == "", "Skip 以后再开一局不出")
	await _done(m)


## 第二局起不出。
func second_run_none() -> void:
	var m := await _main(t.temp_dir("guide-second"))
	m.prefs["lesson_done"] = true
	m.meta["runs"] = 1
	m.on_action({"do": "new"})
	await _idle(m)
	t.ok(not m.state.is_empty() and not m.state.has("guide") and _hint(m) == "", "打完过一局：新开的局不带引导")
	await _done(m)


## 旧存档（没有引导状态）停在第 4 天：接上以后前三天的一条不出，第 4 天起的照出。
func old_save_from_today() -> void:
	var dir: String = t.temp_dir("guide-old")
	var s := RunFlow.new_run(SEED, "plain", 0, {})
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var guard := 0
	while guard < 400 and not (int(s["day"]) == 4 and str(s["phase"]) in ["plank", "map"]):
		guard += 1
		var r := RunFlow.act(s, BotBrain.decide("greedy", RunFlow.view(s), rng))
		if bool(r.ok):
			s = r.state
		if str(s["phase"]) == "end":
			break
	t.ok(int(s["day"]) == 4 and not s.has("guide"), "造一份停在第 4 天、没有引导状态的旧存档（第 %d 天 %s）" % [int(s["day"]), s["phase"]])
	s["morning"] = null
	s["news"] = []
	RunSave.save_run(dir, s)
	var m := await _main(dir)
	m.prefs["lesson_done"] = true
	m.on_action({"do": "continue"})
	await _idle(m)
	t.ok(Guide.on(m.state), "旧存档接上：补了引导状态")
	for st: Dictionary in Text.steps():
		if int(st.day) < 4:
			t.ok((m.state.guide.done as Array).has(str(st.id)), "旧存档：第 %d 天的 %s 当作学过" % [int(st.day), st.id])
	var id := _hint(m)
	t.ok(id == "" or int(Guide.step(id).day) >= 4, "旧存档接上的第一屏不冒前几天的提示（现在是 %s）" % id)
	if str(m.state.phase) == "plank":
		t.ok(id == "g14", "正好停在选木板那页：出木板那条（%s）" % id)
		_plate_ok(m, "g14")
	# 往下走十几步：出过的都是第 4 天起教的
	var seen := {}
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 7
	for i: int in 30:
		if _hint(m) != "":
			seen[_hint(m)] = true
		m.on_action({"do": "morning_read"})
		m.on_action({"do": "news_read"})
		await _idle(m)
		if str(m.state.get("phase", "")) in ["battle", "result"]:
			m.on_action({"do": "next"})
		else:
			m.on_action(BotBrain.decide("greedy", RunFlow.view(m.state), rng2))
		await _idle(m)
		if m.state.is_empty() or str(m.state.get("phase", "")) == "end":
			break
	for k: String in seen:
		t.ok(int(Guide.step(k).day) >= 4, "旧存档往下走：出的 %s 是第 %d 天起教的" % [k, int(Guide.step(k).day)])
	await _done(m)


## 机器人和带 --no-first 的测试默认不带引导；--guide 可以硬开。
func bots_none() -> void:
	var m := await _main(t.temp_dir("guide-bot"), {"no-first": true})
	m.on_action({"do": "new"})
	await _idle(m)
	t.ok(not m.state.has("guide") and _hint(m) == "", "--no-first：新局不带引导")
	await _done(m)
	var m2 := await _main(t.temp_dir("guide-auto"), {"autoplay": true})
	m2.on_action({"do": "new"})
	await _idle(m2)
	t.ok(not m2.state.has("guide"), "--autoplay：新局不带引导")
	await _done(m2)
	var m3 := await _main(t.temp_dir("guide-forced"), {"autoplay": true, "guide": true})
	m3.on_action({"do": "new"})
	await _idle(m3)
	t.ok(m3.state.has("guide") and _hint(m3) == "g00", "--autoplay --guide：硬开")
	await _done(m3)
