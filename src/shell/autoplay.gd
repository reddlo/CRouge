extends Node
## 自动玩：从标题开始，用画面上的真按钮打一整局。不走后门——只往游戏自己的视口里送点击事件，
## 不碰系统鼠标键盘。想做什么由 BotBrain（贪心）定，再去画面上找对应的那个按钮点；
## 找不到就点橙色那个，再不行按回车（同样只送进视口）。
## 每换一张画面截一张图（--shots 目录），查报错、卡死、文字溢出，最后写 report.json 并退出。

const Probe := preload("res://src/shell/probe.gd")
const HUD := "res://src/view/battle/battle_hud.gd"
const MAX_STEPS := 1500
const STUCK_LIMIT := 40
const SYNC_FRAMES := 40

var m: Node
var rng := RandomNumberGenerator.new()
var probe := Probe.new()
var shots: String = ""
var steps: int = 0
var same: int = 0
var last_sig: String = ""
var started_run: bool = false
var runs_wanted: int = 1
var runs_done: int = 0
var stop_day: int = 0
var outcomes: Array = []      # 每局收场：{day, high, ending}
var meta_after: Dictionary = {}  # 第二局开局时的跨局记录
var mem_log: Array = []      # --mem：每换一张画面记一次纹理账本
var backdoor: int = 0         # --bot smart 的「整理」界面上没有对应按钮，直接交给外壳的次数
var problems: Array[String] = []
var overflow: Dictionary = {}
var screens: int = 0
var tried: Dictionary = {}
var synced: bool = false


func start(main: Node) -> void:
	m = main
	shots = str(m.args.get("shots", ""))
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	rng.seed = int(m.args.get("seed", 1)) * 7919
	runs_wanted = maxi(1, int(m.args.get("runs", 1)))
	stop_day = int(m.args.get("stop-day", 0))
	add_child(probe)
	_loop.call_deferred()


func _loop() -> void:
	while steps < MAX_STEPS:
		await _settle()
		var v: Dictionary = m.shown
		if _finished(v):
			break
		var sig := _signature(v)
		if sig != last_sig:
			same = 0
			tried.clear()
			last_sig = sig
			print("AP %d %s" % [steps, sig])
			await _record(v)
		else:
			same += 1
			if same > STUCK_LIMIT:
				problems.append("卡死：%s 点了 %d 下画面没变" % [sig, same])
				break
		await _step(v)
		steps += 1
	if steps >= MAX_STEPS:
		problems.append("走了 %d 步还没打完" % steps)
	_finish()


## 等后台算完、画面画好。
func _settle() -> void:
	for i: int in 4:
		await get_tree().process_frame
	var guard := 0
	while (m.busy() or m.stage.busy()) and guard < 3000:
		await get_tree().process_frame
		guard += 1
	await _calm()


## 等进场动画走完（界面的 turn 归零），再至少过 0.25 秒，截图和点击都在画面定下来以后。
func _calm() -> void:
	var start := Time.get_ticks_msec()
	var page: Control = m.stage.page()
	while Time.get_ticks_msec() - start < 3000:
		await get_tree().process_frame
		var moving: bool = page != null and "turn" in page and float(page.get("turn")) > 0.0
		if not moving and Time.get_ticks_msec() - start >= 250:
			break


## 一局打完回到标题算一局；要打几局（--runs）就接着点「新的一局」。最后一局到 --stop-day 那天的路口就停，
## 用来确认跨局记录接得上。
func _finished(v: Dictionary) -> bool:
	var phase := str(v.get("phase", ""))
	if phase in ["handle", "map"]:
		started_run = true
		if runs_done >= 1 and meta_after.is_empty():
			meta_after = {"runs": int(m.meta.get("runs", 0)), "past": (m.meta.get("past", []) as Array).size(),
				"merged": (m.meta.get("merged", []) as Array).size(), "unlocked": m.meta.get("unlocked", [])}
	if phase == "end" and outcomes.size() == runs_done and not m.state.is_empty():
		outcomes.append({"day": int(m.state.get("day", 0)), "high": int(m.state.get("high", 0)),
			"ending": str(m.state.get("now", {}).get("ending", ""))})
	if stop_day > 0 and runs_done == runs_wanted - 1 and runs_done > 0 and phase == "map" \
			and int(v.get("top", {}).get("day", 0)) >= stop_day:
		return true
	if started_run and phase == "title":
		runs_done += 1
		started_run = false
		return runs_done >= runs_wanted
	return false


func _signature(v: Dictionary) -> String:
	var top: Dictionary = v.get("top", {})
	return "%s/d%s/s%s/%d" % [v.get("phase", ""), top.get("day", 0), top.get("step", 0), hash(v.get("body", {}))]


func _record(v: Dictionary) -> void:
	screens += 1
	if m.args.has("mem"):
		var inv: Dictionary = probe.inventory()
		inv["at"] = _signature(v).get_slice("/", 0) + "/" + _signature(v).get_slice("/", 1)
		mem_log.append(inv)
	probe.mark(str(v.get("phase", "")), int(v.get("top", {}).get("day", 0)))
	await get_tree().process_frame
	var headless := DisplayServer.get_name() == "headless"
	if not headless:
		await RenderingServer.frame_post_draw
	_audit(v)
	if shots != "" and not headless:
		var top: Dictionary = v.get("top", {})
		var name := "%03d-d%s-s%s-%s" % [screens, top.get("day", 0), top.get("step", 0), v.get("phase", "")]
		get_viewport().get_texture().get_image().save_png(shots.path_join(name + ".png"))


## 文字溢出：界面画字时记的 audit（写到框外、出画面、同层叠字）。
func _audit(v: Dictionary) -> void:
	var page: Control = m.stage.page()
	if page == null or not "audit" in page:
		return
	var labels: Array = (page.get("audit") as Array).duplicate()
	var bounds := Rect2(0, 0, 1920, 1080)
	for i: int in labels.size():
		var a: Dictionary = labels[i]
		if not bounds.encloses(a.rect) or not (a.box as Rect2).grow(1).encloses(a.rect):
			overflow["%s 超出：%s" % [v.get("phase", ""), a.text]] = true
		for j: int in i:
			var b: Dictionary = labels[j]
			if a.layer == b.layer and (a.rect as Rect2).intersects(b.rect) and a.text != b.text:
				overflow["%s 重叠：%s / %s" % [v.get("phase", ""), a.text, b.text]] = true


func _step(v: Dictionary) -> void:
	if m.crash.visible:
		problems.append("出错面板弹出：%s" % _signature(v))
		m.crash.hide()
		return
	var phase := str(v.get("phase", ""))
	var page: Control = m.stage.page()
	match phase:
		"battle":
			await _battle(page)
		"result":
			if "LEAVE" in page:
				await _click_at(page, (page.get("LEAVE") as Rect2).get_center() + page.get("_origin"))
			else:
				await _placeholder(page, v)
		_:
			if page.has_method("trigger"):
				await _screen(page, v)
			else:
				await _placeholder(page, v)


func _battle(page: Control) -> void:
	if not page.has_method("seek_seconds"):
		await _placeholder(page, m.shown)
		return
	var wait := 0
	while not bool(page.get("ready_to_play")) and wait < 600:
		await get_tree().process_frame
		wait += 1
	var hud: Script = load(HUD)
	var stage_at: Vector2 = page.get("_stage").position
	if float(page.get("speed")) < 4.0:
		await _click_at(page, hud.call("button", 5).get_center() + stage_at)
	if not _watch(int(m.shown.get("top", {}).get("day", 0))):
		var bar: Rect2 = hud.get("SCRUB")
		await _click_at(page, Vector2(bar.end.x - 3, bar.get_center().y) + stage_at)  # 拖进度条到最后
	var replay: Object = page.get("replay")
	var limit := 0
	var sync := SYNC_FRAMES if _watch(int(m.shown.get("top", {}).get("day", 0))) and shots != "" and not synced else 0
	m.sound.tracing = sync > 0
	while float(page.get("clock")) < float(replay.get("score").get("duration")) and limit < 7200:
		probe.sample()
		await get_tree().process_frame
		limit += 1
		if sync > 0 and _falling(page):
			await _sync_capture(page)
			sync = 0
		if not bool(page.get("playing")) and float(page.get("clock")) < float(replay.get("score").get("duration")):
			await _click_at(page, hud.call("button", 0).get_center() + stage_at)
	await _click_at(page, hud.call("button", 0).get_center() + stage_at)


## 已经有落块送进声音、而且演过了 3 秒：从这一帧起连截 40 帧。
func _falling(page: Control) -> bool:
	if float(page.get("clock")) < 3.0:
		return false
	for t: Dictionary in m.sound.trace:
		if t.k == "落":
			return true
	return false


## 声画对齐：连续 40 帧，每帧截图并记下演出时钟；同时段送进声音的每条日志带着「画面上该碰板的时刻」。
## 落块送声的时钟和该碰板的时刻之差不超过一帧的时钟步长，就算对得上。
func _sync_capture(page: Control) -> void:
	synced = true
	var folder := shots.path_join("sync")
	DirAccess.make_dir_recursive_absolute(folder)
	m.sound.trace.clear()
	var frames: Array = []
	for n: int in SYNC_FRAMES:
		await RenderingServer.frame_post_draw
		frames.append({"f": Engine.get_process_frames(), "clock": snappedf(float(page.get("clock")), 0.0001)})
		get_viewport().get_texture().get_image().save_png(folder.path_join("f%02d.png" % n))
		await get_tree().process_frame
	var worst := 0.0
	var falls := 0
	var step := 0.0
	for i: int in range(1, frames.size()):
		step = maxf(step, float(frames[i].clock) - float(frames[i - 1].clock))
	for t: Dictionary in m.sound.trace:
		if t.k == "落" and float(t.hit) >= 0:
			falls += 1
			worst = maxf(worst, absf(float(t.clock) - float(t.hit)))
	var verdict := {"frames": frames, "sent": m.sound.trace.duplicate(), "falls": falls,
		"worst_gap_s": snappedf(worst, 0.0001), "max_clock_step_s": snappedf(step, 0.0001),
		"ok": falls > 0 and worst <= step + 0.0001}
	m.sound.tracing = false
	var f := FileAccess.open(folder.path_join("sync.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(verdict, " "))
	print("AUTOPLAY_SYNC falls=%d worst=%.4f step=%.4f ok=%s" % [falls, worst, step, verdict.ok])


## 哪几天的战斗从头看到尾（量帧时间用）；其余几天拖进度条到最后再点继续，省时间。
func _watch(day: int) -> bool:
	var spec := str(m.args.get("watch", "1,8"))
	return spec == "all" or str(day) in spec.split(",")


## 正式界面：按 BotBrain 想做的去找按钮；找不到点橙色的；再不行按回车。
func _screen(page: Control, v: Dictionary) -> void:
	var want := _want(v)
	var zones: Array = page.get("zones")
	var z := _find(zones, want, false)
	if z.is_empty():
		z = _find(zones, want, true)  # 先点货、点物件，把它拿起来或选中，下一轮再点按钮
	if z.is_empty() and not want.is_empty() and m.args.has("bot"):
		# 会摆的玩家想做的这一下界面上没有现成按钮（整架摆法、合并、套这类要拖或要过对话框的），
		# 同一张画面只交一次给外壳（和界面发 acted 走的是同一条路），记次数；交过还没变就照常往下点。
		if _direct_sig != _signature(v):
			_direct_sig = _signature(v)
			backdoor += 1
			_want_sig = ""
			m.on_action(want)
			return
		want = BotBrain.decide("greedy", v, rng)
		z = _find(zones, want, false)
	if z.is_empty() or tried.get(z.id, 0) > 2:
		z = _fallback(page, zones, v)
	if z.is_empty():
		await _key(KEY_ENTER)
		return
	tried[z.id] = int(tried.get(z.id, 0)) + 1
	if m.args.has("verbose"):
		print("AP click %s %s want=%s" % [z.id, z.action, want])
	await _click_at(page, (z.rect as Rect2).get_center() + page.get("margin"))
	if str((z.action as Dictionary).get("do", "")) == "fight" and m.args.has("trace-fight"):
		await _trace_fight()


## 点「压」以后逐帧看前 40 帧画的是什么（审查第三轮 2）：
## 「旧场」= 战斗页还挂着上一场的日志；「空白」= 战斗页没装好；「这一场」= 装的正是这一场；「还在原页」= 动作还没算完。
var _fights: int = 0


func _trace_fight() -> void:
	_fights += 1
	var folder := shots.path_join("fight-%d" % _fights) if shots != "" else ""
	if folder != "":
		DirAccess.make_dir_recursive_absolute(folder)
	var rows: Array = []
	var count := {"旧场": 0, "空白": 0, "这一场": 0, "还在原页": 0}
	for n: int in 40:
		await RenderingServer.frame_post_draw
		var kind := _frame_kind()
		count[kind] += 1
		rows.append({"f": n, "kind": kind, "phase": m.stage.phase})
		if folder != "" and n < 12:
			get_viewport().get_texture().get_image().save_png(folder.path_join("f%02d.png" % n))
		await get_tree().process_frame
	if folder != "":
		var f := FileAccess.open(folder.path_join("trace.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"count": count, "frames": rows}, " "))
	print("AUTOPLAY_FIGHT %d 旧场=%d 空白=%d 这一场=%d 还在原页=%d" % [_fights, count["旧场"], count["空白"], count["这一场"], count["还在原页"]])


func _frame_kind() -> String:
	var page: Control = m.stage.page()
	if m.stage.phase != "battle" or page == null or not page.has_method("seek_seconds"):
		return "还在原页"
	if not bool(page.get("ready_to_play")) or not page.visible:
		return "空白"
	var want: Variant = m.stage._battle.get("run", {}).get("log", null)
	var shown: Array = page.get("replay").get("score").get("events")
	return "这一场" if want is Array and shown == want else "旧场"


## 同一张画面只想一次：会摆的玩家每想一次要试打几十场，点不中按钮再试时不重想。
var _want_sig: String = ""
var _direct_sig: String = ""
var _want_last: Dictionary = {}


func _want(v: Dictionary) -> Dictionary:
	var sig := _signature(v)
	if sig == _want_sig:
		return _want_last
	_want_last = _think(v)
	_want_sig = sig
	return _want_last


func _think(v: Dictionary) -> Dictionary:
	var phase := str(v.get("phase", ""))
	match phase:
		"title":
			return {"do": "new"}
		"pause", "settings", "seen":
			return {"do": "resume"} if phase == "pause" else {"do": "back"}
	if not v.has("can") or not v.has("body"):
		return {}
	if str(m.args.get("bot", "greedy")) == "smart" and not m.state.is_empty():
		return BotSmart.decide(v, m.state, rng)
	return BotBrain.decide("greedy", v, rng)


func _find(zones: Array, want: Dictionary, lifting: bool) -> Dictionary:
	if want.is_empty():
		return {}
	for z: Dictionary in zones:
		if str(z.why) != "" or bool(z.get("lift", false)) != lifting:
			continue
		var a: Dictionary = z.action
		if a.is_empty():
			continue
		var ok := true
		for k: String in want:
			if not a.has(k) or str(a[k]) != str(want[k]):
				ok = false
				break
		if ok:
			return z
	return {}


func _fallback(page: Control, zones: Array, v: Dictionary) -> Dictionary:
	var main_id := str(page.get("main_id"))
	var can: Array = v.get("can", [])
	var pool: Array = []
	for z: Dictionary in zones:
		var a: Dictionary = z.action
		if str(z.why) != "" or a.is_empty() or str(a.get("do", "")) in ["pause", "sell", "bag", "move", "quit", "clear_save"]:
			continue
		if z.id == main_id and tried.get(z.id, 0) <= 2:
			return z
		if (can.is_empty() or can.has(a.get("do", ""))) and tried.get(z.id, 0) <= 2:
			pool.append(z)
	return {} if pool.is_empty() else pool[rng.randi() % pool.size()]


func _placeholder(page: Control, _v: Dictionary) -> void:
	for b: Node in page.find_children("*", "Button", true, false):
		var btn := b as Button
		if btn.is_visible_in_tree():
			await _click_global(btn.get_global_transform_with_canvas() * (btn.size * 0.5))
			return
	await _key(KEY_ENTER)


func _click_at(page: Control, local: Vector2) -> void:
	await _click_global(page.get_global_transform_with_canvas() * local)
	if m.args.has("verbose") and "pointer" in page:
		print("AP   local=%s pointer=%s focus=%s size=%s vp=%s" % [local, page.get("pointer"), page.get("focus_id"), page.size, get_viewport().get_visible_rect()])


func _click_global(p: Vector2) -> void:
	var vp := get_viewport()
	var move := InputEventMouseMotion.new()
	move.position = p
	move.global_position = p
	vp.push_input(move, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		vp.push_input(e, true)
		await get_tree().process_frame


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		get_viewport().push_input(e)
		await get_tree().process_frame


func _finish() -> void:
	var report := {"steps": steps, "screens": screens, "errors": m.guard.count, "script_errors": m.guard.script_errors,
		"error_texts": m.guard.seen_texts, "problems": problems, "outcomes": outcomes, "meta_after": meta_after,
		"runs_done": runs_done, "backdoor": backdoor, "mem": mem_log, "bot": str(m.args.get("bot", "greedy")),
		"overflow": overflow.keys(), "boot_ms": m.boot_ms, "perf": probe.summary(),
		"ended_at": str(m.shown.get("phase", ""))}
	var text := JSON.stringify(report, " ")
	print("AUTOPLAY_REPORT " + JSON.stringify(report))
	if shots != "":
		var f := FileAccess.open(shots.path_join("report.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(text)
	var ok: bool = problems.is_empty() and m.guard.script_errors == 0
	print("AUTOPLAY_DONE ok=%s steps=%d screens=%d script_errors=%d errors=%d overflow=%d" % [
		ok, steps, screens, m.guard.script_errors, m.guard.count, overflow.size()])
	get_tree().quit(0 if ok else 1)
