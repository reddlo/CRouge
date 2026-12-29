extends Control
## 深查九：真窗口。由 tools/capture/capture.py 在独立桌面里起（不上主人的桌面、不抢焦点、不动系统鼠标键盘），
## 这里把整个外壳当子节点装进来，照计划一步步做，每步自己查、把结果记进 report，截图由计划里的 shot 截。
##   py -3 -X utf8 tools/capture/capture.py plan tests/deep/window_real.json --res 1280x720 --out .scratch/window_real
## 存档在用户目录下的 dev/tmp/window-real/（capture 已经把用户目录换成临时的）。

const HUD := preload("res://src/view/battle/battle_hud.gd")

var m: Node
var report: Array = []
var bad := 0
var guard: Object


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _note(ok: bool, what: String) -> void:
	report.append("%s %s" % ["过" if ok else "没过", what])
	print("WINDOW %s %s" % ["过" if ok else "没过", what])
	if not ok:
		bad += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _settle() -> void:
	var t0 := Time.get_ticks_msec()
	while m.busy() and Time.get_ticks_msec() - t0 < 30000:   # 按墙上的钟等：不锁帧率时 300 帧一眨眼就过了
		await get_tree().process_frame
	await _frames(3)


func boot() -> void:
	guard = preload("res://tests/run/err_guard.gd").new()
	OS.add_logger(guard)
	m = load("res://src/shell/main.tscn").instantiate()
	add_child(m)
	m.args = {"data": "user://dev/tmp/window-real/", "no-first": true, "fresh": true}   # 不带 windowed：窗口设置真落到窗口上
	await _frames(6)
	m.prefs["guide_done"] = true
	# 独立桌面上没有东西在刷屏，开着垂直同步每帧要等一秒；这里只关引擎的，不动设置里那一项
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_note(DisplayServer.get_name() != "headless", "是真窗口（%s，%s）" % [DisplayServer.get_name(), DisplayServer.window_get_size()])
	m.new_run()
	await _settle()
	_note(str(m.state.get("phase", "")) == "map", "新的一局开到路口")


## 一局停在一场战斗（放着）。
func battle(name: String = "day8-1", kind: String = "night") -> void:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/battles/%s.json" % name))
	var s: Dictionary = m.state.duplicate(true)
	s["phase"] = "battle"
	var r: Dictionary = RunBattle.run(rec.me, rec.foe, {"line": int(rec.line), "nails": int(rec.nails), "log": true})
	s["now"] = {"me": rec.me, "foe": rec.foe, "opts": {"line": int(rec.line), "nails": int(rec.nails), "log": true}, "kind": kind, "foe_name": "x",
		"loot": {"id": "gundan", "tier": 0}, "money": 2, "after": [],
		"sum": {"winner": int(r["winner"]), "reason": str(r["reason"]), "ticks": int(r["ticks"]), "words": [], "timeline": [], "turns": [], "shares": [], "day_stats": {"sunk_own": 0, "flips": 0, "sinks": 0}}}
	m.state = s
	m.refresh()
	await _frames(4)
	var bv: Control = m.stage.page()
	_note(bv.has_method("seek_seconds") and bool(bv.playing), "战斗放起来了")


## 设置里换窗口模式：0 窗口、1 无边框铺满、2 全屏。走暂停单 → 设置 → 改 → 返回 → 继续。
func window_mode(mode: int) -> void:
	var before := JSON.stringify(m.state)
	var bv: Control = m.stage.page()
	var in_battle: bool = bv.has_method("seek_seconds")
	var clock0: float = float(bv.clock) if in_battle else 0.0
	var speed0: float = float(bv.speed) if in_battle else 0.0
	m.on_action({"do": "pause"})
	m.on_action({"do": "settings"})
	await _frames(2)
	m.on_action({"do": "setting", "key": "window", "value": mode})
	await _frames(6)
	var held0: float = float(bv.clock) if in_battle else 0.0
	m.on_action({"do": "back"})
	m.on_action({"do": "resume"})
	await _frames(5)
	var win := DisplayServer.window_get_size()
	var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var page: Control = m.stage.page()
	var fits: bool = (page.size - Vector2(get_viewport().get_visible_rect().size)).length() < 2.0
	var want := "窗口 %s，屏 %s，页 %s" % [win, screen, page.size]
	_note(JSON.stringify(m.state) == before, "换到模式 %d 状态没变" % mode)
	_note(fits and page.is_visible_in_tree(), "换到模式 %d 页面铺满视口（%s）" % [mode, want])
	if mode > 0:
		_note(win.x >= screen.x - 2 and win.y >= screen.y - 2, "模式 %d 铺满了屏（%s）" % [mode, want])
	else:
		_note(win.x < screen.x or win.y < screen.y, "回到窗口不再铺满（%s）" % want)
	if in_battle:
		_note(page == bv and absf(held0 - clock0) < 0.01 and float(bv.speed) == speed0, "换窗口模式那阵战斗停在原来那一刻、倍速没变（%.2f → %.2f 秒，回来以后走到 %.1f）" % [clock0, held0, float(bv.clock)])


func resize(w: int, h: int) -> void:
	DisplayServer.window_set_size(Vector2i(w, h))
	await _frames(5)
	var page: Control = m.stage.page()
	var vp := get_viewport().get_visible_rect().size
	_note((page.size - vp).length() < 2.0, "窗口拉成 %d×%d，页面跟着是 %s（视口 %s）" % [w, h, page.size, vp])


## 最小化 secs 秒再回来。战斗里看演出时钟：最小化期间照走还是停着都行，回来以后不能一下子跳完、也不能卡住不动。
func minimize(secs: float) -> void:
	var bv: Control = m.stage.page()
	var in_battle: bool = bv.has_method("seek_seconds")
	var clock0: float = float(bv.clock) if in_battle else 0.0
	var before := JSON.stringify(m.state)
	var t0 := Time.get_ticks_msec()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	await get_tree().create_timer(secs).timeout
	var mid: float = float(bv.clock) if in_battle else 0.0
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	await _frames(6)
	var real := (Time.get_ticks_msec() - t0) / 1000.0
	_note(JSON.stringify(m.state) == before, "最小化 %.0f 秒回来状态没变" % secs)
	if in_battle:
		var now := float(bv.clock)
		var most := real * float(bv.effective_speed) * float(bv.pace) * 3.0 + 1.0
		_note(now - clock0 <= most, "最小化期间演出走了 %.1f 秒（墙上 %.1f 秒，最小化那阵走了 %.1f），没有一下子跳完" % [now - clock0, real, mid - clock0])
		var c1 := float(bv.clock)
		await _frames(4)
		_note(not bool(bv.playing) or float(bv.clock) > c1, "回来以后演出接着走")


## 战斗开到四倍速，放着的时候切页：暂停单、设置里改字号和动效、图鉴，再回来。
func fast_and_flip() -> void:
	var bv: Control = m.stage.page()
	bv.set_speed(4.0)
	await _frames(3)
	for round in 3:
		var c0 := float(bv.clock)
		m.on_action({"do": "pause"})
		await _frames(2)
		var held := float(bv.clock)
		m.on_action({"do": "settings"})
		await _frames(2)
		m.on_action({"do": "setting", "key": "large", "value": round % 2 == 0})
		m.on_action({"do": "setting", "key": "motion", "value": round % 3})
		m.on_action({"do": "setting", "key": "auto_fast", "value": round % 2 == 1})
		await _frames(3)
		m.on_action({"do": "back"})
		m.on_action({"do": "seen"})
		await _frames(3)
		m.on_action({"do": "back"})
		_note(absf(float(bv.clock) - held) < 0.01, "第 %d 回：盖着暂停单、设置、图鉴的时候演出没走（%.2f → %.2f）" % [round + 1, held, float(bv.clock)])
		m.on_action({"do": "resume"})
		await _frames(4)
		_note(m.stage.page() == bv and float(bv.speed) == 4.0 and (float(bv.clock) > held or float(bv.clock) >= float(bv.replay.score.duration) - 0.01),
			"第 %d 回：回来接着放，还是四倍速（%.2f → %.2f，起点 %.2f）" % [round + 1, held, float(bv.clock), c0])
	_note(bool(m.prefs.get("large", false)) == true and int(m.prefs.get("motion", -1)) == 2, "暂停里改的设置留住了（大字 %s，动效 %s）" % [m.prefs.get("large"), m.prefs.get("motion")])


## 放到头，等它自己往下走到小结（傍晚那场）或停在结果（路边那场）。
func finish_battle() -> void:
	var bv: Control = m.stage.page()
	if bv.has_method("seek_seconds"):
		bv.seek_seconds(maxf(0.0, float(bv.replay.score.duration) - 0.3))   # 跳到快完的地方接着放（跳到头再按播放是从头重看）
		bv.play()
	for i in 400:
		await get_tree().process_frame
		if not m.busy() and str(m.state.get("phase", "")) not in ["battle"]:
			break
	await _settle()
	_note(str(m.state.get("phase", "")) != "battle", "战斗放完往下走了（现在 %s）" % m.state.get("phase", ""))


func act(action: Dictionary) -> void:
	m.on_action(action)
	await _settle()


## 拖着一件物品的时候窗口失去焦点（松手那一下收不到）：东西放回去，不粘在指针上；之后页面照常能点。
func drag_then_focus_out() -> void:
	var page: Control = m.stage.page()
	var lifts: Array = (page.zones as Array).filter(func(z: Dictionary) -> bool: return bool(z.get("lift", false)))
	_note(not lifts.is_empty(), "页上有能拿起来的物品（%s）" % m.state.get("phase", ""))
	if lifts.is_empty():
		return
	var from: Vector2 = (lifts[0]["rect"] as Rect2).get_center() + page.margin
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = from
	e.global_position = from
	get_viewport().push_input(e, true)
	for k in 6:
		var mv := InputEventMouseMotion.new()
		mv.position = from + Vector2(30 * (k + 1), -20 * (k + 1))
		mv.global_position = mv.position
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(mv, true)
		await get_tree().process_frame
	_note(not page.held.is_empty(), "拖起来了")
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(3)
	_note(page.held.is_empty() and page.pressed.is_empty(), "失去焦点以后东西放回去了")
	var before := JSON.stringify(m.state.get("shelf", []))
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	var mv2 := InputEventMouseMotion.new()
	mv2.position = Vector2(900, 300) + page.margin
	get_viewport().push_input(mv2, true)
	await _frames(3)
	_note(JSON.stringify(m.state.get("shelf", [])) == before, "回来挪一下鼠标，架子没变")


func done() -> void:
	OS.remove_logger(guard)
	_note(guard.hits.is_empty(), "全程没有脚本报错（%d 条：%s）" % [guard.hits.size(), str(guard.hits.slice(0, 2)).left(300)])
	_note(not m.crash.visible, "没弹出错面板")
	print("WINDOW_DONE 没过 %d 条" % bad)
	var f := FileAccess.open("user://dev/tmp/window-real/report.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(report))
	if m.lock != null:
		m.lock.release()


## 第 6 条的截图：架上两只一样的木蛋、背包里两只。拖一只到另一只上停住不松手，右边出「现在／之后」两张卡，
## 右上角的主数要和卡上写的重量、和规则实算的一样。where：shelf 拖架上那只，bag 拖背包里那只。
func preview_setup() -> void:
	guard = preload("res://tests/run/err_guard.gd").new()
	OS.add_logger(guard)
	m = load("res://src/shell/main.tscn").instantiate()
	add_child(m)
	m.args = {"data": "user://dev/tmp/window-real-preview/", "no-first": true, "fresh": true, "windowed": true}
	await _frames(6)
	m.prefs["guide_done"] = true
	m.meta["runs"] = 6
	m.new_run()
	await _settle()
	var s: Dictionary = m.state.duplicate(true)
	if str(s["phase"]) == "handle":
		s = RunFlow.act(s, {"do": "choose", "i": 0})["state"]
	s["day"] = 4
	s["shelf"] = []
	s["bag"] = []
	for k in 2:
		var h := RunShelf.new_item(s, "gundan", 1)
		h["cell"] = 1 + k
		s["shelf"].append(h)
	var big := RunShelf.new_item(s, "liangdun", 2)
	big["cell"] = 4
	s["shelf"].append(big)
	for k in 2:
		s["bag"].append(RunShelf.new_item(s, "nipen", 0))
	s["morning"] = null
	s["news"] = []
	m.state = s
	m.refresh()
	await _frames(4)
	_note(str(m.state["phase"]) == "map", "摆好了：架上两只 2 级木蛋、一件大的，背包两只泥盆")


func preview_drag(where: String) -> void:
	var page: Control = m.stage.page()
	var arr: Array = m.state[where]
	var a := "own%d" % int(arr[0]["uid"])
	var b := "own%d" % int(arr[1]["uid"])
	var za: Dictionary = page.zone(a)
	var zb: Dictionary = page.zone(b)
	_note(not za.is_empty() and not zb.is_empty(), "找到两件的热区（%s、%s）" % [a, b])
	if za.is_empty() or zb.is_empty():
		return
	var from: Vector2 = (za["rect"] as Rect2).get_center() + page.margin
	var to: Vector2 = (zb["rect"] as Rect2).get_center() + page.margin
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = from
	e.global_position = from
	get_viewport().push_input(e, true)
	for k in 5:
		var mv := InputEventMouseMotion.new()
		mv.position = from.lerp(to, (k + 1) / 5.0)
		mv.global_position = mv.position
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(mv, true)
		await get_tree().process_frame
	await _frames(3)
	# 规则实算的「之后」：真合成一下看那张卡的主数
	var act := {"do": "merge", "a": int(arr[0]["uid"]), "b": int(arr[1]["uid"])}
	var p: Dictionary = RunFlow.preview(m.state, act)
	var want: Array = []
	for row in p.get("cards", []):
		if row.get("now") is Dictionary and row.get("after") is Dictionary:
			want = [int(row["now"]["n"]), int(row["after"]["n"]), str(row.get("where", ""))]
	var after_state: Dictionary = RunFlow.act(m.state, act)["state"]
	var merged := RunShelf.get_item(after_state, int(arr[0]["uid"]))
	if merged.is_empty():
		merged = RunShelf.get_item(after_state, int(arr[1]["uid"]))
	var real := int(RunLive.static_card(merged)["n"]) if where == "bag" else -1
	if where == "shelf":
		for c in RunLive.cards(after_state):
			if int(c["cell"]) == int(merged["cell"]) and not bool(c.get("plank", false)):
				real = int(c["n"])
	print("WINDOW 预览主数（%s）：现在 %s，之后 %s；真合成以后卡上是 %d" % [where, want[0] if want.size() > 0 else "?", want[1] if want.size() > 1 else "?", real])
	_note(want.size() == 3 and want[1] == real and want[0] > 0 and want[1] > want[0], "预览的「之后」主数和真合成以后一样，而且比「现在」大")


func preview_release() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await _frames(2)


## 倒倒的改装台：这一页才并排画「现在／之后」两张卡，右上角各一个主数。背包里放两个散装配件，进倒倒的店。
func workbench_setup() -> void:
	var s: Dictionary = m.state.duplicate(true)
	s["bag"] = []
	s["money"] = 30
	s["loose"] = [{"part": "c21"}, {"part": "d01"}, {"part": "k01"}]
	RunAct._enter_shop(s, "倒倒")
	m.state = s
	m.refresh()
	await _frames(4)
	var page: Control = m.stage.page()
	print("WINDOW 倒倒店里的热区：", (page.zones as Array).map(func(z: Dictionary) -> String: return str(z["id"])))


func click_zone(id: String) -> void:
	var page: Control = m.stage.page()
	var z: Dictionary = page.zone(id)
	_note(not z.is_empty(), "有热区 %s" % id)
	if z.is_empty():
		print("WINDOW 现有热区：", (page.zones as Array).map(func(x: Dictionary) -> String: return str(x["id"])))
		return
	var at: Vector2 = (z["rect"] as Rect2).get_center() + page.margin
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await get_tree().process_frame
	await _settle()
	page = m.stage.page()
	print("WINDOW 点了 %s 以后的热区：" % id, (page.zones as Array).map(func(x: Dictionary) -> String: return str(x["id"])), " 层 ", page.overlay)


## 改装台上两张卡的主数，对照规则实算：「现在」是架上那张实算卡的数，「之后」是真装上以后的数。
func workbench_numbers() -> void:
	var page: Control = m.stage.page()
	var shows: Array = page.changes.shows if "shows" in page.changes else []
	print("WINDOW 改装台两张卡：", shows.map(func(c: Dictionary) -> String: return "%s n=%s" % [c.get("name", ""), c.get("n", "无")]))


## 重玩 1 的截图：第几局的选开局页（runs 是已经打完几局），再开局看路口架子旁边那排小图标。
func kind_page(runs: int, unlocked: Array, rank_open: int) -> void:
	if m != null:
		if m.lock != null:
			m.lock.release()
		m.queue_free()
		await _frames(2)
	guard = preload("res://tests/run/err_guard.gd").new()
	OS.add_logger(guard)
	m = load("res://src/shell/main.tscn").instantiate()
	add_child(m)
	m.args = {"data": "user://dev/tmp/window-kind-%d/" % runs, "no-first": true, "fresh": true, "windowed": true}
	await _frames(6)
	m.prefs["guide_done"] = true
	preload("res://src/view/screens/screen.gd").guard_seconds = 0.0   # 截图脚本点得快，换屏后 0.4 秒不接主按钮那条先关掉
	m.meta["runs"] = runs
	m.meta["unlocked"] = unlocked
	m.meta["rank_open"] = rank_open
	m.meta["last_fams"] = ["滚", "摞", "溢", "憋", "套"]
	m.new_run()
	await _settle()
	_note(str(m.state["phase"]) == "handle" and m.shown["body"].has("fams"), "第 %d 局停在选开局页，有三类可挑" % (runs + 1))


func hover_zone(id: String) -> void:
	var page: Control = m.stage.page()
	var z: Dictionary = page.zone(id)
	var at: Vector2 = (z["rect"] as Rect2).get_center() + page.margin if not z.is_empty() else Vector2(60, 990) + page.margin
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	get_viewport().push_input(mv, true)
	await _frames(3)


func hover_at(x: float, y: float) -> void:
	var page: Control = m.stage.page()
	var mv := InputEventMouseMotion.new()
	mv.position = Vector2(x, y) + page.margin
	mv.global_position = mv.position
	get_viewport().push_input(mv, true)
	await _frames(3)


## 重玩 2、3 的截图：一局输完停在结局页（看「还差多少」那条进度和结局线索），再去图鉴「以前的架子」那页。
func end_page() -> void:
	var s: Dictionary = m.state.duplicate(true)
	if str(s["phase"]) == "handle":
		s = RunFlow.act(s, {"do": "choose", "i": 0})["state"]
	s["high"] = 3
	s["delivered"] = 2
	s["nests"] = 5
	s["history"] = [{"day": 1, "foe": "x", "band": "", "winner": 0, "lineup": []}, {"day": 2, "foe": "x", "band": "", "winner": 1, "lineup": []}]
	RunEnd.enter(s, 1)
	m.state = s
	m.refresh()
	await _frames(40)
	_note(str(m.shown["phase"]) == "end" and m.shown["body"].has("next"), "停在结局页")
	print("WINDOW 结局页的下一步：", JSON.stringify(m.shown["body"].get("next", {})).left(600))


func open_book(tab: int) -> void:
	m.on_action({"do": "seen"})
	await _frames(3)
	m.stage.page().select_tab(tab)
	m.stage.page().queue_redraw()
	await _frames(3)


## 重玩 4 的截图：记录里有几件「带它赢过」、两种开局赢过的最高档，再开一局看选开局页，然后看图鉴物品页。
func marks_page() -> void:
	m.to_title()
	await _frames(2)
	m.meta["won_with"] = ["gundan", "danzhu", "yacangshi"]
	m.meta["handle_best"] = {"plain": 2, "tao": 0}
	m.meta["unlocked"] = ["plain", "tao", "jia"]
	m.meta["seen_marks"] = {"items": ["gundan", "danzhu", "saozhou", "menkan", "yacangshi", "leishi", "langtou"], "planks": [], "parts": []}
	m.meta["runs"] = 6
	m.store.archive_run()
	m.new_run()
	await _settle()
	_note(str(m.state.get("phase", "")) == "handle", "停在选开局页")
