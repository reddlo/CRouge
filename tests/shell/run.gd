extends SceneTree
## 外壳的 headless 测试，一条命令出结果：
##   godot --headless --path . -s res://tests/shell/run.gd
## 整局自动玩另跑（要几十秒）：godot --headless --path . -- --autoplay --windowed --data <临时目录> --fresh

const Args := preload("res://src/shell/args.gd")
const Store := preload("res://src/shell/store.gd")
const Placeholder := preload("res://src/shell/placeholder.gd")
const Guard := preload("res://src/shell/guard.gd")
const Probe := preload("res://src/shell/probe.gd")
const Views := preload("res://src/shell/shell_views.gd")

var fails: Array[String] = []
var count: int = 0


## --only=guide 只跑开场小课和逐步提示那两组（要真等战斗放完，一分钟上下）；--skip=guide 跑其余的。不带参数全跑。
func _part(name: String) -> bool:
	var a: Dictionary = Args.parse(OS.get_cmdline_user_args())
	if a.has("only"):
		return str(a["only"]) == name
	return str(a.get("skip", "")) != name


func _initialize() -> void:
	if not _part("shell"):
		_async.call_deferred()
		return
	t_args()
	t_settings()
	t_settings_broken()
	t_clear_all()
	t_migrate()
	t_placeholder()
	t_guard()
	t_missing_art()
	t_probe()
	t_views()
	t_main_scene()
	t_preview()
	load("res://tests/shell/t_save.gd").new(self).all()
	load("res://tests/shell/t_hand.gd").new(self).all()
	_async.call_deferred()


## 要进场景树、要等帧的测试（主入口的流程）放在这里。
func _async() -> void:
	if _part("shell"):
		await load("res://tests/shell/t_flow.gd").new(self).all()
	if _part("guide"):
		await load("res://tests/shell/t_lesson.gd").new(self).all()
		await load("res://tests/shell/t_guide.gd").new(self).all()
	_wipe(ProjectSettings.globalize_path(TMP_ROOT))   # 跑完把这一次的临时目录删掉
	for f: String in fails:
		print("失败：", f)
	print("外壳测试 %d 条，失败 %d 条" % [count, fails.size()])
	quit(1 if not fails.is_empty() else 0)


func ok(cond: bool, what: String) -> void:
	count += 1
	if not cond:
		fails.append(what)


## 临时存档目录都放在 user://dev/tmp/shell-test/ 下（编辑器引擎的用户目录），跑完整个删掉；
## 以前直接放 user:// 根，在 %APPDATA%\HeavyEnd\ 下攒了六千多个 shell-test-* 目录。
const TMP_ROOT := "user://dev/tmp/shell-test/"

func temp_dir(tag: String) -> String:
	var d := TMP_ROOT.path_join("%s-%d" % [tag, Time.get_ticks_usec()])+"/"
	DirAccess.make_dir_recursive_absolute(d)
	return d


static func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_wipe(path.path_join(sub))
	for f: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


func t_args() -> void:
	var a := Args.parse(PackedStringArray(["--autoplay", "--seed", "7", "--shots=x/y", "--windowed"]))
	ok(a.get("autoplay") == true, "单独的开关是 true")
	ok(a.get("seed") == "7", "带值的参数")
	ok(a.get("shots") == "x/y", "等号写法")
	ok(a.get("windowed") == true, "最后一个开关")


func t_settings() -> void:
	var s := Store.new(temp_dir("set"))
	var p := s.load_settings()
	ok(p == Store.DEFAULTS, "没有设置文件时用默认")
	p["master"] = 33
	p["large"] = true
	p["window"] = 2
	s.save_settings(p)
	var back := s.load_settings()
	ok(back.master == 33 and back.large == true and back.window == 2, "设置存了再读一样")
	ok(typeof(back.master) == TYPE_INT and typeof(back.large) == TYPE_BOOL, "类型按默认值还原")
	ok(s.take_errors().is_empty(), "正常读写不报错")


func t_settings_broken() -> void:
	var dir := temp_dir("broken")
	var f := FileAccess.open(dir.path_join("settings.json"), FileAccess.WRITE)
	f.store_string("{这不是 JSON")
	f.close()
	var s := Store.new(dir)
	var p := s.load_settings()
	ok(p == Store.DEFAULTS, "坏的设置文件退回默认")
	ok(FileAccess.file_exists(dir.path_join("settings.json.broken")), "坏文件另存一份，不删")
	ok(s.take_errors().size() == 1, "坏文件给一句人话")


func t_clear_all() -> void:
	var dir := temp_dir("clear")
	var s := Store.new(dir)
	s.save_run({"v": 1, "phase": "map"})
	s.save_meta(RunSave.new_meta())
	ok(s.has_run(), "存了一局就有一局")
	s.clear_all()
	ok(not s.has_run(), "清掉以后没有一局")
	ok(FileAccess.file_exists(RunSave.run_path(dir) + ".cleared"), "清之前留一份")


func t_migrate() -> void:
	var M: Script = load("res://src/shell/migrate.gd")
	var st := {"shelf": [{"id": "jiu", "inner": {"id": "gundan"}, "mouth": {"from": "jiu"}}], "tonight": {"items": [{"id": "jiu"}]}}
	M._rename_deep(st, {"jiu": "xin"})
	ok(st.shelf[0].id == "xin" and st.shelf[0].mouth.from == "xin" and st.tonight.items[0].id == "xin", "改过名的编号在整份存档里都换掉")
	var s := RunFlow.new_run(4, "plain", 0, {})
	ok(M.run(s.duplicate(true), RunData.items()) == "", "这一版的新局能接")
	var bad := s.duplicate(true)
	bad.shelf[0]["id"] = "shalou"
	ok(str(M.run(bad, RunData.items())).contains("shalou"), "自己架上有已删物品要说出来")
	ok(Store.renamed().has("shalou"), "对照表读得到")


func t_placeholder() -> void:
	var v := {"phase": "map", "can": ["go"], "body": {"options": [{"name": "甲"}, {"name": "乙"}]}}
	var acts := Placeholder.actions(v)
	ok(acts.size() == 2 and acts[1].action.do == "go" and acts[1].action.i == 1, "路口占位给每个去处一个按钮")
	var r := {"phase": "result", "can": ["next", "retry"], "body": {}}
	ok(Placeholder.actions(r).any(func(x: Dictionary) -> bool: return x.action.do == "next"), "战后占位能接着走")


func t_guard() -> void:
	ok(Guard.fatal({"type": Logger.ERROR_TYPE_SCRIPT, "file": "res://x.gd"}), "脚本错误算出错")
	ok(not Guard.fatal({"type": Logger.ERROR_TYPE_ERROR, "file": "res://src/run/x.gd"}), "push_error 不弹面板")
	var g := Guard.new()
	g.note("测试")
	var path := g.write_report([{"text": "假的错", "stack": ""}], {"phase": "map"})
	ok(path != "" and FileAccess.file_exists(path), "出错日志写得出来")
	if path != "":
		ok(FileAccess.get_file_as_string(path).contains("假的错"), "日志里有错误原文")


## 12-28 试玩副本漏了场景和界面图的打包，一条报错都没有：开机要查得出来。
func t_missing_art() -> void:
	ok(PackedArt.missing().is_empty(), "必用的场景和界面图都在：%s" % "、".join(PackedArt.missing()))
	ok(PackedArt.missing(["res://assets/art/ui/v3/no-such.png"]).size() == 1, "缺图查得出来")


func t_probe() -> void:
	var st := Probe.stats(PackedFloat32Array([1, 2, 3, 4, 100]))
	ok(st.n == 5 and st.max == 100.0 and st.p50 == 3.0, "帧时间分位数")


func t_views() -> void:
	var fake := FakeMain.new()
	var t := Views.title(fake)
	ok(t.phase == "title" and t.body.has_save == false and t.body.first == true, "第一次打开：标题带 first（点 New run 先上小课）")
	fake.prefs["lesson_done"] = true
	ok(Views.title(fake).body.first == false, "小课上过了：不带 first")
	fake.prefs["lesson_done"] = false
	fake.meta["runs"] = 3
	ok(Views.title(fake).body.first == true, "打过几局、小课没上过：照样带 first")
	fake.args["no-first"] = true
	ok(Views.title(fake).body.first == false, "--no-first：不上小课")
	fake.args.erase("no-first")
	fake.meta["runs"] = 0
	var p := Views.overlay("pause", fake)
	ok(p.phase == "pause" and p.can.has("title"), "暂停单能回标题")
	var s := Views.overlay("settings", fake)
	ok(s.body.has("master") and s.body.has("vsync"), "设置页带全部设置")
	ok(Views.handles("new", fake) and not Views.handles("go", fake), "外壳只接自己的动作")
	ok(not Views.handles("back", fake), "没有外壳画面时 back 不归外壳")
	fake.free()


func t_main_scene() -> void:
	var path := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	ok(path == "res://src/shell/main.tscn", "主场景指向外壳")
	var packed: PackedScene = load(path)
	ok(packed != null and packed.can_instantiate(), "主场景能实例化")


## 预览：买一件以后再预览，按新状态算；买之前绑的旧 Callable 不再算。
func t_preview() -> void:
	var m: Node = load("res://src/shell/main.gd").new()
	var s := RunFlow.new_run(5, "plain", 0, {})
	var shop := -1
	var opts: Array = RunFlow.view(s).body.get("options", [])
	for o: Dictionary in opts:
		if str(o.get("kind", "")) == "摊子":
			shop = int(o.i)
	ok(shop >= 0, "第一天路口有摊子")
	if shop < 0:
		m.free()
		return
	s = RunFlow.act(s, {"do": "go", "i": shop}).state
	var old: Callable = m.preview_for(s)
	var buy := {"do": "buy", "i": 0}
	var r := RunFlow.act(s, buy)
	ok(r.ok, "能买第一件")
	var fresh: Callable = m.preview_for(r.state)
	var stale: Dictionary = old.call(buy)
	ok(not stale.get("ok", true), "旧状态绑的预览不再算")
	var flow: Script = load("res://src/run/run_flow.gd")
	if flow.get_script_method_list().any(func(x: Dictionary) -> bool: return x.name == "preview"):
		var got: Dictionary = fresh.call({"do": "buy", "i": 1})
		var want: Dictionary = flow.call("preview", r.state, {"do": "buy", "i": 1})
		ok(got == want, "新绑的预览按买过以后的状态算")
	else:
		ok(not (fresh.call(buy) as Dictionary).get("ok", true), "骨架线的 preview 没到时回不成立")
	m.free()


class FakeMain extends Node:
	var store := Store.new("user://dev/tmp/shell-test/none/")
	var meta := {"runs": 0}
	var prefs := Store.DEFAULTS.duplicate()
	var args := {}
	var overlays: Array[String] = []
	var state := {}
