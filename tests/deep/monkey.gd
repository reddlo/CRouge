extends SceneTree
## 深查七：猴子。真外壳、真页面（headless，存档在临时目录），随机点、拖、按键，照玩家手忙脚乱时会做的来：
## 同一处连点两下、拖到一半松在空处、拖着的时候页面变了、键盘鼠标混着用、战斗放着的时候按暂停和倍速、
## 暂停里改设置、隔一阵关掉重开。每一下以后查——
##   不报脚本错、不弹出错面板；不卡死（连着很多下画面和状态都不动）；
##   钱不为负、物品编号不重、格子不叠、背包不超；
##   守恒：只是整理（挪、收、摆、套、取出）钱和物品一件不多一件不少；卖一件多的钱等于卡上标的卖价；
##        买一件少的钱等于标价、正好多一件；合成正好少一件；
##   关掉重开接着打，状态和关之前一字不差。
## 用法：godot --headless --path . -s tests/deep/monkey.gd -- [--steps 10000] [--seed 1] [--run 1]
## --run 5：从第五局开起（全部功能放开、带往局记录）。有问题退出码 1。

const HUD := preload("res://src/view/battle/battle_hud.gd")
const TMP_ROOT := "user://dev/tmp/monkey/"
const KEYS := [KEY_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_Q, KEY_E, KEY_1, KEY_2, KEY_3, KEY_H]
const BATTLE_KEYS := [KEY_SPACE, KEY_S, KEY_F, KEY_ESCAPE, KEY_ENTER, KEY_ENTER, KEY_ALT, KEY_SPACE]
const NEVER := ["quit", "clear_save"]          # 退出游戏、清存档：点了这一趟就没了
const ORGANIZE := ["move", "arrange", "bag", "nest", "take_out"]

var problems: Array = []
var rng := RandomNumberGenerator.new()
var m: Node
var dir := ""
var guard: Object
var acts := {}
var gestures := {}
var phases := {}
var checks := {"organize": 0, "sell": 0, "buy": 0, "merge": 0, "reboot": 0, "runs": 0}
var last_state: Dictionary = {}
var last_shown: Dictionary = {}
var still := 0
var still_max := 0
var run_seed := 0


func _initialize() -> void:
	_run.call_deferred()


func _args() -> Dictionary:
	var out := {}
	var args := Array(OS.get_cmdline_user_args())
	var i := 0
	while i < args.size():
		var k := str(args[i]).trim_prefix("--")
		if i + 1 < args.size() and not str(args[i + 1]).begins_with("--"):
			out[k] = args[i + 1]
			i += 2
		else:
			out[k] = true
			i += 1
	return out


func _run() -> void:
	var a := _args()
	var steps := int(a.get("steps", 10000))
	rng.seed = int(a.get("seed", 1)) * 9176 + 5
	dir = TMP_ROOT.path_join("m-%d-%d" % [int(a.get("seed", 1)), Time.get_ticks_usec()]) + "/"
	DirAccess.make_dir_recursive_absolute(dir)
	if int(a.get("run", 1)) > 1:
		_seed_meta(int(a["run"]))
	guard = preload("res://tests/run/err_guard.gd").new()
	OS.add_logger(guard)
	await _boot()
	var t0 := Time.get_ticks_msec()
	for n in steps:
		await _one(n)
		if problems.size() > 40:
			break
		if n > 0 and n % 700 == 0:
			await _reboot(n)
		if n % 1000 == 999:
			print("第 %d 下，%d 秒，局 %d，问题 %d，最长不动 %d 下" % [n + 1, (Time.get_ticks_msec() - t0) / 1000, checks["runs"], problems.size(), still_max])
	OS.remove_logger(guard)
	for h in guard.hits:
		problems.append("脚本报错：%s" % str(h).left(260))
	print("手势 ", JSON.stringify(gestures))
	print("动作 ", JSON.stringify(acts))
	print("到过的页 ", JSON.stringify(phases))
	print("守恒核对 ", JSON.stringify(checks), " 最长不动 %d 下" % still_max)
	print("问题 %d 条" % problems.size())
	var seen := {}
	for p in problems:
		var key := str(p).left(60)
		seen[key] = int(seen.get(key, 0)) + 1
		if int(seen[key]) <= 2:
			print("问题：", p)
	if m != null and m.lock != null:
		m.lock.release()
	quit(1 if not problems.is_empty() else 0)


## 从第几局开起：记录里先放上解锁和打过的局数。
func _seed_meta(run_no: int) -> void:
	var meta := RunSave.new_meta()
	meta["runs"] = run_no - 1
	meta["unlocked"] = ["plain", "jia", "gou", "dou", "tao", "ding"]
	meta["rank_open"] = 3
	RunSave.write_json(RunSave.meta_path(dir), meta)


func _boot() -> void:
	m = load("res://src/shell/main.tscn").instantiate()
	root.add_child(m)
	m.args["data"] = dir
	m.args["no-first"] = true
	m.args["windowed"] = true
	for i in 4:
		await process_frame
	m.prefs["motion"] = 0
	m.prefs["guide_done"] = true
	m.worker.done.connect(_after_act)
	last_state = m.state
	last_shown = m.shown


## 关掉重开：先照窗口关闭那样存一次，整个外壳扔掉再起一个，点「继续」，状态要一字不差。
func _reboot(n: int) -> void:
	await _settle()
	if m.state.is_empty() or m._run_over():
		return
	var before := JSON.stringify(_disk(m.state))
	m.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	m.queue_free()
	await process_frame
	await process_frame
	await _boot()
	m.continue_run()
	await _settle()   # 读档和算画面在后台做，等它做完再比
	checks["reboot"] += 1
	if JSON.stringify(_disk(m.state)) != before:
		problems.append("第 %d 下：关掉重开以后状态不一样（%s）" % [n, m.state.get("phase", "没读回来")])
	last_state = m.state
	last_shown = m.shown


static func _disk(s: Dictionary) -> Dictionary:
	var j := JSON.new()
	j.parse(JSON.stringify(s, " ", false))
	return RunData._ints(j.data)


func _settle() -> void:
	for i in 200:
		if not m.busy():
			break
		await process_frame
	await process_frame


func _count(d: Dictionary, k: String) -> void:
	d[k] = int(d.get(k, 0)) + 1


## 一下：看现在是哪张页，随手来一个手势。
func _one(n: int) -> void:
	var before_text := JSON.stringify([m.state.get("phase", ""), m.state.get("day", 0), m.state.get("step", 0), m.overlays, m.state.get("money", 0), m.state.get("shelf", []).size(), m.state.get("bag", []).size()])
	var page: Control = m.stage.page()
	if not m.busy():
		# 新开一局、接着打、回标题都不经过动作：闲着的时候把「动作之前」的那份对齐到眼前这份
		last_state = m.state
		last_shown = m.shown
	_count(phases, str(m.shown.get("phase", "")))
	if m.crash.visible:
		problems.append("第 %d 下：弹了出错面板（%s）" % [n, m.shown.get("phase", "")])
		m.crash.hide()
	if m.dialog.is_open():
		_count(gestures, "对话框")
		m.dialog._pick(rng.randi() % maxi(1, m.dialog._row.get_child_count()))
	elif page == null:
		pass
	elif page.has_method("seek_seconds"):
		_battle(page)
	elif "zones" in page:
		_screen(page)
	# 十回里有三回不等画面回来就接着下一下（连点）
	if rng.randf() < 0.7:
		await process_frame
		if rng.randf() < 0.5:
			await _settle()
	_invariants(n)
	if not m.state.is_empty() and int(m.state.get("seed", 0)) != run_seed:
		run_seed = int(m.state.get("seed", 0))
		checks["runs"] += 1
	var after_text := JSON.stringify([m.state.get("phase", ""), m.state.get("day", 0), m.state.get("step", 0), m.overlays, m.state.get("money", 0), m.state.get("shelf", []).size(), m.state.get("bag", []).size()])
	still = still + 1 if after_text == before_text else 0
	still_max = maxi(still_max, still)
	if still == 1500:
		problems.append("第 %d 下：连着 1500 下没动过（%s，盖着 %s，能做 %s）" % [n, m.state.get("phase", "标题"), m.overlays, m.shown.get("can", [])])
	if m.state.is_empty() and m.overlays.is_empty() and not m.dialog.is_open() and rng.randf() < 0.2:
		# 在标题：开一局（有没打完的就接着打）
		if m.store.has_run():
			m.on_action({"do": "continue"})
		else:
			m.on_action({"do": "new"})


## 这一点底下是不是「退出游戏」「清存档」：是就不点（随手点空处、拖到空处松手也可能落在上面）。
func _never_at(page: Control, pos: Vector2) -> bool:
	if not page.has_method("hit"):
		return false
	var z: Dictionary = page.hit(pos)
	return NEVER.has(str(z.get("id", ""))) or NEVER.has(str(z.get("action", {}).get("do", "")))


func _mouse(page: Control, pos: Vector2, button: int, down: bool) -> void:
	if _never_at(page, pos):
		if "pressed" in page:
			page.pressed = {}
			page.held = {}
		return
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.position = pos + (page.margin if "margin" in page else page._stage.position)
	page._gui_input(e)


func _move(page: Control, pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos + (page.margin if "margin" in page else page._stage.position)
	page._gui_input(e)


func _key(page: Control, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	if page.has_method("_unhandled_key_input") and page.has_method("seek_seconds"):
		page._unhandled_key_input(e)
	else:
		page._input(e)


func _zones(page: Control) -> Array:
	return (page.zones as Array).filter(func(z: Dictionary) -> bool:
		return not NEVER.has(str(z.get("action", {}).get("do", ""))) and not NEVER.has(str(z.get("id", ""))))


func _at(z: Dictionary) -> Vector2:
	var r: Rect2 = z["rect"]
	return r.position + Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8)) * r.size


func _screen(page: Control) -> void:
	var zs := _zones(page)
	var roll := rng.randf()
	# 盖着暂停单、设置、图鉴时，一半的时候直接点「继续」「返回」，不然大半时间都耗在这几页上
	if not m.overlays.is_empty() and rng.randf() < 0.5:
		for z: Dictionary in zs:
			if str(z.get("action", {}).get("do", "")) in ["resume", "back"] or str(z.get("id", "")) == "back":
				_count(gestures, "点返回")
				var pb := _at(z)
				_mouse(page, pb, MOUSE_BUTTON_LEFT, true)
				_mouse(page, pb, MOUSE_BUTTON_LEFT, false)
				return
	if zs.is_empty() or roll < 0.12:
		# 键盘：回车和空格会按到主按钮，退出那个不许按
		var code: Key = KEYS[rng.randi() % KEYS.size()]
		if code == KEY_ESCAPE and rng.randf() < 0.6:
			code = KEY_ENTER
		var target := str(page.focus_id if page.focus_id != "" else page.main_id)
		var z: Dictionary = page.zone(target)
		if code in [KEY_ENTER, KEY_SPACE] and (NEVER.has(target) or NEVER.has(str(z.get("action", {}).get("do", "")))):
			return
		_count(gestures, "键")
		_key(page, code)
		return
	if roll < 0.22 and str(page.main_id) != "" and not page.zone(page.main_id).is_empty() and not NEVER.has(str(page.zone(page.main_id).get("action", {}).get("do", ""))):
		_count(gestures, "主按钮")
		var p := _at(page.zone(page.main_id))
		_mouse(page, p, MOUSE_BUTTON_LEFT, true)
		_mouse(page, p, MOUSE_BUTTON_LEFT, false)
		return
	var a: Dictionary = zs[rng.randi() % zs.size()]
	if roll < 0.62:
		_count(gestures, "点")
		var p2 := _at(a)
		_mouse(page, p2, MOUSE_BUTTON_LEFT, true)
		_mouse(page, p2, MOUSE_BUTTON_LEFT, false)
		if rng.randf() < 0.25:
			_count(gestures, "连点")
			_mouse(page, p2, MOUSE_BUTTON_LEFT, true)
			_mouse(page, p2, MOUSE_BUTTON_LEFT, false)
	elif roll < 0.9:
		# 拖：按下、挪几步、松手；有时松在空处，有时不松（窗口失去焦点），有时拖到一半按个键
		var lifts := zs.filter(func(z: Dictionary) -> bool: return bool(z.get("lift", false)))
		if not lifts.is_empty():
			a = lifts[rng.randi() % lifts.size()]
		var b: Dictionary = zs[rng.randi() % zs.size()]
		var from := _at(a)
		var to := _at(b) if rng.randf() < 0.85 else Vector2(rng.randf_range(0, 1920), rng.randf_range(0, 1080))
		_count(gestures, "拖")
		_mouse(page, from, MOUSE_BUTTON_LEFT, true)
		for k in 4:
			_move(page, from.lerp(to, (k + 1) / 4.0))
		var end := rng.randf()
		if end < 0.08:
			_count(gestures, "拖着不松")
		elif end < 0.16:
			_count(gestures, "拖着按键")
			_key(page, KEYS[rng.randi() % 3])
			_mouse(page, to, MOUSE_BUTTON_LEFT, false)
		else:
			_mouse(page, to, MOUSE_BUTTON_LEFT, false)
	elif roll < 0.92:
		_count(gestures, "右键")
		_mouse(page, _at(a), MOUSE_BUTTON_RIGHT, true)
	else:
		_count(gestures, "点空处")
		var p3 := Vector2(rng.randf_range(0, 1920), rng.randf_range(0, 1080))
		_mouse(page, p3, MOUSE_BUTTON_LEFT, true)
		_mouse(page, p3, MOUSE_BUTTON_LEFT, false)


func _battle(page: Control) -> void:
	if not bool(page.ready_to_play):
		return
	var roll := rng.randf()
	if roll < 0.3:
		_count(gestures, "战斗放到头")
		page.seek_seconds(float(page.replay.score.duration))
	elif roll < 0.5:
		_count(gestures, "战斗按键")
		_key(page, BATTLE_KEYS[rng.randi() % BATTLE_KEYS.size()])
	elif roll < 0.62:
		_count(gestures, "战斗点继续")
		_mouse(page, HUD.OUTCOME_GO.get_center(), MOUSE_BUTTON_LEFT, true)
	elif roll < 0.8:
		_count(gestures, "战斗点按钮")
		var p := Vector2(rng.randf_range(300, 1700), rng.randf_range(960, 1075))
		_mouse(page, p, MOUSE_BUTTON_LEFT, true)
		_move(page, p + Vector2(rng.randf_range(-200, 200), 0))
		_mouse(page, p, MOUSE_BUTTON_LEFT, false)
	elif roll < 0.9:
		_count(gestures, "战斗乱点")
		_mouse(page, Vector2(rng.randf_range(0, 1920), rng.randf_range(0, 1080)), MOUSE_BUTTON_LEFT if rng.randf() < 0.8 else MOUSE_BUTTON_RIGHT, true)
	else:
		_count(gestures, "战斗跳着看")
		page.seek_seconds(float(page.replay.score.duration) * rng.randf())
		if rng.randf() < 0.5:
			page.play()


## 每一下以后都该成立的。
func _invariants(n: int) -> void:
	var s: Dictionary = m.state
	if s.is_empty():
		return
	var tag := "第 %d 下（第 %d 天 %s）" % [n, int(s.get("day", 0)), s.get("phase", "")]
	if int(s["money"]) < 0:
		problems.append("%s 钱是负的 %d" % [tag, int(s["money"])])
	var uids := {}
	for h in _all(s):
		var u := int(h.get("uid", 0))
		if u > 0 and uids.has(u):
			problems.append("%s 两件物品同一个编号 %d" % [tag, u])
		uids[u] = true
	var occ := {}
	for h in s["shelf"]:
		for k in RunShelf.cells_of(h):
			var c := int(h["cell"]) + k
			if c < 1 or c > RunRules.shelf_cells(s) or occ.has(c):
				problems.append("%s 第 %d 格摆得不对（%s）" % [tag, c, h["id"]])
			occ[c] = true
	if s["bag"].size() > RunRules.bag_cells(s):
		problems.append("%s 背包超了" % tag)


static func _all(s: Dictionary) -> Array:
	var out: Array = []
	for h in s.get("shelf", []) + s.get("bag", []):
		out.append(h)
		if h.get("inner") is Dictionary:
			out.append(h["inner"])
	for a in s.get("away", []):
		if a.get("item") is Dictionary:
			out.append(a["item"])
	return out


static func _ids(s: Dictionary) -> Array:
	var out: Array = _all(s).map(func(h: Dictionary) -> String: return str(h.get("id", "")))
	out.sort()
	return out


## 外壳每算完一下动作（成了的）：对照动作前后的状态，核守恒。
func _after_act(tag: String, r: Variant) -> void:
	if tag != "act" or not r is Dictionary or not bool(r.get("ok", false)):
		return
	var a: Dictionary = m._pending
	var what := str(a.get("do", ""))
	_count(acts, what)
	var was: Dictionary = last_state
	var now: Dictionary = r["state"]
	var shown: Dictionary = last_shown
	last_state = now
	_remember.call_deferred()
	if was.is_empty() or not was.has("shelf"):
		return
	var where := "%s（第 %d 天 %s）" % [JSON.stringify(a), int(was.get("day", 0)), was.get("phase", "")]
	var dm := int(now["money"]) - int(was["money"])
	var before := _ids(was)
	var after := _ids(now)
	if ORGANIZE.has(what):
		checks["organize"] += 1
		if dm != 0 or before != after:
			problems.append("整理 %s 以后东西变了：钱 %+d，物品 %d → %d 件" % [where, dm, before.size(), after.size()])
	elif what == "sell":
		checks["sell"] += 1
		var card := {}
		for c in shown.get("shelf", {}).get("items", []) + shown.get("bag", {}).get("items", []):
			if int(c.get("uid", 0)) == int(a.get("uid", 0)):
				card = c
		if after.size() > before.size() - 1 or after.size() < before.size() - 2:
			problems.append("卖 %s 以后物品 %d → %d 件" % [where, before.size(), after.size()])
		# 卖的那件里面装着东西、又没地方放时，里面那件也折了钱，这种不核价
		if not card.is_empty() and after.size() == before.size() - 1 and dm < int(card.get("sell", 0)):
			problems.append("卖 %s 卡上标 %d，只多了 %d" % [where, int(card.get("sell", 0)), dm])
	elif what == "buy" and not a.has("part") and str(was.get("phase", "")) == "shop":
		checks["buy"] += 1
		var goods: Array = shown.get("body", {}).get("goods", [])
		var i := int(a.get("i", -1))
		if after.size() != before.size() + 1:
			problems.append("买 %s 以后物品 %d → %d 件" % [where, before.size(), after.size()])
		if i >= 0 and i < goods.size() and str(shown.get("phase", "")) == "shop" and int(now.get("last_paid", -1)) != int(goods[i]["price"]):
			problems.append("买 %s 标价 %d，真付 %d" % [where, int(goods[i]["price"]), int(now.get("last_paid", -1))])
	elif what == "merge":
		checks["merge"] += 1
		if after.size() != before.size() - 1 or dm != 0:
			problems.append("合成 %s 以后物品 %d → %d 件，钱 %+d" % [where, before.size(), after.size(), dm])


func _remember() -> void:
	last_shown = m.shown
	last_state = m.state
