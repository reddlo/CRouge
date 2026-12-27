extends Node
## 远程的手（试玩副本专用，正式包里没有）：在游戏进程里开一个本机端口，收一条命令做一件事，回一张截图。
## 由 tools/hand/build_playtest.py 拷进副本的 res://_hand/ 并注册成自动加载；正式出包不经过这一步。
##
## 规矩：
## - 两条命令之间整棵树暂停，游戏时间不走；命令来了才解冻，按固定 60 帧一帧 1/60 秒往前推。
## - 输入走 Input.parse_input_event，和真鼠标真键盘同一条路；不碰系统鼠标。
## - 点击后自动往前推到画面稳下来（最多 1.5 秒）；战斗里不自动走，只推两帧让点击生效。
## - wait 秒数：战斗里每过一秒留一帧。
## - 20 分钟没有命令：存好档退出。

const FPS := 60
const SETTLE_MAX := 90
const IDLE_LIMIT_MS := 20 * 60 * 1000

var server := TCPServer.new()
var out_dir: String = ""
var counter: int = 0
var last_cmd_ms: int = 0
var busy: bool = false
var stopping: bool = false
var _mem: Dictionary = {}  # judge() 的记性


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := _args()
	if not args.has("hand-port"):
		queue_free()
		return
	out_dir = str(args.get("hand-out", ProjectSettings.globalize_path(RunSave.home().path_join("hand"))))   # 没给 --hand-out 时放在用户目录下的 hand/（编辑器引擎是 user://dev/）
	DirAccess.make_dir_recursive_absolute(out_dir)
	counter = DirAccess.get_files_at(out_dir).size()
	busy = true
	_boot.call_deferred(int(args["hand-port"]))


## 先让游戏自己开起来、第一张画面稳下来，再冻住、开端口。
func _boot(port: int) -> void:
	var guard := 0
	while guard < 600:
		await get_tree().process_frame
		guard += 1
		var m := _main()
		if m != null and "boot_ms" in m and int(m.get("boot_ms")) > 0 and not (m.get("shown") as Dictionary).is_empty():
			break
	await _settle()
	var err := server.listen(port, "127.0.0.1")
	if err != OK:
		push_error("手：端口 %d 开不了（%d）" % [port, err])
		get_tree().quit(3)
		return
	last_cmd_ms = Time.get_ticks_msec()
	_freeze(true)
	_sleep(true)
	busy = false
	print("HAND_READY %d" % port)


func _args() -> Dictionary:
	var out := {}
	var raw := OS.get_cmdline_user_args()
	for i: int in raw.size():
		if raw[i].begins_with("--") and i + 1 < raw.size():
			out[raw[i].substr(2)] = raw[i + 1]
	return out


func _process(_delta: float) -> void:
	if busy:
		return
	if Time.get_ticks_msec() - last_cmd_ms > IDLE_LIMIT_MS:
		_quit_saved()
		return
	if server.is_connection_available():
		_serve(server.take_connection())


func _serve(peer: StreamPeerTCP) -> void:
	busy = true
	var line := ""
	var deadline := Time.get_ticks_msec() + 3000
	while not line.ends_with("\n") and Time.get_ticks_msec() < deadline:
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		var n := peer.get_available_bytes()
		if n > 0:
			line += peer.get_utf8_string(n)
		else:
			await get_tree().process_frame
	if line.strip_edges() == "":
		busy = false
		return  # 只是来看看端口在不在
	var cmd: Variant = JSON.parse_string(line.strip_edges())
	var reply: Dictionary = {"error": "命令看不懂"}
	if cmd is Dictionary:
		last_cmd_ms = Time.get_ticks_msec()
		_sleep(false)
		reply = await _run(cmd)
		_sleep(true)
	peer.put_data((JSON.stringify(reply) + "\n").to_utf8_buffer())
	for i: int in 3:
		peer.poll()
		await get_tree().process_frame
	peer.disconnect_from_host()
	busy = false
	if stopping:
		_quit_saved()


func _run(c: Dictionary) -> Dictionary:
	var frames := 0
	var strip: Array = []
	match str(c.get("cmd", "")):
		"look":
			pass
		"hover":
			frames = await _hover(_pt(c))
		"click":
			frames = await _click(_pt(c), MOUSE_BUTTON_LEFT)
		"right":
			frames = await _click(_pt(c), MOUSE_BUTTON_RIGHT)
		"drag":
			frames = await _drag(Vector2(float(c.x1), float(c.y1)), Vector2(float(c.x2), float(c.y2)))
		"key":
			var code := OS.find_keycode_from_string(str(c.get("key", "")))
			if code == KEY_NONE:
				return {"error": "没有这个键：%s" % c.get("key", "")}
			frames = await _key(code)
		"wait":
			var r: Dictionary = await _wait(clampf(float(c.get("sec", 1)), 0.0, 120.0))
			frames = r.frames
			strip = r.strip
		"stop":
			stopping = true
		_:
			return {"error": "没有这条命令"}
	var shot := await _shot()
	return {"shot": shot, "seconds": snappedf(frames / float(FPS), 0.01), "strip": strip, "battle_over": _battle_over()}


## 这一步里有没有一场战斗打完：画面上演完了（时钟走到头），或者没演完就离开了战斗。每场只报一次。
func _battle_over() -> bool:
	var ph := _phase()
	var id := 0
	var clock := 0.0
	var dur := 0.0
	if ph == "battle":
		var page: Control = _main().stage.page() if _main() != null else null
		if page != null and page.has_method("seek_seconds") and bool(page.get("ready_to_play")):
			var score: Object = page.get("replay").get("score")
			id = hash(score.get("events"))
			clock = float(page.get("clock"))
			dur = float(score.get("duration"))
	return judge(_mem, ph, id, clock, dur)


## 这一步之后是不是「一场刚打完」（第三轮第六节）。只认亲眼见它放过的那一场（同一份日志、时钟还没到头）：
## 开打那一帧要是画的还是上一场的收场，日志对不上，不算。演到头报一次；没演完就离开战斗也报一次。
static func judge(mem: Dictionary, ph: String, id: int, clock: float, dur: float) -> bool:
	var over := false
	if ph == "battle" and id != 0:
		if clock < dur - 0.001:
			mem["running"] = id
			mem["done"] = false
		elif id == int(mem.get("running", -1)) and not bool(mem.get("done", false)):
			mem["done"] = true
			over = true
	elif str(mem.get("last", "")) == "battle" and mem.has("running") and not bool(mem.get("done", false)):
		over = true
	if ph != "battle":
		mem.erase("running")
		mem["done"] = false
	mem["last"] = ph
	return over


func _pt(c: Dictionary) -> Vector2:
	return Vector2(float(c.get("x", 0)), float(c.get("y", 0)))


## 解冻 / 冻住整棵树。冻住时只有这只手和声音在跑。
func _freeze(on: bool) -> void:
	get_tree().paused = on
	Engine.max_fps = 4 if on else 0


## 等命令的时候几乎不占机器：低耗模式下主循环每 0.2 秒醒一次，不重画。收到命令先叫醒，截完图再睡。
func _sleep(on: bool) -> void:
	OS.low_processor_usage_mode = on
	OS.low_processor_usage_mode_sleep_usec = 200000 if on else 6900


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)


func _motion(p: Vector2, mask: int = 0) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.button_mask = mask
	_send(m)


func _button(p: Vector2, which: MouseButton, down: bool) -> void:
	var b := InputEventMouseButton.new()
	b.position = p
	b.global_position = p
	b.button_index = which
	b.pressed = down
	b.button_mask = (1 << (which - 1)) if down else 0
	_send(b)


func _hover(p: Vector2) -> int:
	_freeze(false)
	_motion(p)
	for i: int in 12:
		await get_tree().process_frame
	_freeze(true)
	return 12


func _click(p: Vector2, which: MouseButton) -> int:
	_freeze(false)
	_motion(p)
	await get_tree().process_frame
	_button(p, which, true)
	await get_tree().process_frame
	_button(p, which, false)
	await get_tree().process_frame
	_freeze(true)
	return 3 + await _settle()


func _drag(a: Vector2, b: Vector2) -> int:
	_freeze(false)
	_motion(a)
	await get_tree().process_frame
	_button(a, MOUSE_BUTTON_LEFT, true)
	for i: int in range(1, 13):
		await get_tree().process_frame
		_motion(a.lerp(b, i / 12.0), MOUSE_BUTTON_MASK_LEFT)
	await get_tree().process_frame
	_button(b, MOUSE_BUTTON_LEFT, false)
	await get_tree().process_frame
	_freeze(true)
	return 15 + await _settle()


func _key(code: Key) -> int:
	_freeze(false)
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		_send(e)
		await get_tree().process_frame
	_freeze(true)
	return 2 + await _settle()


func _main() -> Node:
	return get_tree().current_scene


func _phase() -> String:
	var m := _main()
	return str(m.get("shown").get("phase", "")) if m != null and "shown" in m else ""


## 往前推到画面稳下来：后台算完、进场动画走完、连着几帧画面一样；最多 1.5 秒。战斗里不推。
func _settle() -> int:
	var n := 0
	if _phase() == "battle":
		# 战斗里不自动走；但这一下要是让画面离开了战斗（看战后、暂停单），等它算完换过去再稳。
		_freeze(false)
		while n < 30 and _calculating():
			await get_tree().process_frame
			n += 1
		_freeze(true)
		if _phase() == "battle":
			return n
	_freeze(false)
	var last := 0
	var same := 0
	while n < SETTLE_MAX:
		await get_tree().process_frame
		n += 1
		if _phase() == "battle":
			break
		if _calculating() or n % 3 != 0:
			continue
		var h := hash(get_viewport().get_texture().get_image().get_data())
		same = same + 1 if h == last else 0
		last = h
		if same >= 2:
			break
	_freeze(true)
	return n


func _calculating() -> bool:
	var m := _main()
	return m != null and m.has_method("busy") and (m.busy() or m.stage.busy())


func _wait(sec: float) -> Dictionary:
	var total := roundi(sec * FPS)
	var strip: Array = []
	_freeze(false)
	for i: int in total:
		await get_tree().process_frame
		if _phase() == "battle" and (i + 1) % FPS == 0:
			strip.append({"shot": await _shot_now(), "t": (i + 1) / FPS})
	_freeze(true)
	return {"frames": total, "strip": strip}


## 冻着也照常出画面（暂停只停逻辑），所以截图不用解冻，游戏时间一帧都不走。
func _shot() -> String:
	await RenderingServer.frame_post_draw
	return await _shot_now()


func _shot_now() -> String:
	await RenderingServer.frame_post_draw
	counter += 1
	var path := out_dir.path_join("%04d.png" % counter)
	get_viewport().get_texture().get_image().save_png(path)
	return path


func _quit_saved() -> void:
	var m := _main()
	if m != null and m.has_method("quit_game"):
		m.quit_game()
	else:
		get_tree().quit()
