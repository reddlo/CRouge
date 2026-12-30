extends Control
## 主入口：开机、读档、把画面数据交给 Stage、把界面发来的动作交给 RunFlow（在后台线程算）、每次成功就存。
## 外壳自己的画面（标题、暂停、设置、见过的）也走同一条 view → acted 的路。
##
## 命令行（跟在 -- 后面）：
##   --autoplay           用画面上的真按钮自动打一局（见 autoplay.gd）
##   --shots <目录>        自动玩时每换一张画面截一张图
##   --seed <n>           新局的种子
##   --data <目录>         存档目录换成这里（测试用，不碰玩家存档）
##   --windowed           不按设置改窗口（截图和测试用）

const Store := preload("res://src/shell/store.gd")
const Prefs := preload("res://src/shell/prefs.gd")
const Stage := preload("res://src/shell/stage.gd")
const Worker := preload("res://src/shell/worker.gd")
const Guard := preload("res://src/shell/guard.gd")
const Crash := preload("res://src/shell/crash_panel.gd")
const Views := preload("res://src/shell/shell_views.gd")
const Args := preload("res://src/shell/args.gd")
const Sound := preload("res://src/shell/sound.gd")
const Dialog := preload("res://src/shell/dialog.gd")
const SeenMarks := preload("res://src/shell/seen_marks.gd")
const Warm := preload("res://src/shell/warm.gd")
const Lock := preload("res://src/shell/lock.gd")
const Guide := preload("res://src/shell/guide.gd")

## 第一局只开图齐了的四族（统筹 2026-12-26 定）。
const FIRST_FAMS := ["滚", "摞", "溢", "憋"]

signal view_shown(view: Dictionary)

var args: Dictionary = {}
var store: Store
var prefs: Dictionary = {}
var meta: Dictionary = {}
var state: Dictionary = {}
var overlays: Array[String] = []
var lesson: Dictionary = {}   # 开场小课正开着：{"then": "run"|"title", "n": 第几次}
var _lessons: int = 0
var shown: Dictionary = {}
var boot_ms: int = 0
var boot: Dictionary = {}  # 启动各段的时刻（引擎开始计时以来的毫秒）
var guard := Guard.new()
var stage: Stage
var worker: Worker
var crash: Crash
var sound: Sound
var dialog: Dialog
var lock: Lock
var _on_choice: Callable
var _pending: Dictionary = {}
var _gen: int = 0  # 每换一次 state 加一；旧的预览 Callable 一看对不上就不算


func _init() -> void:
	guard.install()


func _ready() -> void:
	boot["ready"] = Time.get_ticks_msec()
	_window_icon()
	args = Args.parse(OS.get_cmdline_user_args())
	RunData.only_art = bool(ProjectSettings.get_setting("heavyend/only_art", false))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	await get_tree().process_frame
	_boot()


## 窗口左上角和任务栏的图标：提手。用 assets/icon/handle-window.ico（只放 16 到 64 五档，tools/export/make_window_icon.py 生成），
## 小图标、大图标各取合适的一档，不靠缩一张 512 的图。.ico 不是资源，先拷到用户目录再交给系统。
## 拿不到 .ico 时退回 512 的 PNG。
func _window_icon() -> void:
	if DisplayServer.get_name() == "headless":
		return
	const ICO := "res://assets/icon/handle-window.ico"
	const PNG := "res://assets/icon/handle-512.png"
	if FileAccess.file_exists(ICO):
		var bytes := FileAccess.get_file_as_bytes(ICO)
		DirAccess.make_dir_recursive_absolute(RunSave.home())
		var dst := RunSave.home().path_join("handle.ico")
		var f := FileAccess.open(dst, FileAccess.WRITE)
		if f != null and f.store_buffer(bytes):
			f.close()
			DisplayServer.set_native_icon(ProjectSettings.globalize_path(dst))
			return
	if ResourceLoader.exists(PNG):
		var tex: Texture2D = load(PNG)
		if tex != null:
			DisplayServer.set_icon(tex.get_image())


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color", Color.WHITE)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	stage = Stage.new()
	stage.acted.connect(on_action)
	add_child(stage)
	sound = Sound.new()
	add_child(sound)
	stage.battle_shown.connect(sound.attach_battle)
	worker = Worker.new()
	worker.done.connect(_on_done)
	add_child(worker)
	dialog = Dialog.new()
	dialog.chosen.connect(func(i: int) -> void:
		var f := _on_choice
		_on_choice = Callable()
		if f.is_valid():
			f.call(i))
	add_child(dialog)
	crash = Crash.new()
	crash.to_title.connect(_crash_title)
	crash.dismissed.connect(func() -> void: crash.hide())
	add_child(crash)


func _boot() -> void:
	store = Store.new(str(args.get("data", RunSave.home())))
	guard.data_dir = store.dir   # 崩溃日志跟存档走（带 --data 的写进那个目录的 logs/）
	lock = Lock.new(store.dir)
	if not lock.take():
		_on_choice = func(_i: int) -> void: get_tree().quit()
		dialog.ask("The game is already running. Only one window can use a save, so this one will close.", ["OK"])
		return
	boot["frame1"] = Time.get_ticks_msec()
	WorkerThreadPool.add_task(ArtDerived.load_now, false, "shell:derived")   # 图上的外框、轮廓（打包前算好的）后台读进来
	var data: Dictionary = RunData.get_all()  # 数据表在主线程读一次，后台线程只读不写
	stage.catalog = RunData.items()
	boot["data"] = Time.get_ticks_msec()
	if not RunData.errors.is_empty():
		_fatal("Error in the game data:\n" + "\n".join(RunData.errors.slice(0, 8)))
	prefs = store.load_settings()
	Prefs.apply(prefs, args.has("windowed"))
	sound.volumes(prefs)
	meta = store.load_meta()
	if args.has("fresh"):
		store.clear_all()
		meta = store.load_meta()
	_check_run_file()   # 先看读不读得出来（_settle_pending 读坏档时会把它挪开，挪了就看不出来了）
	_settle_pending()
	# 场景大图是 BC7 导入的。显卡不认 BC7 时，引擎在上传时自己解成 RGBA 再传（多占显存，不会黑图），这里只记一笔。
	if DisplayServer.get_name() != "headless" and not RenderingServer.has_os_feature("bptc"):
		push_warning("外壳：显卡不支持 BC7，场景大图由引擎解压后上传")
	if not PackedArt.missing().is_empty():
		push_error("外壳：包里没有场景和界面的图（出包漏了 pack_art）：%s" % "、".join(PackedArt.missing()))
	boot_ms = Time.get_ticks_msec()
	print("SHELL_BOOT_MS %d items=%d" % [boot_ms, (data.get("items", {}) as Dictionary).size()])
	if args.has("autoplay"):
		var bot: Node = load("res://src/shell/autoplay.gd").new()
		add_child(bot)
		bot.call("start", self)
	refresh()
	boot["shown"] = Time.get_ticks_msec()
	_title_drawn.call_deferred()


## 标题真画出来的那一刻；--quit-at-title 时量完就退（冷启动测量用）。
func _title_drawn() -> void:
	await RenderingServer.frame_post_draw
	boot["drawn"] = Time.get_ticks_msec()
	boot["unix_ms"] = int(Time.get_unix_time_from_system() * 1000.0)   # 跟外面量的「双击那一刻」对得上（tests/shell 的冷启动测量用）
	boot["static_mib"] = snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1)
	boot["video_mib"] = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)
	boot["texture_mib"] = snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1)
	print("SHELL_BOOT " + JSON.stringify(boot))
	Warm.enabled = not args.has("no-warm")
	Warm.scenes = not args.has("no-warm-scenes")
	Warm.people = not args.has("no-warm-people")
	if not args.has("no-prebuild"):
		stage.warm()   # 标题画出来以后再在空闲里备各页，不拖慢开机
	if args.has("quit-at-title"):
		for i: int in 3:
			await get_tree().process_frame
		get_tree().quit()


func _process(_delta: float) -> void:
	var fresh := guard.poll()
	var bad: Array[Dictionary] = []
	for e: Dictionary in fresh:
		if Guard.fatal(e):
			bad.append(e)
	if not bad.is_empty() and not crash.visible:
		var path := guard.write_report(bad, {"phase": shown.get("phase", ""), "overlays": overlays,
			"day": state.get("day", 0), "step": state.get("step", 0)})
		crash.open(path, not state.is_empty())
		print("SHELL_CRASH_PANEL %s" % path)


## 现在该给玩家看的那一张。
func current_view() -> Dictionary:
	var _c := FrameCost.begin()
	var _r = _current_view_raw()
	FrameCost.add("算画面", _c)
	return _r

func _current_view_raw() -> Dictionary:
	if not lesson.is_empty():
		return Views.lesson(self)
	if not overlays.is_empty():
		return Views.overlay(overlays.back(), self)
	if state.is_empty():
		return Views.title(self)
	# 动作在后台线程算完时顺手把下一页的画面也算好了（_act_and_view）：主线程不再当场算
	var v: Dictionary = _prepared.view if is_same(_prepared.get("state"), state) and not (_prepared.view as Dictionary).is_empty() else RunFlow.view(state)
	_prepared = {}
	_add_guide(v)
	v["preview"] = preview_for(state)
	var phase := str(v.get("phase", ""))
	if phase in ["battle", "result"]:
		var now: Dictionary = state.get("now", {})
		v["shell"] = {"winner": int(now.get("sum", {}).get("winner", -9))}
		if phase == "result":
			v["shell"]["battle"] = {"me": now.get("me", {}), "foe": now.get("foe", {}), "opts": now.get("opts", {})}
	return v


## 第一局的逐步提示（23-tutorial 第二节）：这一局带着引导状态、玩家没点过 Skip，就把此刻该出的那一条放进画面数据。
## 骨架算画面时不管它（RunFlow 不认识引导），在这里另加。
func _add_guide(v: Dictionary) -> void:
	v.erase("guide")
	v.erase("guide_on")
	if guide_live():
		v["guide_on"] = true   # 界面据此报「看过对手了、开过委托单了」，没亮着哪一条也报
	if guide_live() and not worker.busy():
		var h := Guide.hint(state)
		if not h.is_empty():
			v["guide"] = h


## 这一局此刻出不出提示。
func guide_live() -> bool:
	return Guide.on(state) and tips_on()


## 设置里的 Tips 开着（旧设置里点过 Skip 的算关）。
func tips_on() -> bool:
	return bool(prefs.get("tips", true)) and not bool(prefs.get("guide_done", false))


## 提示关过又在设置里打开：这一局要是没带引导状态（关着的时候开的局），从当天补上。
func tips_changed() -> void:
	if tips_on() and not state.is_empty() and not state.get("guide") is Dictionary and guide_wanted():
		state["guide"] = Guide.fresh(int(state.get("day", 1)), meta.get("guide", []) if meta.get("guide") is Array else [])
	if tips_on() and Guide.on(state) == false and state.get("guide") is Dictionary:
		state["guide"].erase("off")


## 新开的局、接着打的旧局要不要带引导：只在第一局（还没打完过一局），没点过 Skip；自动玩和测试默认不带（--guide 可以硬开）。
func guide_wanted() -> bool:
	if args.has("guide"):
		return true
	return int(meta.get("runs", 0)) == 0 and tips_on() \
		and not args.has("no-first") and not args.has("autoplay")


## 界面报来「这一条做到了」（看过对手、开过委托单、点了说明上的 OK）。
func guide_seen(id: String, redraw: bool, what: String = "") -> void:
	if not guide_live():
		return
	var closed := Guide.close(state, id, "seen") if id != "" else false
	if what != "":
		closed = Guide.saw(state, what) or closed
	if not closed:
		return
	_guide_keep()
	store.save_run(state)
	if redraw:
		refresh()
		return
	# 不整页重画（会把玩家刚打开的那一层关掉）：只把下一条提示递给这一页，那一层关上以后它自己亮出来
	var next := Guide.hint(state) if not worker.busy() else {}
	shown.erase("guide")
	if not next.is_empty():
		shown["guide"] = next
	var page: Control = stage.page()
	if page != null and page.has_method("set_guide"):
		page.call("set_guide", next)


## 真做到的那几条记进跨局记录：这一局没打完又重开，做到过的不再教。
func _guide_keep() -> void:
	var have: Array = meta.get("guide", []) if meta.get("guide") is Array else []
	var grown: Array = have.duplicate()
	for id: Variant in Guide.learned(state):
		if not grown.has(id):
			grown.append(id)
	if grown.size() != have.size():
		meta["guide"] = grown
		store.save_meta(meta)


## 预览（契约四 2.3）：界面拿到的是绑好当前 state 的 Callable，签名 preview(action) -> Dictionary，界面不碰 state。
## state 一换（_gen 变了），旧的 Callable 不再算，回一句「画面已经变了」。骨架线的 RunFlow.preview 没到时回不成立。
func preview_for(snap: Dictionary) -> Callable:
	_gen += 1
	var gen := _gen
	var flow: Script = load("res://src/run/run_flow.gd")
	var has := flow.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "preview")
	return func(action: Dictionary) -> Dictionary:
		if gen != _gen:
			return {"ok": false, "error": "The screen changed. Look again."}
		if worker != null and worker.busy():
			# 后台线程正在算上一下（会打战斗、编物品表的缓存）；这时在主线程再算预览，两边同时写同一批缓存（深查 8）
			return {"ok": false, "error": "Working on it. One moment."}
		if not has:
			return {"ok": false, "error": "No preview right now"}
		return flow.call("preview", snap, action)


## 后台线程里：算动作，成了就接着算下一页的画面、读好那一页要用的图（主线程拿来就画）。
var _prepared: Dictionary = {}
var _warm_hold: Array = []
var _title_hold: Array = []

## 下一页要用、还没读过的图（后台线程列好的路径），主线程分几帧读好再换页：每帧最多读 8 毫秒，
## 读的时候上一页照常画，换页那一帧不再当场读图。读过的（引擎缓存里有）一下就拿到。
var _loading := false

func _load_then_refresh(paths: Array) -> void:
	_loading = true
	var list: Array = []
	var t0 := Time.get_ticks_msec()
	for p: Variant in paths:
		if not p is String:
			continue
		if Time.get_ticks_msec() - t0 > 8:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
		# 走界面自己的读图入口：物品图那边还要补 mipmap、进它的缓存，这些也放在这几帧里做完
		var t: Resource = ItemArt.portrait(p) if p.contains("/characters/") else (ItemArt.scene(p) if p.contains("/scenes/") else ItemArt.texture(p))
		if t != null:
			list.append(t)
	_hold_warm(list)
	_loading = false
	refresh()

## 读好的图：画出来以后界面自己的缓存就接手了，过两帧放掉（没画到的不白占显存）。
## 结局页顺带读好的标题三层另外收着，回到标题、开了新局再放。
func _hold_warm(list: Array) -> void:
	_warm_hold = list
	for t: Variant in list:
		if t is Texture2D and (t as Texture2D).resource_path.contains("/scenes/title"):
			_title_hold.append(t)
	if str(state.get("phase", "")) != "end" and not state.is_empty():
		_title_hold.clear()
	_drop_warm.call_deferred(list)

func _drop_warm(list: Array) -> void:
	for i: int in 2:
		await get_tree().process_frame
	if _warm_hold == list:
		if args.has("warm-audit"):
			# 先读了却没人用的图（只剩这里拿着）：长跑时看先读得准不准
			for t: Variant in list:
				if t is Resource and (t as Resource).get_reference_count() <= 3:
					print("WARM_UNUSED %s" % (t as Resource).resource_path)
		_warm_hold = []

## 离开战斗页时把玩家最后选的倍速记进设置，下一场照用（第七轮试玩：每场都要重点一次 4 倍）。
func remember_speed() -> void:
	var page: Variant = stage.page() if stage != null else null
	if page == null or not page.has_method("set_speed") or page.get("speed") == null:
		return
	var now := float(page.get("speed"))
	if now in [0.5, 1.0, 2.0, 4.0] and not is_equal_approx(now, Prefs.battle_speed(prefs)):
		prefs["battle_speed"] = now
		store.save_settings(prefs)

static func _act_and_view(before: Dictionary, a: Dictionary, settings: Dictionary = {}, catalog: Variant = null) -> Dictionary:
	var r: Dictionary = RunFlow.act(before, a)
	if bool(r.get("ok", false)) and r.get("state") is Dictionary:
		var v: Dictionary = RunFlow.view(r.state)
		r["view"] = v
		r["warm"] = Warm.textures(v)
		if str(v.get("phase", "")) == "battle" and catalog != null:
			var seen: Dictionary = v.duplicate()
			seen["settings"] = settings
			r["battle_prep"] = Stage.prepare(seen, catalog)   # 战斗日志和谱也在后台排好
	return r


func refresh() -> void:
	remember_speed()
	var v := current_view()
	v["settings"] = Prefs.for_view(prefs)
	_end_next(v)
	# 图鉴「木板和配件」：见过的记进跨局记录（存不成不碍事，下回见到再记）
	if SeenMarks.merge(meta,SeenMarks.collect(v)):
		store.save_meta(meta)
	shown = v
	guard.note("show %s" % v.get("phase", ""))
	stage.show_view(v)
	sound.on_view(v, stage.page())
	for err: String in store.take_errors():
		stage.show_error(err)
		dialog.say(err, 6.0)
	view_shown.emit(v)


## 第五轮 17：结局页写清下一局有什么新东西——开了哪一档难度、那一档加了什么规则，还有几个结局、几件物品没见过。
func _end_next(v: Dictionary) -> void:
	if str(v.get("phase", "")) != "end" or not (v.get("body") is Dictionary) or state.is_empty():
		return
	var now: Dictionary = state.get("now", {})
	var won := bool(now.get("won", false))
	var ranks: Array = RunData.get_all().get("ranks", [])
	var open_before := int(meta.get("rank_open", 0))
	var open_after := maxi(open_before, int(state.get("rank", 0)) + 1) if won else open_before
	open_after = mini(open_after, RunRules.rank_max())
	var endings: Array = (meta.get("endings", []) as Array).duplicate()
	var kind := str(now.get("ending", ""))
	if kind != "" and not endings.has(kind):
		endings.append(kind)
	var next := {"endings_seen": endings.size(), "endings_all": RunEnd.SCENE_OF.size(),
		"items_seen": seen_items(), "items_all": RunData.items().size()}
	if open_after > open_before and open_after < ranks.size():
		next["rank"] = open_after
		next["rank_text"] = str(ranks[open_after].get("text", ""))
		next["rank_max"] = RunRules.rank_max()
	# 重玩 3：没见过的结局留一句线索，一局换一句
	var hs: Array = RunEnd.hints(endings)
	if not hs.is_empty():
		next["hint"] = hs[int(meta.get("runs", 0)) % hs.size()]
	# 重玩 2：没解锁的开局各差多少（最近的排第一），这一局刚解锁了哪种
	var rows: Array = RunSave.unlock_rows(meta, state)
	var key := "%d-%d" % [int(state.get("seed", 0)), int(state.get("run_no", 0))]
	var fresh: Array = []
	if (meta.get("merged", []) as Array).has(key):
		fresh = meta.get("unlocked_new", [])
	elif bool(now.get("done", false)) or str(now.get("ending", "")) != "" or not won:
		fresh = (RunSave.merge_meta(meta, _with_end(state)).get("unlocked_new", []) as Array)
		rows = rows.filter(func(r: Dictionary) -> bool: return not fresh.has(str(r["id"])))
	next["unlocks"] = rows
	next["unlocked_now"] = RunSys.handles().filter(func(h: Dictionary) -> bool: return fresh.has(str(h["id"]))).map(func(h: Dictionary) -> String: return str(h["name"]))
	v["body"]["next"] = next


## 还没走完结局那一步的局：照结算时的样子补一份账，只用来预先算「这一局会解锁什么」，不存。
func _with_end(s: Dictionary) -> Dictionary:
	var d: Dictionary = s.get("meta_delta", {}) if s.get("meta_delta") is Dictionary else {}
	if d.get("end") is Dictionary:
		return s
	var copy: Dictionary = s.duplicate(true)
	var now: Dictionary = copy.get("now", {})
	copy["meta_delta"]["end"] = {"kind": str(now.get("ending", "先住下")), "handle": str(copy.get("handle", "plain")), "rank": int(copy.get("rank", 0)),
		"won": bool(now.get("won", false)), "day": int(copy.get("day", 0)), "high": int(copy.get("high", 0)), "run": int(copy.get("run_no", 0)),
		"scraps": int(copy.get("scraps", 0)), "counts": RunSave.run_counts(copy), "ransom": false}
	return copy


## 见过几件物品（图鉴和结局页同一个数）。
func seen_items() -> int:
	return SeenMarks.seen_items(meta).size()


func busy() -> bool:
	return worker.busy() or _loading


func on_action(a: Dictionary) -> void:
	guard.note("act %s" % JSON.stringify(a))
	if args.has("verbose"):
		print("SHELL act %s busy=%s" % [JSON.stringify(a), worker.busy()])
	if busy():
		if str(a.get("do", "")) == "pause":
			stage.release_overlay()  # 战斗画面按 Esc 时自己先当成被盖住了；这一下没收，得告诉它没盖（深查 2）
		return  # 上一下还在算（或下一页的图还在读），这一下不收
	var what := str(a.get("do", ""))
	if Views.handles(what, self):
		if what != "guide_seen":
			sound.on_page_turn()
		Views.shell_act(what, a, self)
		return
	if state.is_empty():
		return
	if _run_over() and what in ["next", "choose", "pick"]:
		to_title()
		return
	var before: Dictionary = state
	_pending = a
	var settings: Dictionary = Prefs.for_view(prefs)
	var catalog: Variant = stage.catalog
	worker.start("act", func() -> Dictionary: return _act_and_view(before, a, settings, catalog))


func _on_done(tag: String, r: Variant) -> void:
	if tag == "open" and r is Dictionary:
		state = r.state
		_prepared = {"state": state, "view": r.view}
		if bool(r.get("save", false)):
			store.save_run(state)
		_load_then_refresh(r.get("warm", []))
		return
	if tag != "act" or not r is Dictionary:
		return
	sound.on_act(_pending, bool(r.get("ok", false)))
	if not bool(r.get("ok", false)):
		stage.show_error(str(r.get("error", "You can't do that")))
		return
	var bad := RunSave.validate_run(r.state if r.get("state") is Dictionary else {})
	if bad != "":
		_refuse(bad)  # 审查外壳 0：发行包里脚本出错不报，坏状态不许换上去、不许存
		return
	var was := str(state.get("phase", ""))
	var before: Dictionary = state
	state = r.state
	if guide_live() and Guide.after(before, _pending, state):
		_guide_keep()
	_prepared = {"state": state, "view": r.get("view", {})}
	if r.get("battle_prep") is Dictionary:
		stage.prime(r.battle_prep)
	if was == "handle" and str(state.phase) != "handle" and int(meta.get("runs", 0)) == 0:
		state["fams"] = FIRST_FAMS.duplicate()
	if _run_over():
		sound.run_over(str(state.get("now", {}).get("ending", "")) == "动了一下")
		_settle_run()
	else:
		store.save_run(state)
	# 结果那一步一律停下来（第六轮试玩一 3：晚上那场原来直接走过结果那一步，4 倍速时胜负一闪就到收入页）：
	# 战斗画面盖上胜负、拿到什么、还能输几次，等玩家点「继续」才往下走，几倍速都一样。
	_load_then_refresh(r.get("warm", []))


func _refuse(why: String) -> void:
	push_warning("外壳：动作算出来的状态不对（%s），没换上、没存" % why)
	var path := guard.write_report([{"text": "Bad result from an action: " + why, "stack": ""}],
		{"phase": shown.get("phase", ""), "action": _pending})
	crash.open(path, true)


func _run_over() -> bool:
	return str(state.get("phase", "")) == "end" and bool(state.get("now", {}).get("done", false))


## 一局打完并进跨局记录（审查外壳 7）：记录存成了才删这一局；没存成就把打完的局留在盘上，
## 下次开机（_settle_pending）再并一次。用「种子-第几局」做记号，不会并两遍。
func _settle_run() -> void:
	var key := "%d-%d" % [int(state.get("seed", 0)), int(state.get("run_no", 0))]
	var merged: Array = meta.get("merged", [])
	if not merged.has(key):
		var m2: Dictionary = RunSave.merge_meta(meta, state)
		m2["merged"] = (merged + [key]).slice(-50)
		if not store.save_meta(m2):
			store.save_run(state)
			dialog.say("Couldn't save this run's result. The run is kept and will save next time.", 8.0)
			return
		meta = m2
	store.clear_run()


## 开机时上一局的存档读不出来（截断、写坏，也没有能用的备份）：坏的那份已另存（read_json 挪开），
## 在标题上说一句，不然玩家只看到「继续」没了、不知道为什么。读得出来或读了备份的，由「继续」时那句提示说。
func _check_run_file() -> void:
	var path := RunSave.run_path(store.dir)
	if not FileAccess.file_exists(path):
		return
	var r: Dictionary = RunSave.read_json(path)
	if not r.ok and str(r.get("error", "")) != "":
		var why := str(r.error)
		dialog.say("Your last save is broken, so you can't continue. Start a new run. (%s)" % why.trim_suffix("."), 10.0)


## 开机时看看盘上有没有打完了却没并进记录的局。
func _settle_pending() -> void:
	var peek: Dictionary = RunSave.read_json(RunSave.run_path(store.dir)).data
	if str(peek.get("phase", "")) == "end" and bool(peek.get("now", {}).get("done", false)):
		state = peek
		_settle_run()
		state = {}


## 点了「新的一局」（旧的那局已经问过、收好了）：小课没上过就先上小课，上完再真开局。
func begin_new() -> void:
	if Views.wants_lesson(self):
		start_lesson("run")
	else:
		new_run()


func start_lesson(then: String) -> void:
	_lessons += 1
	lesson = {"then": then, "n": _lessons}
	state = {}
	overlays.clear()
	refresh()


## 小课上完或跳过：记下来（以后不再自己冒出来），该开局的开局，该回标题的回标题。
func end_lesson() -> void:
	if lesson.is_empty():
		return
	var then := str(lesson.get("then", "run"))
	lesson = {}
	prefs["lesson_done"] = true
	store.save_settings(prefs)
	if then == "run":
		new_run()
	else:
		refresh()


func new_run() -> void:
	var seed := int(Time.get_unix_time_from_system() * 1000.0 + Time.get_ticks_usec())
	if args.has("seed"):
		# --seed 只定第一局；之后每局加上打完的局数，第二局不会跟第一局一模一样
		seed = int(args["seed"]) + int(meta.get("runs", 0))
	# 开局和头一页的画面在后台线程算（主线程点下去那一帧不卡），算完在 _on_done 换上、存盘、画
	var m0: Dictionary = meta
	var with_guide := guide_wanted()
	var learned: Array = (meta.get("guide", []) as Array).duplicate() if meta.get("guide") is Array else []
	overlays.clear()
	worker.start("open", func() -> Dictionary:
		var s := RunFlow.new_run(seed, "", 0, m0)
		if with_guide:
			s["guide"] = Guide.fresh(1, learned)
		var v := RunFlow.view(s)
		return {"state": s, "view": v, "warm": Warm.textures(v), "save": true})


## 有局在打时点「新的一局」先问一句（审查外壳 6，统筹定）。
func ask_new() -> void:
	_settle_pending()  # 打完了、记录当时没存上的那一局先补并，别当成没打完的局收走（深查 7）
	var peek: Dictionary = RunSave.read_json(RunSave.run_path(store.dir)).data
	if peek.is_empty():
		begin_new()
		return
	_on_choice = func(i: int) -> void:
		if i == 0:
			continue_run()
		else:
			store.archive_run()
			begin_new()
	dialog.ask("You have an unfinished run (day %d, %s). A new game ends it, but a copy is kept." % [
		int(peek.get("day", 0)), Plural.of(int(peek.get("high", 0)), "loss", "losses")], ["Continue run", "New game"])


func continue_run() -> void:
	_settle_pending()
	var loaded: Dictionary = store.load_run()
	overlays.clear()
	if loaded.is_empty():
		state = {}
		refresh()
		return
	if not loaded.get("guide") is Dictionary and guide_wanted():
		# 旧存档没有引导状态：从当天算起，前几天的当作学过（不在第 4 天冒出第 1 天的提示）
		loaded["guide"] = Guide.fresh(int(loaded.get("day", 1)), meta.get("guide", []) if meta.get("guide") is Array else [])
	worker.start("open", func() -> Dictionary:
		var v := RunFlow.view(loaded)
		return {"state": loaded, "view": v, "warm": Warm.textures(v), "save": false})


## 存好回标题；没存成就留在原地问（审查外壳 7）。
func to_title() -> void:
	if not _run_over() and not store.save_run(state):
		_ask_unsaved(func() -> void:
			state = {}
			overlays.clear()
			refresh(), to_title)
		return
	state = {}
	overlays.clear()
	refresh()


func quit_game() -> void:
	if not state.is_empty() and not _run_over() and not store.save_run(state):
		_ask_unsaved(_really_quit, quit_game)
		return
	_really_quit()


func _really_quit() -> void:
	store.save_settings(prefs)
	if lock != null:
		lock.release()
	get_tree().quit()


func _ask_unsaved(give_up: Callable, retry: Callable) -> void:
	var errs: Array = store.take_errors()
	_on_choice = func(i: int) -> void:
		if i == 0:
			retry.call()
		else:
			give_up.call()
	dialog.ask("Save failed: %s" % (" ".join(errs) if not errs.is_empty() else "unknown reason"), ["Retry", "Don't save"])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and store != null:
		if not state.is_empty() and not _run_over():
			store.save_run(state)
		if lock != null:
			lock.release()


func _crash_title() -> void:
	crash.hide()
	lesson = {}
	state = {}
	overlays.clear()
	refresh()


func _fatal(why: String) -> void:
	push_error(why)
