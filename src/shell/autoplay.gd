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
var plan: RefCounted = null    # --exits：退出重进计划（exit_plan.gd）
var run_marks: Array = []      # 每局：开局时刻、收场时刻、报错条数、内存
## 引导（--guide 硬开第一局的逐步提示；--follow 照提示做，不带就是不理它照常玩）：
## 每条提示哪一屏亮出来、怎么收掉的都记下，写进报告；指的地方不在画面上、牌子盖住它指的东西，记成问题。
const Guide := preload("res://src/shell/guide.gd")
var guide_log: Array = []
var coach_log: Array = []
var _guide_on: Dictionary = {}
var _guide_off: Dictionary = {}
var _guide_bad: Dictionary = {}
var _followed: Dictionary = {}
var _run_started: int = 0


func start(main: Node) -> void:
	m = main
	shots = str(m.args.get("shots", ""))
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	rng.seed = int(m.args.get("seed", 1)) * 7919
	runs_wanted = maxi(1, int(m.args.get("runs", 1)))
	stop_day = int(m.args.get("stop-day", 0))
	if m.args.has("exits"):
		plan = load("res://src/shell/exit_plan.gd").new(str(m.args.exits))
	probe.guard = m.guard
	probe.lean = m.args.has("lean-probe")
	probe.stage = m.stage
	add_child(probe)
	_loop.call_deferred()


func _loop() -> void:
	while steps < maxi(MAX_STEPS, runs_wanted * 400):   # 连打很多局（内存长跑）时步数上限跟着局数放宽
		await _settle()
		var v: Dictionary = m.shown
		_guide_note(v)
		if plan != null:
			var went: int = await _exits(v)
			if went == 2:
				return   # 已经保存并退出，下一次启动接着来
			if went == 1:
				continue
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
	if steps >= maxi(MAX_STEPS, runs_wanted * 400):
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
	var _c := FrameCost.begin()
	var _r = __finished_raw(v)
	FrameCost.add("机器人", _c)
	return _r

func __finished_raw(v: Dictionary) -> bool:
	var phase := str(v.get("phase", ""))
	if plan != null:
		return _finished_long(v, phase)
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
	var _c := FrameCost.begin()
	var _r = __signature_raw(v)
	FrameCost.add("机器人", _c)
	return _r

func __signature_raw(v: Dictionary) -> String:
	var top: Dictionary = v.get("top", {})
	var hint: String = str(v.get("guide", {}).get("id", "")) if v.get("guide") is Dictionary else ""   # 同一页换了一条提示也算换了画面（截图、防卡死都认）
	return "%s/d%s/s%s/%d%s" % [v.get("phase", ""), top.get("day", 0), top.get("step", 0), hash(v.get("body", {})), "/" + hint if hint != "" else ""]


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
	if shots != "" and not headless and not m.args.has("no-shot-png"):
		# 截图（从显卡读回整屏、存 PNG）记成「截图」：慢帧报告里扣掉，不算游戏卡（--no-shot-png 只出报告不存图，量帧时间用）
		var _c := FrameCost.begin()
		var top: Dictionary = v.get("top", {})
		var name := "%03d-d%s-s%s-%s" % [screens, top.get("day", 0), top.get("step", 0), v.get("phase", "")]
		if v.get("guide") is Dictionary and str(v["guide"].get("id", "")) != "":
			name += "-" + str(v["guide"]["id"])   # 这一屏亮着哪条提示，写进文件名
		get_viewport().get_texture().get_image().save_png(shots.path_join(name + ".png"))
		FrameCost.add("截图", _c)


## 文字溢出：界面画字时记的 audit（写到框外、出画面、同层叠字）。
func _audit(v: Dictionary) -> void:
	var _c := FrameCost.begin()
	__audit_raw(v)
	FrameCost.add("机器人", _c)
	

func __audit_raw(v: Dictionary) -> void:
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
		"battle", "result":
			# 战后分析页撤掉了：结果那一步（接着打的存档会停在这儿）也是战斗画面的收场，点「继续」
			await _battle(page)
		_:
			if page.has_method("trigger"):
				if m.args.has("follow") and await _follow(page, v):
					return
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
	if not _watch(int(m.shown.get("top", {}).get("day", 0))) and not (plan != null and plan.wants("战斗中")):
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
		if plan != null and plan.wants("战斗中") and float(page.get("clock")) > 1.5:
			await _leave("战斗中")
			return
		if sync > 0 and _falling(page):
			await _sync_capture(page)
			sync = 0
		if "guide_hold" in page and not (page.get("guide_hold") as Dictionary).is_empty():
			# 战斗里停下来说的一句：记下来，像玩家一样点一下继续（点在控制条上，不是牌子上的 Skip）
			var held: Dictionary = page.get("guide_hold")
			var cbox: Rect2 = page.Coach.place(page.get("frame"), page.get("_items"), held).box
			for r: Rect2 in page.call("taken"):
				if cbox.intersects(r) and not cbox.grow(2).encloses(r) and not _guide_bad.has("coach" + str(held.get("key", ""))):
					_guide_bad["coach" + str(held.get("key", ""))] = true
					problems.append("战斗里那句 %s 的牌子盖住了画面上的字 %s" % [held.get("key", ""), r])
			coach_log.append({"key": str(held.get("key", "")), "text": str(held.get("text", "")),
				"day": int(m.shown.get("top", {}).get("day", 0)), "clock": snappedf(float(page.get("clock")), 0.1)})
			await _record(m.shown)
		if not bool(page.get("playing")) and float(page.get("clock")) < float(replay.get("score").get("duration")):
			await _click_at(page, hud.call("button", 0).get_center() + stage_at)
	if plan != null and plan.wants("战斗结算"):
		await _leave("战斗结算")
		return
	if page.has_method("outcome_shown") and bool(page.call("outcome_shown")):
		# 收场那张（路边战斗的结果）：「继续」是正中那块大按钮，不是底下控制条；刚亮出来 0.6 秒内不接
		await get_tree().create_timer(0.7).timeout
		await _click_at(page, (hud.get("OUTCOME_GO") as Rect2).get_center() + stage_at)
		return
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
	var zones: Array = page.get("zones")
	if await _read_card(page, zones, v):
		return
	var want := _want(v)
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


## 清早那一屏开着：先截一张（_record 换画面时已截），再点「知道了」往下走，不让会摆的机器人隔着它直接交动作
## （验收整局截图里四十多张被清早那一屏盖住）。点掉以后底下的画面再截一张。同一张画面只点一回，没点掉就照常往下走。
var _card_sig: String = ""

## 居民留言（news：渔网、倒倒说一句，点「知道了」）同一个办法：每句截一张再点「下一句」/「知道了」（统筹 12-28，day7 141 到 143 被它盖住）。
const CARD_KEYS := {"morning": ["morning_read"], "news": ["news_more", "news_read"]}

func _read_card(page: Control, zones: Array, v: Dictionary) -> bool:
	if not "overlay" in page or not CARD_KEYS.has(str(page.get("overlay"))):
		return false
	var overlay := str(page.get("overlay"))
	var sig := "%s|%s|%s" % [_signature(v), overlay, str(page.get("news_index")) if "news_index" in page else ""]
	if _card_sig == sig:
		return false
	for z: Dictionary in zones:
		if str(z.id) in CARD_KEYS[overlay]:
			_card_sig = sig
			await _click_at(page, (z.rect as Rect2).get_center() + page.get("margin"))
			last_sig = ""
			return true
	return false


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
	var t0 := Time.get_ticks_msec()
	_want_last = _think(v)
	if Time.get_ticks_msec() - t0 > 300:
		print("AP_THINK %d ms %s" % [Time.get_ticks_msec() - t0, sig])   # 机器人自己想太久，算不到游戏头上
	_want_sig = sig
	return _want_last


func _think(v: Dictionary) -> Dictionary:
	var _c := FrameCost.begin()
	var _r = __think_raw(v)
	FrameCost.add("机器人", _c)
	return _r

func __think_raw(v: Dictionary) -> Dictionary:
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
		if str(z.why) != "" or a.is_empty() or str(a.get("do", "")) in ["pause", "sell", "bag", "move", "quit", "clear_save", "skip_guide", "guide_seen"]:
			continue
		if z.id == main_id and tried.get(z.id, 0) <= 2:
			return z
		if (can.is_empty() or can.has(a.get("do", ""))) and tried.get(z.id, 0) <= 2:
			pool.append(z)
	return {} if pool.is_empty() else pool[rng.randi() % pool.size()]


## 记下这一刻亮着哪条提示、哪些已经收掉；顺手查它指的地方在不在、牌子有没有盖住它指的东西、出没出画面。
func _guide_note(v: Dictionary) -> void:
	var at := "%s/d%s/s%s" % [v.get("phase", ""), v.get("top", {}).get("day", 0), v.get("top", {}).get("step", 0)]
	var g: Dictionary = m.state.get("guide", {}) if m.state.get("guide") is Dictionary else {}
	var how: Dictionary = g.get("how", {}) if g.get("how") is Dictionary else {}
	for id: Variant in how:
		if not _guide_off.has(id):
			_guide_off[id] = true
			guide_log.append({"id": str(id), "off": str(how[id]), "at": at})
	var hint: Dictionary = v.get("guide", {}) if v.get("guide") is Dictionary else {}
	var cur := str(hint.get("id", ""))
	if cur == "":
		return
	if not _guide_on.has(cur):
		_guide_on[cur] = true
		guide_log.append({"id": cur, "on": true, "at": at, "text": str(hint.get("text", ""))})
		print("AP_GUIDE %s %s %s" % [cur, at, hint.get("text", "")])
	var page: Control = m.stage.page()
	if page == null or not page.has_method("guided_zone") or str(page.get("overlay")) != "" or (page.get("guide") as Dictionary).is_empty():
		return
	var bad := ""
	var plate: Control = page.get("plate")
	if str(page.get("guide_missing")) != "":
		bad = "提示 %s 要指的地方（%s）不在画面上：%s" % [cur, hint.get("point", ""), at]
	elif plate != null and plate.visible:
		# 牌子不许盖任何字、任何物品、任何能点的东西（不只是它指的那一件），字不许折出孤词
		var over: Array = page.call("guide_overlaps")
		if not over.is_empty():
			bad = "提示 %s 的牌子（%s，手上拿着 %s，待确认 %s）盖住了 %s：%s" % [cur, plate.call("box"), (page.get("held") as Dictionary).get("id", ""),
				page.get("pending") if "pending" in page else "", "、".join(over.slice(0, 4)), at]
	if bad != "" and not _guide_bad.has(bad):
		_guide_bad[bad] = true
		problems.append(bad)


## 照提示做（--follow）：这一下做了提示说的事回真；提示没叫做什么、或者普通的点按就够，回假让平常的打法接着走。
func _follow(page: Control, v: Dictionary) -> bool:
	var overlay := str(page.get("overlay"))
	if overlay in ["tonight", "quests"]:
		await _key(KEY_ESCAPE)   # 提示叫打开看的那一层：看过了，关上
		return true
	if overlay != "":
		return false
	if "pending" in page and str(page.get("pending")) != "":
		var ask: Dictionary = page.call("zone", str(page.get("pending")))   # 拖上去以后右边问「合成／放进去」：点它
		if not ask.is_empty() and str(ask.why) == "":
			await _click_at(page, (ask.rect as Rect2).get_center() + page.get("margin"))
			return true
		return false
	var hint: Dictionary = page.get("guide")
	var id := str(hint.get("id", ""))
	if id == "" and str(v.get("phase", "")) == "map" and await _toward_lessons(page, v):
		return true
	if id == "" or int(_followed.get(id, 0)) >= 3:
		return false
	var from := ""
	var to := ""
	match id:
		"g00":
			from = "guide_ok"
		"g05":
			from = "foe0"
		"g20":
			from = "tonight"
		"g21":
			from = "guide_ok"
		"g13":
			from = "quests"
		"g03":
			var spot: Array = Guide.move_out(m.state)
			from = "own%d" % int(spot[0])
			to = "cell%d" % int(spot[1])
		"g09":
			var twins: Array = Guide.twin_pair(m.state)
			from = "own%d" % int(twins[0])
			to = "own%d" % int(twins[1])
		"g16":
			var pair: Array = Guide.nest_pair(m.state)
			from = "own%d" % int(pair[0])
			to = "own%d" % int(pair[1])
		_:
			return false
	var a: Dictionary = page.call("zone", from)
	var b: Dictionary = page.call("zone", to) if to != "" else {}
	if a.is_empty() or (to != "" and b.is_empty()):
		return false
	_followed[id] = int(_followed.get(id, 0)) + 1
	if m.args.has("verbose"):
		print("AP follow %s %s -> %s" % [id, from, to])
	if to == "":
		await _click_at(page, (a.rect as Rect2).get_center() + page.get("margin"))
	else:
		await _drag(page, (a.rect as Rect2).get_center() + page.get("margin"), (b.rect as Rect2).get_center() + page.get("margin"))
	return true


## 照提示做的玩家也会去碰还没学过的东西：第 2 天起路口有「事」、而选项的小字和捎东西还没教过，就走那一条。
func _toward_lessons(page: Control, v: Dictionary) -> bool:
	var done: Array = m.state.get("guide", {}).get("done", []) if m.state.get("guide") is Dictionary else []
	var day := int(v.get("top", {}).get("day", 0))
	if day < 2 or (done.has("g11") and (done.has("g12") or day < 3)):
		return false
	var options: Array = v.get("body", {}).get("options", [])
	for i: int in options.size():
		if str(options[i].get("kind", "")) != RunMap.KIND_EVENT or int(_followed.get("event-d%d-s%s" % [day, v.get("top", {}).get("step", 0)], 0)) > 0:
			continue
		var path: Dictionary = page.call("zone", "path%d" % i)
		var go: Dictionary = page.call("zone", "go")
		if path.is_empty():
			continue
		_followed["event-d%d-s%s" % [day, v.get("top", {}).get("step", 0)]] = 1
		await _click_at(page, (path.rect as Rect2).get_center() + page.get("margin"))
		await get_tree().process_frame
		go = page.call("zone", "go")
		if not go.is_empty() and str(go.why) == "":
			await _click_at(page, (go.rect as Rect2).get_center() + page.get("margin"))
		return true
	return false


## 按住一处拖到另一处松手（只送进游戏自己的视口）。
func _drag(page: Control, from: Vector2, to: Vector2) -> void:
	var vp := get_viewport()
	var xf: Transform2D = page.get_global_transform_with_canvas()
	var a: Vector2 = xf * from
	var b: Vector2 = xf * to
	var move := InputEventMouseMotion.new()
	move.position = a
	move.global_position = a
	vp.push_input(move, true)
	await get_tree().process_frame
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = a
	down.global_position = a
	vp.push_input(down, true)
	for i: int in range(1, 9):
		var step := InputEventMouseMotion.new()
		step.position = a.lerp(b, i / 8.0)
		step.global_position = step.position
		step.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(step, true)
		await get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = b
	up.global_position = b
	vp.push_input(up, true)
	await get_tree().process_frame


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
	var c := FrameCost.begin()
	vp.push_input(move, true)   # 送进视口时界面当场处理（悬停、预览），算「点按」
	FrameCost.add("点按", c)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		var c2 := FrameCost.begin()
		vp.push_input(e, true)
		FrameCost.add("点按", c2)
		await get_tree().process_frame


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		get_viewport().push_input(e)
		await get_tree().process_frame


## 长跑（--exits）：局数按跨局记录里打完的局数算，进程可以中途退出再起。
func _finished_long(v: Dictionary, phase: String) -> bool:
	if phase in ["handle", "map"] and _run_started == 0:
		_run_started = Time.get_ticks_msec()
	if phase == "end" and not _end_noted:
		_note_end()
	if phase == "title" and int(m.meta.get("runs", 0)) >= runs_wanted:
		return true
	return m.args.has("max-screens") and screens >= int(m.args.get("max-screens", 0))   # 坏档那几条：接上以后走几张就收

var _end_noted := false

func _note_end() -> void:
	if _end_noted:
		return
	_end_noted = true
	run_marks.append({"run": int(m.meta.get("runs", 0)) + 1, "day": int(m.state.get("day", 0)), "high": int(m.state.get("high", 0)),
		"ending": str(m.state.get("now", {}).get("ending", "")), "secs": snappedf((Time.get_ticks_msec() - _run_started) / 1000.0, 0.1),
		"errors": m.guard.count, "static_mib": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1),
		"video_mib": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)})

## 退出重进：0 照常玩；1 这一步做了别的（点了继续、开了一层），重新看画面；2 已经保存退出。
var _title_waited := false

func _exits(v: Dictionary) -> int:
	var phase := str(v.get("phase", ""))
	if phase == "title" and m.args.has("title-wait") and not _title_waited:
		# 像玩家一样在标题上看几秒（开机后台备页就在这时候；量标题上的帧）
		_title_waited = true
		await get_tree().create_timer(float(m.args.get("title-wait", 5))).timeout
	if phase == "title":
		_end_noted = false
		_run_started = 0
		if m.store.has_run() and (not plan.pending().is_empty() or m.args.has("resume")):
			m.on_action({"do": "continue"})
			return 1
		return 0
	if not plan.pending().is_empty():
		var r: Dictionary = plan.check(m)
		print("EXIT_CHECK %s %s" % [str(r.get("ok")), JSON.stringify(r)])
		if _run_started == 0:
			_run_started = Time.get_ticks_msec()
		return 1
	var kind: String = plan.kind_of(m)
	if plan.wants(kind) and not m.busy():
		await _leave(kind)
		return 2
	return 1 if _open_for_plan(v) else 0

## 想试的那一层（配件店、改装台、托付、图鉴）还没试过、这一页正好开得了，就先开上。
func _open_for_plan(v: Dictionary) -> bool:
	var page: Control = m.stage.page()
	if page == null or not page.has_method("zone"):
		return false
	var phase := str(v.get("phase", ""))
	var overlay := str(page.get("overlay")) if "overlay" in page else ""
	var ready := func(id: String) -> bool: return not page.zone(id).is_empty() and str(page.zone(id).get("why", "")) == ""
	if overlay == "":
		if phase in ["map", "rack", "night"] and plan.wants("托付") and ready.call("quests"):
			page.trigger("quests")
			return true
		if phase == "map" and plan.wants("图鉴"):
			m.on_action({"do": "seen"})
			return true
		if phase == "shop" and (plan.wants("配件店") or plan.wants("改装台")) and ready.call("service"):
			page.trigger("service")
			return true
	elif overlay == "service" and plan.wants("改装台") and not plan.wants("配件店") and ready.call("swap"):
		page.trigger("swap")
		return true
	return false

## 记下局面，走外壳自己的「保存并退出」。
func _leave(kind: String) -> void:
	plan.leave(m, kind)
	print("EXIT_LEAVE %s %s" % [kind, _signature(m.shown)])
	_finish(true)
	m.quit_game()


func _finish(leaving: bool = false) -> void:
	var report := {"steps": steps, "screens": screens, "errors": m.guard.count, "script_errors": m.guard.script_errors,
		"error_texts": m.guard.seen_texts, "problems": problems, "outcomes": outcomes, "meta_after": meta_after,
		"runs_done": runs_done, "backdoor": backdoor, "mem": mem_log, "bot": str(m.args.get("bot", "greedy")),
		"overflow": overflow.keys(), "boot_ms": m.boot_ms, "perf": probe.summary(), "pages": probe.page_summary(), "warmed": m.stage.get("warmed"), "slow_frames": probe.slow_frames,
		"ended_at": str(m.shown.get("phase", "")), "runs": run_marks, "leaving": leaving,
		"guide": guide_log, "coach": coach_log,
		"static_mib": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1),
		"video_mib": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"texture_mib": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"buffer_mib": snappedf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, 0.1)}
	var text := JSON.stringify(report, " ")
	print("AUTOPLAY_REPORT " + JSON.stringify(report))
	if shots != "":
		var f := FileAccess.open(shots.path_join("report.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(text)
	var ok: bool = problems.is_empty() and m.guard.script_errors == 0
	if leaving:
		print("AUTOPLAY_LEAVE ok=%s" % ok)
		return
	print("AUTOPLAY_DONE ok=%s steps=%d screens=%d script_errors=%d errors=%d overflow=%d" % [
		ok, steps, screens, m.guard.script_errors, m.guard.count, overflow.size()])
	get_tree().quit(0 if ok else 1)
