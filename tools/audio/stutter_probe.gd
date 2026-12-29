extends Node
## 量「音效卡卡的」：按真实时间跑正式战斗画面和外壳声音胶水，逐条记从该响到真正交给混音器的时间、
## 每次 fire 的主线程耗时（第一次读文件）、声部抢占和丢弃、同一瞬间起几个声、最慢的一帧，
## 用真声卡时另记混音线程两次混音的最大间隔和实际混出的帧数。不听，不出声：
##   godot --headless --path . -s res://tools/audio/stutter_run.gd -- --case=battle --fixture=day8-1 --speed=4
##   加 --audio-driver WASAPI（放在 --headless 之后）走真声卡；Master 先静音，只从私有总线取数据。
## 导出包不认 --script 和 --main-pack：要临时把本节点做成主场景再导出，样例目录用 --fixtures=绝对路径。
## 结果打一行 STUTTER {...}；加 --wav=路径 另存总线录音和时间线，交给 stutter_wav.py。

const Glue := preload("res://src/shell/sound.gd")
const View := preload("res://src/view/battle/battle_view.gd")
const BaseMusic := preload("res://src/audio/music.gd")
const Bank := preload("res://src/audio/bank.gd")
const Events := preload("res://src/audio/events.gd")


class ProbeMixer extends "res://src/audio/mixer.gd":
	var log_fire: Array = []     # [usec, key, cost_usec, cold, steal_group, ok]
	var cold_loads: Array = []   # [path, usec]
	var _cold: bool = false
	var _steal: String = ""
	var _last_slot: Voice
	static var knock_bus: StringName = &""

	func clip(path: String, loop: bool) -> AudioStreamOggVorbis:
		if _streams.has(path):
			return super.clip(path, loop)
		var t0: int = Time.get_ticks_usec()
		var s: AudioStreamOggVorbis = super.clip(path, loop)
		cold_loads.append([path.get_file(), Time.get_ticks_usec() - t0])
		_cold = true
		return s

	func _slot(key: String, cap: int, group: String, retrigger: bool) -> Voice:
		var v: Voice = super._slot(key, cap, group, retrigger)
		_steal = "" if v == null or not v.live() else "%s>%s" % [v.key, key]
		_last_slot = v
		return v

	var revived: Dictionary = {}  # 数声时被压成 0、木敲后又放出后半截的短音
	var _muted: Array = []

	func duck(solo: bool, focus: bool) -> void:
		if solo and not _solo:
			_muted.clear()
			for v: Voice in voices:
				if v.live() and v.group != "count":
					_muted.append([v, v.player.stream])
		elif not solo and _solo:
			for pair: Array in _muted:
				var v: Voice = pair[0]
				if v.player.playing and v.player.stream == pair[1] and v.player.get_playback_position() < v.player.stream.get_length() - 0.02:
					revived[v.key] = int(revived.get(v.key, 0)) + 1
			_muted.clear()
		super.duck(solo, focus)

	func fire(key: String, side: int = -1, pitch: float = 1.0, gain: float = 1.0, retrigger: bool = false) -> bool:
		_cold = false
		_steal = ""
		var t0: int = Time.get_ticks_usec()
		var ok: bool = super.fire(key, side, pitch, gain, retrigger)
		var file: String = ""
		var vol: float = 0.0
		if ok and _last_slot != null and knock_bus != &"" and Bank.CUES[key][2] == "count":
			_last_slot.player.bus = knock_bus
		if ok and _last_slot != null:
			file = key if int(Bank.CUES[key][0]) == 1 else "%s-%d" % [key, int(last_take[key])]
			vol = _last_slot.player.volume_linear
		log_fire.append([t0, key, Time.get_ticks_usec() - t0, _cold, _steal, ok, file, vol, pitch])
		return ok


class ProbeAudio extends "res://src/audio/audio.gd":
	var heard: Array = []   # [usec 收到, key, i]
	var played: Array = []  # [usec 交给 fire, key]
	var defer: Array = []   # 排队的斗响和数声：[key, i, 等了几毫秒]
	var skipped: Array = [] # 木敲独响时没响的普通动作：[key, i]
	var _queue: Array = []
	var _known: int = 0

	func _init() -> void:
		_mix = ProbeMixer.new()
		_music = BaseMusic.new(_mix)

	func battle_event(e: Dictionary) -> void:
		var key: String = Events.cue(e, _paused) if e.has("k") else ""
		var n0: int = played.size()
		_known = _pending.size()
		super.battle_event(e)
		if key == "" or key == "?":
			return
		var now: int = Time.get_ticks_usec()
		heard.append([now, key, int(e.get("i", -1))])
		if _pending.size() > _known:
			_queue.append([now, key, int(e.get("i", -1))])
		elif played.size() == n0:
			skipped.append([key, int(e.get("i", -1))])
		_known = _pending.size()

	func _play(key: String, side: int, amount: int) -> void:
		var now: int = Time.get_ticks_usec()
		played.append([now, key])
		if _pending.size() < _known and not _queue.is_empty():
			var q: Array = _queue.pop_front()
			defer.append([q[1], q[2], (now - int(q[0])) / 1000.0])
		_known = _pending.size()
		super._play(key, side, amount)

	var begins: int = 0
	var seeks: int = 0
	var cut: Dictionary = {}

	func begin_battle(opts: Dictionary, day: int = 1, kind: String = "night") -> void:
		begins += 1
		super.begin_battle(opts, day, kind)

	func seek_battle(opts: Dictionary, events: Array, through: int, day: int = 1, kind: String = "night") -> void:
		seeks += 1
		super.seek_battle(opts, events, through, day, kind)

	var pause_marks: Array = []

	func set_battle_paused(paused: bool) -> void:
		pause_marks.append([Time.get_ticks_usec(), paused])
		super.set_battle_paused(paused)

	func _clear() -> void:
		_queue.clear()
		_known = 0
		for v in _mix.voices:
			if v.player.playing and v.group not in ["ui", "resident"]:
				cut[v.key] = int(cut.get(v.key, 0)) + 1
		super._clear()


var args: Dictionary = {}
var main: Node
var _reported: bool = false
var audio: ProbeAudio
var glue: Node
var view: Control
var capture: AudioEffectCapture
var knock_capture: AudioEffectCapture
var knock_pcm: PackedVector2Array = PackedVector2Array()
var captured: int = 0
var pcm: PackedVector2Array = PackedVector2Array()
var marks: Array = []  # [usec, 到这一帧为止取到的采样数]
var frames: Array = []   # [usec 帧开始, 帧长 usec]
var _last_frame: int = 0
var _start: int = 0
var _poll: Thread
var _polling: bool = false
var _max_gap: float = 0.0
var _gap_over: int = 0
var _emits: Array = []  # [usec, 迟到秒（按演出时钟折实秒）, i]
var _prev_clock: float = 0.0
var _prev_t: int = 0
var _speed: float = 1.0
var _battle_t0: int = 0


func _ready() -> void:
	process_priority = -1000
	process_mode = PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
		elif a.begins_with("--"):
			args[a.trim_prefix("--")] = true
	Engine.max_fps = int(args.get("fps", "60"))
	# 只取数据，Master 一开始就静音，私有总线之后什么也不出喇叭。
	AudioServer.set_bus_mute(0, true)
	AudioServer.set_bus_volume_db(0, -80.0)
	_run.call_deferred()


func _setup_audio() -> void:
	if str(args.get("case", "")) == "shell":
		main = load("res://src/shell/main.tscn").instantiate()
		get_tree().root.add_child(main)
		glue = main.get("sound")
		main.get("stage").battle_shown.connect(_on_shown)
		main.tree_exiting.connect(func() -> void: _finish("shell"))
	else:
		glue = Glue.new()
		get_tree().root.add_child(glue)
	if glue.audio != null:
		glue.audio.queue_free()
	audio = ProbeAudio.new()
	glue.audio = audio
	glue.add_child(audio)
	await get_tree().process_frame
	var bus: int = AudioServer.get_bus_index(audio._mix.out_bus)
	capture = AudioEffectCapture.new()
	capture.buffer_length = 4.0
	AudioServer.add_bus_effect(bus, capture)
	# 木敲单独走一条总线（直通已静音的 Master，不进私有总线），总线录音里就只剩同时的背景。
	# 两条总线各挂一个无声循环，保证每个混音块都处理，两份录音逐块对齐。
	AudioServer.add_bus()
	var kb: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(kb, "probe_knock")
	AudioServer.set_bus_send(kb, &"Master")
	knock_capture = AudioEffectCapture.new()
	knock_capture.buffer_length = 4.0
	AudioServer.add_bus_effect(kb, knock_capture)
	ProbeMixer.knock_bus = &"probe_knock"
	for target: StringName in [audio._mix.out_bus, &"probe_knock"]:
		var hum: AudioStreamPlayer = AudioStreamPlayer.new()
		var quiet: AudioStreamWAV = AudioStreamWAV.new()
		quiet.format = AudioStreamWAV.FORMAT_16_BITS
		quiet.mix_rate = 44100
		var zeros: PackedByteArray = PackedByteArray()
		zeros.resize(8820)
		quiet.data = zeros
		quiet.loop_mode = AudioStreamWAV.LOOP_FORWARD
		quiet.loop_end = 4410
		hum.stream = quiet
		hum.bus = target
		add_child(hum)
		hum.play()
	_polling = true
	_poll = Thread.new()
	_poll.start(_poll_mix)


## 1 毫秒一查距上次混音多久。真声卡下超过两个混音块说明混音线程没跟上。
func _poll_mix() -> void:
	var block: float = 512.0 / AudioServer.get_mix_rate()
	while _polling:
		var g: float = AudioServer.get_time_since_last_mix()
		if g > _max_gap:
			_max_gap = g
		if g > block * 2.5:
			_gap_over += 1
		OS.delay_usec(1000)


func _fixture(name: String) -> Dictionary:
	var dir: String = str(args.get("fixtures", "res://tests/fixtures/battles"))
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(name + ".json")))
	b.opts = {"line": int(b.line), "nails": int(b.nails), "day": int(b.day), "source": name + ".json"}
	return b


func _run() -> void:
	await _setup_audio()
	var case: String = str(args.get("case", "battle"))
	_start = Time.get_ticks_usec()
	_last_frame = _start
	match case:
		"shell":
			await _shell()
			return
		"battle":
			await _battle(str(args.get("fixture", "day8-1")), float(args.get("speed", "4")), int(args.get("repeat", "1")))
		"ui":
			await _ui()
		"pause":
			await _pause()
	_finish(case)


func _frame() -> void:
	await get_tree().process_frame


func _process(_delta: float) -> void:
	if _start == 0:
		return
	var now: int = Time.get_ticks_usec()
	frames.append([now, now - _last_frame, _in_battle()])
	_last_frame = now
	if capture != null:
		var n: int = capture.get_frames_available()
		if knock_capture != null:
			n = mini(n, knock_capture.get_frames_available())
		if n > 0:
			var buf: PackedVector2Array = capture.get_buffer(n)
			captured += n
			if knock_capture != null:
				var kbuf: PackedVector2Array = knock_capture.get_buffer(n)
				if args.has("wav"):
					knock_pcm.append_array(kbuf)
			if args.has("wav"):
				pcm.append_array(buf)
				marks.append([now, captured, _in_battle()])
	_watch_gain(now)
	if args.has("trace") and audio != null:
		var tt: float = (now - _start) / 1e6
		var span: PackedStringArray = str(args.trace).split(",")
		if tt >= float(span[0]) and tt <= float(span[1]):
			var fr: AudioStreamPlayer = audio._music.front
			var tl: AudioStreamPlayer = audio._music.tails
			print("TRACE %.3f rain=%.4f gate=%.2f air=%.2f focus=%.2f hold=%.3f music=%.4f tail=%.4f cur=%s pend=%d act=%s" % [tt,
				audio._beds[0].volume_linear if audio._beds.size() > 0 and is_instance_valid(audio._beds[0]) else -1.0,
				audio._gate, audio._air, audio._bed_focus, audio._hold,
				fr.volume_linear if fr != null and is_instance_valid(fr) else -1.0,
				tl.volume_linear if tl != null and is_instance_valid(tl) else -1.0, audio._music.current, audio._pending.size(), audio._active])
	if view != null and is_instance_valid(view) and view.ready_to_play:
		_prev_clock = float(view.clock)
		_prev_t = now
	return


var _gain_prev: Dictionary = {}
var gain_jumps: Dictionary = {"rain_down": 0, "rain_up": 0, "wood_up": 0, "music_up": 0, "music_down": 0}


## 雨、木板和音乐一帧之内跳了这一轨到目前最大电平的 40% 以上（引擎只在一个混音块里抹平），记一次硬切。
var _gain_top: Dictionary = {}


func _watch_gain(_now: int) -> void:
	if audio == null:
		return
	var now_gain: Dictionary = {}
	if audio._beds.size() == 3 and is_instance_valid(audio._beds[0]):
		now_gain.rain = audio._beds[0].volume_linear
		now_gain.wood = audio._beds[1].volume_linear
	var fr: AudioStreamPlayer = audio._music.front
	if fr != null and is_instance_valid(fr):
		now_gain.music = fr.volume_linear
	for k: String in now_gain:
		var b: float = float(now_gain[k])
		_gain_top[k] = maxf(float(_gain_top.get(k, 0.0)), b)
		if _gain_prev.has(k) and float(_gain_top[k]) > 0.01:
			var step: float = (b - float(_gain_prev[k])) / float(_gain_top[k])
			if step > 0.4 and gain_jumps.has(k + "_up"):
				gain_jumps[k + "_up"] += 1
				if args.has("detail"):
					print("JUMP %s +%.0f%% at %.3f (%.4f -> %.4f)" % [k, step * 100.0, (_now - _start) / 1e6, float(_gain_prev[k]), b])
			elif step < -0.4 and gain_jumps.has(k + "_down"):
				gain_jumps[k + "_down"] += 1
	_gain_prev = now_gain


func _in_battle() -> bool:
	return glue != null and glue.get("_battle") != null and is_instance_valid(glue.get("_battle"))


func _start_battle(name: String, speed: float) -> Dictionary:
	var b: Dictionary = _fixture(name)
	if view != null:
		glue._end_battle()
		view.queue_free()
	view = View.new()
	get_tree().root.add_child(view)
	var opts: Dictionary = b.opts.duplicate()
	opts.autoplay = true
	opts.speed = speed
	_speed = speed
	var t0: int = Time.get_ticks_usec()
	_battle_t0 = t0
	if not view.setup(b.me, b.foe, b.log, RunData.items(), opts):
		push_error("战斗放不了 %s" % name)
	var t1: int = Time.get_ticks_usec()
	glue.attach_battle(view, opts, b.log, int(b.day), "night")
	var t2: int = Time.get_ticks_usec()
	view.event_hit.connect(_on_hit)
	return {"setup_ms": (t1 - t0) / 1000.0, "attach_ms": (t2 - t1) / 1000.0}


func _on_shown(v: Control, _opts: Dictionary, _log: Array, _day: int, _kind: String) -> void:
	view = v
	_battle_t0 = Time.get_ticks_usec()
	starts.append({"t": snappedf((_battle_t0 - _start) / 1e6, 0.01)})
	if not v.event_hit.is_connected(_on_hit):
		v.event_hit.connect(_on_hit)


## 外壳自己的自动玩打完会退出，在退出时出报告。
func _shell() -> void:
	var limit: float = float(args.get("minutes", "40")) * 60.0
	while Time.get_ticks_usec() - _start < limit * 1e6:
		await get_tree().process_frame
	_finish("shell")


func _exit_tree() -> void:
	_finish(str(args.get("case", "battle")))


func _finish(case: String) -> void:
	if _reported:
		return
	_reported = true
	_report(case)
	_polling = false
	if _poll != null:
		_poll.wait_to_finish()
	get_tree().quit(0)


func _on_hit(e: Dictionary) -> void:
	var i: int = int(e.get("i", -1))
	var hits: PackedFloat64Array = view.replay.score.get("hits")
	if i < 0 or i >= hits.size():
		return
	var now: int = Time.get_ticks_usec()
	var dc: float = float(view.clock) - _prev_clock
	var dt: float = view.get_process_delta_time()
	var rate: float = dc / dt if dc > 0.0 and dt > 0.0 else _speed * 1.25
	if Events.cue(e) == "":
		return
	_emits.append([now, maxf(0.0, float(view.clock) - hits[i]) / rate, i, _prev_t < _battle_t0])


var starts: Array = []


func _battle(name: String, speed: float, repeat: int) -> void:
	for r: int in repeat:
		starts.append(_start_battle(name, speed))
		while view.playing or view._remaining >= 0.0:
			await _frame()
			if Time.get_ticks_usec() - _start > 600 * 1000000:
				break
		for k: int in 90:
			await _frame()


func _ui() -> void:
	glue.on_view({"phase": "shop", "top": {"day": 2, "step": 1}, "body": {"who": "一堆", "line": "Beans!"}}, null)
	var acts: Array = [{"do": "buy"}, {"do": "lift"}, {"do": "move"}, {"do": "sell"}, {"do": "merge"},
		{"do": "nest"}, {"do": "reroll"}, {"do": "move"}]
	var who: Array = Events.SPEAKERS.keys() + ["一堆", "倒倒", "浅浅", "封口", "垫子", "撑着"]
	for i: int in 160:  # 约 8 次每秒连点 20 秒
		glue.on_act(acts[i % acts.size()], i % 11 != 5)
		if i % 4 == 0:
			glue.on_page_turn()
		if i % 9 == 0:
			audio.speak(who[(i / 9) % who.size()], "a line of some length here")
		for k: int in 7:
			await _frame()


func _pause() -> void:
	starts.append(_start_battle(str(args.get("fixture", "strong8")), float(args.get("speed", "2"))))
	var n: int = 0
	while view.playing or view._remaining >= 0.0:
		for k: int in 40:
			await _frame()
		n += 1
		if n % 2 == 0:
			view.pause()
			glue.on_view({"phase": "pause"}, null)
			for k: int in 20:
				await _frame()
			glue.on_view({"phase": "battle"}, view)
			view.play()
		if n > 60:
			break


func _stats(a: Array) -> Dictionary:
	if a.is_empty():
		return {"n": 0}
	var s: Array = a.duplicate()
	s.sort()
	return {"n": s.size(), "med": snappedf(s[s.size() / 2], 0.01), "p95": snappedf(s[int(s.size() * 0.95)], 0.01),
		"max": snappedf(s.back(), 0.01)}


func _report(case: String) -> void:
	var m: ProbeMixer = audio._mix
	var lat_out: float = AudioServer.get_output_latency()
	var block_ms: float = 512.0 / AudioServer.get_mix_rate() * 1000.0
	# 1. 画面迟到：碰板时刻到 event_hit 发出（折实秒，毫秒）。开战第一帧单算。
	var game_lag: Array = []
	var first_burst: Array = []
	for e: Array in _emits:
		if e[3]:
			first_burst.append(e[2])
		else:
			game_lag.append(float(e[1]) * 1000.0)
	# 2. 声音层顺延：排队的斗响、数声从收到到交给混音器
	var defer: Array = []
	var defer_top: Array = []
	var defer_bucket: Array = []
	var bucket_top: Array = []
	for d: Array in audio.defer:
		defer.append(d[2])
		if Bank.CUES[d[0]][2] == "bucket":
			defer_bucket.append(d[2])
			bucket_top.append(d)
	bucket_top.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	var bucket_names: Array = []
	for d: Array in bucket_top.slice(0, 6):
		bucket_names.append("%s#%d %.0f" % [d[0], d[1], d[2]])
	var sorted_defer: Array = audio.defer.duplicate()
	sorted_defer.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	for d: Array in sorted_defer.slice(0, 5):
		defer_top.append("%s#%d %.0f" % [d[0], d[1], d[2]])
	# 3. fire 主线程耗时、冷读
	var cost_cold: Array = []
	var cost_warm: Array = []
	var steals: Dictionary = {}
	var steal_n: int = 0
	var refused: int = 0
	var refused_keys: Dictionary = {}
	var fire_t: Array = []
	for f: Array in m.log_fire:
		(cost_cold if f[3] else cost_warm).append(f[2] / 1000.0)
		if f[4] != "":
			steal_n += 1
			steals[f[4]] = int(steals.get(f[4], 0)) + 1
		if not f[5]:
			refused += 1
			refused_keys[f[1]] = int(refused_keys.get(f[1], 0)) + 1
		else:
			fire_t.append(f[0])
	# 4. 同一瞬间（30 毫秒内）起了几个声
	var burst: int = 0
	var j: int = 0
	for i: int in fire_t.size():
		while fire_t[i] - fire_t[j] > 30000:
			j += 1
		burst = maxi(burst, i - j + 1)
	if args.has("detail") and view != null and is_instance_valid(view):
		for e: Array in _emits:
			if float(e[1]) > 0.05:
				var ev: Dictionary = view.replay.score.events[e[2]]
				print("LAG i=%d k=%s lag=%.0fms t=%.2fs" % [e[2], ev.k, e[1] * 1000.0, (e[0] - _start) / 1e6])
		for p: Array in audio.played:
			print("PLAY %.3f %s" % [(p[0] - _start) / 1e6, p[1]])
		for h: Array in audio.heard:
			print("HEAR %.3f %s %d" % [(h[0] - _start) / 1e6, h[1], h[2]])
	# 5. 帧
	var ft: Array = []
	var ft_battle: Array = []
	for f: Array in frames:
		ft.append(f[1] / 1000.0)
		if f[2]:
			ft_battle.append(f[1] / 1000.0)
	var worst_frames: Array = []
	var sorted_frames: Array = frames.duplicate()
	sorted_frames.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for f: Array in sorted_frames.slice(0, 5):
		worst_frames.append(snappedf(f[1] / 1000.0, 0.1))
	var wall: float = float(Time.get_ticks_usec() - _start) / 1e6
	# 最后 5 分钟单算，看连玩以后有没有变慢
	var tail_from: int = Time.get_ticks_usec() - 300 * 1000000
	var late_fire: Array = []
	var late_frame: Array = []
	for f: Array in m.log_fire:
		if f[0] > tail_from:
			late_fire.append(f[2] / 1000.0)
	for f: Array in frames:
		if f[0] > tail_from and f[2]:
			late_frame.append(f[1] / 1000.0)
	var cold_sorted: Array = m.cold_loads.duplicate()
	cold_sorted.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var out: Dictionary = {
		"case": case, "fixture": args.get("fixture", ""), "speed": args.get("speed", ""),
		"driver": AudioServer.get_driver_name() if AudioServer.has_method("get_driver_name") else OS.get_environment("x"),
		"mix_rate": AudioServer.get_mix_rate(), "output_latency_ms": snappedf(lat_out * 1000.0, 0.1),
		"block_ms": snappedf(block_ms, 0.1),
		"starts": starts,
		"game_lag_ms": _stats(game_lag), "defer_ms": _stats(defer), "defer_top": defer_top, "defer_bucket_ms": _stats(defer_bucket), "defer_bucket_top": bucket_names, "skipped_in_count": audio.skipped.size(),
		"first_frame_sounds": first_burst.size(), "heard": audio.heard.size(),
		"fire_cold_ms": _stats(cost_cold), "fire_warm_ms": _stats(cost_warm),
		"cold_top": cold_sorted.slice(0, 6), "cold_total_ms": snappedf(_sum(m.cold_loads) / 1000.0, 0.1),
		"fires": m.log_fire.size(), "refused": refused, "refused_keys": refused_keys, "steals": steal_n, "steal_pairs": steals,
		"burst30ms": burst, "frame_ms": _stats(ft), "battle_frame_ms": _stats(ft_battle),
		"gain_jumps": gain_jumps, "revived": m.revived, "begins": audio.begins, "seeks": audio.seeks, "cut_on_clear": audio.cut, "worst_frames": worst_frames,
		"mix_max_gap_ms": snappedf(_max_gap * 1000.0, 0.1), "mix_gap_over": _gap_over,
		"captured_s": snappedf(captured / AudioServer.get_mix_rate(), 0.01), "wall_s": snappedf(wall, 0.01), "late_fire_ms": _stats(late_fire), "late_battle_frame_ms": _stats(late_frame),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "buses": AudioServer.bus_count, "streams": m._streams.size(),
	}
	print("STUTTER ", JSON.stringify(out))
	if args.has("wav"):
		_save_wav(str(args.wav), m)


## 存总线录音和时间线（fire 的时刻折成采样号，误差一个混音块左右），给 stutter_wav.py 找咔哒和断档。
func _write_wav(path: String, frames: PackedVector2Array, rate: float) -> void:
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames.size() * 4)
	for i: int in frames.size():
		data.encode_s16(i * 4, clampi(int(frames[i].x * 32767.0), -32768, 32767))
		data.encode_s16(i * 4 + 2, clampi(int(frames[i].y * 32767.0), -32768, 32767))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = int(rate)
	wav.data = data
	wav.save_to_wav(path)


func _save_wav(path: String, m: ProbeMixer) -> void:
	var rate: float = AudioServer.get_mix_rate()
	# 主录音 = 背景 + 木敲（跟正常游戏听到的一样）；.knock.wav 只有木敲。
	var full: PackedVector2Array = pcm.duplicate()
	for i: int in mini(full.size(), knock_pcm.size()):
		full[i] += knock_pcm[i]
	_write_wav(path, full, rate)
	_write_wav(path.get_basename() + ".knock.wav", knock_pcm, rate)
	var line: Array = []
	var j: int = 0
	for f: Array in m.log_fire:
		while j + 1 < marks.size() and marks[j + 1][0] <= f[0]:
			j += 1
		if marks.is_empty():
			break
		var at: float = float(marks[j][1]) + (float(f[0]) - float(marks[j][0])) / 1e6 * rate
		line.append({"s": int(at), "key": f[1], "ok": f[5], "steal": f[4], "file": f[6], "vol": f[7], "pitch": f[8]})
	var spans: Array = []  # 战斗画面挂着声音的采样区间
	for mk: Array in marks:
		if mk[2] and (spans.is_empty() or spans.back()[1] != -1):
			spans.append([mk[1], -1])
		elif not mk[2] and not spans.is_empty() and spans.back()[1] == -1:
			spans.back()[1] = mk[1]
	if not spans.is_empty() and spans.back()[1] == -1:
		spans.back()[1] = captured
	var fa: FileAccess = FileAccess.open(path.get_basename() + ".json", FileAccess.WRITE)
	var pauses: Array = []
	j = 0
	for pm: Array in audio.pause_marks:
		while j + 1 < marks.size() and marks[j + 1][0] <= pm[0]:
			j += 1
		if not marks.is_empty():
			pauses.append(int(float(marks[j][1]) + (float(pm[0]) - float(marks[j][0])) / 1e6 * rate))
	fa.store_string(JSON.stringify({"rate": rate, "fires": line, "battles": spans, "pauses": pauses}))
	fa.close()


func _sum(rows: Array) -> float:
	var s: float = 0.0
	for r: Array in rows:
		s += float(r[1])
	return s
