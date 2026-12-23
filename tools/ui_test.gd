extends SceneTree
## 仅测试用的进程内控制入口。只允许 --headless 运行，不开任何窗口，不抢焦点：
##   godot --headless --path . -s res://tools/ui_test.gd -- <输出目录> <步骤…>
## 游戏画面挂在一个 1280×720 的子视口里，点击以鼠标事件注入这个视口，走 GUI 的正常输入处理。
## headless 下没有真实渲染，所以 shot 步骤会跳过（不产出图片）。
## 曾尝试「不可聚焦 + 屏幕外」的真实窗口来截图，但实测游戏窗口仍会成为前台，已放弃，见 README。
##
## 支持的步骤（按顺序执行，写在 -- 之后）：
##   path:<none|pay|vani|grudge|vani_monk>  按一条路走完整局（两夜三战），每个画面检查版面是否溢出
##   click:<节点名>                 在该按钮中心注入一次鼠标按下与抬起（走真实输入通道）
##   battle                         在战斗界面开始观战，切到 4 倍速，等战斗结束（约定触发时截图）
##   shot:<名字>                    截取当前 viewport
##   state                          以一行 JSON 打印当前界面（标题、种类、对白、选项）
##   wait:<帧数>
## 第一个参数是输出目录（headless 下仅占位）。退出码：0 正常；1 出错或卡住；3 不是 headless，已立即退出。

const START := ["还给他", "继续赶路", "观看战斗", "继续", "继续", "去篝火边"]
const MID := ["上路", "观看战斗", "继续", "继续", "去篝火边"]
const END := ["上路", "观看战斗", "继续", "看结尾清单"]
## 路线用选项文字里的关键词描述（与测试相同），不依赖选项序号。
const PATHS := {
	"none": [["只和小柯谈", "早点睡", "睡下", "给小柯敷"], ["只和小柯谈", "睡吧", "睡下"]],
	"pay": [["和修士、小柯一起谈", "替他还", "就这么说定"], ["只和瓦妮谈", "陪她坐着", "睡下"]],
	"vani": [["和瓦妮、小柯一起谈", "看着他点", "就这么说定", "给小柯敷"], ["只和修士谈", "先给她包", "就这么说定"]],
	"grudge": [["和修士、小柯一起谈", "他饿", "改口", "替他还", "算了", "就这么说定", "给小柯敷"], ["只和小柯谈", "抡锤的", "就这么说定"]],
	"vani_monk": [["和瓦妮、修士一起谈", "替他挡着点", "就这么说定", "给小柯敷"], ["和瓦妮、修士一起谈", "别再挡修士", "就这么说定"]],
}
const BATTLE_TIMEOUT_FRAMES := 60 * 90


class ErrorCounter extends Logger:
	var count := 0
	var _mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		count += 1
		_mutex.unlock()


var ui
var view: SubViewport
var out_dir := ""
var prefix := "ui"
var _pact_seen := false
var _layout_problems := 0
var _errors: ErrorCounter


func _initialize() -> void:
	if DisplayServer.get_name() != "headless":
		printerr("ui_test 只能用 --headless 运行（不开窗口、不抢焦点）。")
		quit(3)
		return
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("用法：见 tools/ui_test.ps1")
		quit(2)
		return
	out_dir = args[0]
	_errors = ErrorCounter.new()
	OS.add_logger(_errors)
	# 游戏画面放在一个固定 1280×720 的子视口里：输入直接注入它，截图也从它取，
	# 与真实窗口的大小和位置无关，窗口本身可以很小、不可聚焦。
	view = SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	ui = load("res://scenes/campfire_main.tscn").instantiate()
	view.add_child(ui)
	view.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	await _frames(5)
	var ok := true
	for step in args.slice(1):
		ok = await _run_step(step)
		if not ok:
			break
	print("结束：阶段 %s，引擎错误 %d 个，版面溢出 %d 处" % [ui.flow.stage, _errors.count, _layout_problems])
	if _layout_problems > 0:
		ok = false
	OS.remove_logger(_errors)
	quit(0 if ok and _errors.count == 0 else 1)


func _run_step(step: String) -> bool:
	var parts := step.split(":", true, 1)
	var cmd := parts[0]
	var arg := parts[1] if parts.size() > 1 else ""
	match cmd:
		"path":
			prefix = arg
			return await _play_path(arg)
		"click":
			return await _click(arg)
		"battle":
			return await _watch_battle()
		"shot":
			await _shot(arg)
			return true
		"state":
			_print_state()
			return true
		"wait":
			await _frames(int(arg))
			return true
	printerr("未知的步骤：%s" % step)
	return false


func _play_path(name: String) -> bool:
	if not PATHS.has(name):
		printerr("未知的路线：%s" % name)
		return false
	var seq: Array = START + PATHS[name][0] + MID + PATHS[name][1] + END
	for i in seq.size():
		_check_layout()
		var s: Dictionary = ui.flow.screen()
		print("步骤 %d：%s / %s，选「%s」" % [i, ui.flow.stage, s["title"], seq[i]])
		await _maybe_shot(s, i)
		if s["kind"] == "battle":
			if not await _watch_battle():
				return false
			continue
		var idx := -1
		for k in s["options"].size():
			if str(s["options"][k]).contains(seq[i]):
				idx = k
				break
		if idx < 0:
			printerr("找不到含「%s」的选项：%s" % [seq[i], str(s["options"])])
			return false
		if not await _click("Option%d" % (idx + 1)):
			return false
	_check_layout()
	await _shot("99_summary")
	_print_state()
	return ui.flow.stage == "summary"


func _maybe_shot(s: Dictionary, step: int) -> void:
	var kind: String = s["kind"]
	if step == 0:
		await _shot("01_inn")
	elif ui.flow.stage == "notice":
		await _shot("02_notice")
	elif kind == "pick":
		await _shot("03_campfire_pick")
	elif s.get("refusal") != null:
		await _shot("04_refusal_%02d" % step)
	elif s.get("card") != null:
		await _shot("05_card_%02d" % step)
	elif kind == "report":
		await _shot("07_report_%s" % ("slope" if ui.flow.results.has("slope") else "ditch"))
	elif ui.flow.stage == "slope_after":
		await _shot("08_aftermath_slope")


## 在按钮中心注入真实的鼠标事件（与玩家点击走同一条输入通道）。
func _click(node_name: String) -> bool:
	var btn: Control = ui.find_child(node_name, true, false)
	if btn == null or not btn.is_visible_in_tree():
		printerr("找不到可点击的节点：%s" % node_name)
		return false
	var pos: Vector2 = btn.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	_send(move)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		ev.position = pos
		ev.global_position = pos
		_send(ev)
		await process_frame
	await _frames(3)
	return true


func _watch_battle() -> bool:
	var bid: String = ui.flow.current_battle_id()
	_pact_seen = false
	if not await _click("Option1"):
		return false
	await _click("Speed4")
	if not ui._canvas.pact_fired.is_connected(_on_pact):
		ui._canvas.pact_fired.connect(_on_pact)
	var frames := 0
	var shot_pact := false
	while not ui._canvas._done:
		await process_frame
		frames += 1
		if _pact_seen and not shot_pact:
			shot_pact = true
			await _frames(12)
			await _shot("06_pact_trigger_%s" % bid)
		if frames > BATTLE_TIMEOUT_FRAMES:
			printerr("战斗卡住：%s" % bid)
			return false
	await _frames(5)
	await _shot("06_battle_end_%s" % bid)
	return await _click("Option1")


func _on_pact(_t: String) -> void:
	_pact_seen = true


## headless 下检查文字溢出：主栏、选项按钮、侧栏的最小宽度都不能超过可用宽度。
func _check_layout() -> void:
	var avail: float = ui._main.size.x
	var need: float = ui._main.get_combined_minimum_size().x
	if need > avail + 1.0:
		printerr("版面溢出：%s 主栏需要 %d 像素宽，只有 %d" % [ui.flow.screen()["title"], need, avail])
		_layout_problems += 1
	for b in ui._options.get_children():
		if b.get_combined_minimum_size().x > avail + 1.0:
			printerr("版面溢出：选项「%s」太宽" % b.text)
			_layout_problems += 1
	var root_need: float = ui.get_child(1).get_combined_minimum_size().x
	if root_need > 1280.0 - 32.0 + 1.0:
		printerr("版面溢出：整屏需要 %d 像素宽" % root_need)
		_layout_problems += 1


func _print_state() -> void:
	var s: Dictionary = ui.flow.screen()
	var out := {"stage": ui.flow.stage, "kind": s["kind"], "title": s["title"], "options": s["options"],
		"lines": s["lines"].map(func(l): return ("%s：%s" % [l["name"], l["text"]]) if l["name"] != "" else l["text"])}
	print("STATE " + JSON.stringify(out))


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	img.save_png("%s/%s_%s.png" % [out_dir, prefix, name])


## 把事件注入游戏所在的视口：走 GUI 的正常输入处理（悬停、按下、抬起），与玩家点击同一条路。
func _send(ev: InputEvent) -> void:
	view.push_input(ev, true)
