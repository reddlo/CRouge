## 从引擎私有总线的限幅器之后取样。无需扬声器、录音设备或窗口。
## 加 -- --dump 可存一段试听 WAV，可选 --fixture=nails --speed=1 从样例按原拍送入。
extends SceneTree

const Sound = preload("res://src/audio/audio.gd")
const DUMP := "res://tools/audio/.scratch"
const BATTLES := "res://tests/fixtures/battles"
const ACTIONS: Array = [
	[.20, {"k": "压", "n": 0, "x": {"me": 140, "foe": 0, "line": 100}}],
	[1.13, {"k": "压", "n": 0, "x": {"me": 0, "foe": 140, "line": 100}}],
	[2.06, {"k": "姿态", "n": 0, "x": {"diff": 0}}],
	[2.26, "mix"],
	[2.70, {"k": "落", "n": 20, "o": "0/3/方", "d": 60}],
	[3.13, {"k": "落", "n": 66, "o": "1/2/圆", "d": -72}],
	[3.59, {"k": "落", "n": 46, "o": "0/3/软", "d": 66}],
	[3.95, {"k": "落", "n": 73, "o": "1/2/气", "d": 198}],
	[4.36, {"k": "沾", "n": 0, "o": "0", "x": {"diff": 198, "line": 100}}],
	[4.91, {"k": "声", "n": 1, "o": "0"}],
	[5.70, {"k": "声", "n": 2, "o": "0"}],
	[5.72, {"k": "断", "n": 10, "o": "0", "x": {"left": 10}}],
	[6.36, {"k": "离", "n": 1, "o": "0", "x": {"diff": -140}}],
	[6.89, {"k": "沾", "n": 0, "o": "1", "x": {"diff": -140, "line": 100}}],
	[7.42, {"k": "声", "n": 1, "o": "1"}],
	[8.04, {"k": "声", "n": 2, "o": "1"}],
	[8.69, {"k": "声", "n": 3, "o": "1"}],
	[8.69, {"k": "完", "n": 1, "x": {"why": "数满"}}],
]

var audio: Sound
var capture: AudioEffectCapture
var pcm: PackedVector2Array = PackedVector2Array()
var stamps: Array[float] = []
var rate: int
var bus: int
var started: int
var failed: bool = false
var fixture: String = ""
var speed: float = 1.
var events: Array = []
var stop_at: float = 10.95
var winner: int = -2


func _initialize() -> void:
	started = Time.get_ticks_msec()
	call_deferred("_setup")


func _setup() -> void:
	rate = int(AudioServer.get_mix_rate())
	audio = Sound.new()
	root.add_child(audio)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):
			fixture = arg.trim_prefix("--fixture=")
		elif arg.begins_with("--speed="):
			speed = arg.trim_prefix("--speed=").to_float()
	if fixture.is_empty():
		events = ACTIONS
		audio.set_volume("music", 0.)
		audio.set_volume("ambient", 0.)
		audio.begin_battle({"line": 100})
	elif not _load_fixture():
		quit(1)
		return
	bus = AudioServer.get_bus_index(audio._mix.out_bus)
	capture = AudioEffectCapture.new()
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(bus, capture)


func _load_fixture() -> bool:
	if fixture + ".json" not in DirAccess.get_files_at(BATTLES) or not speed > 0.:
		printerr("未找到样例或倍率错误 ", fixture, " ", speed)
		return false
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BATTLES.path_join(fixture + ".json")))
	audio.begin_battle(data, int(data.day))
	for row: Dictionary in data.log:
		events.append([float(row.t) * .1 / speed, row])
	stop_at = float(data.result.ticks) * .1 / speed + 3.2
	winner = int(data.result.winner)
	return true


func _process(_delta: float) -> bool:
	if capture == null:
		return false
	var n: int = capture.get_frames_available()
	if n > 0:
		pcm.append_array(capture.get_buffer(n))
	var t: float = float(pcm.size()) / rate
	while stamps.size() < events.size() and events[stamps.size()][0] <= t:
		var event: Variant = events[stamps.size()][1]
		stamps.append(t)
		if event is Dictionary:
			audio.battle_event(event)
		else:
			audio.set_volume("music", 1.)
			audio.set_volume("ambient", 1.)
	if t >= stop_at:
		if fixture.is_empty():
			_check_mix()
		else:
			_check_fixture()
		if "--dump" in OS.get_cmdline_user_args():
			_save()
		_finish()
	elif Time.get_ticks_msec() - started > (10. + stop_at * 1.5) * 1000:
		_require(false, "引擎内部混音取样超时 %d 帧" % pcm.size())
		_finish()
	return false


func _require(ok: bool, message: String) -> void:
	if not ok:
		printerr("失败 ", message)
		failed = true


func _finish() -> void:
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	audio.free()
	capture = null
	print("总线实测", "失败" if failed else "通过")
	quit(1 if failed else 0)


func _energy(start: float, end: float) -> Vector2:
	var energy: Vector2 = Vector2.ZERO
	for i: int in range(roundi(start * rate), mini(roundi(end * rate), pcm.size())):
		energy += pcm[i] * pcm[i]
	return energy / ((end - start) * rate)


func _ratio(e: Vector2) -> float:
	return linear_to_db(sqrt((e.y + 1.e-14) / (e.x + 1.e-14)))


func _check_mix() -> void:
	_require(capture.get_discarded_frames() == 0, "采集漏帧")
	var right: Vector2 = _energy(stamps[0] + .24, stamps[1] - .04)
	var left: Vector2 = _energy(stamps[1] + .24, stamps[2] - .04)
	var peak: float = 0.
	for f: Vector2 in pcm:
		peak = maxf(peak, maxf(absf(f.x), absf(f.y)))
	print("%d Hz，右沉 %.1f dB，左沉 %.1f dB（右/左），样本峰值 %.1f dBFS" %
			[rate, _ratio(right), _ratio(left), linear_to_db(peak)])
	_require(_ratio(right) > 6. and right.y > 1.e-7, "我沉时右耳应明显更响")
	_require(_ratio(left) < -6. and left.x > 1.e-7, "对面沉时左耳应明显更响")
	_require(peak > .10 and peak < .91, "全程电平或削波")
	for i: int in [9, 10, 14, 15, 16]:
		# 只量木敲压着别的声音的那一段。单下木敲敲完约 0.1 秒背景就放回来了，再往后量到的是音乐，不是木敲。
		var strike: float = float(Sound.LAST_STRIKE[["one", "two", "three", "four"][int(events[i][1].n) - 1]])
		var mark: Vector2 = _energy(stamps[i] + .02, stamps[i] + strike + Sound.STRIKE_BODY + .02)
		var sign_pan: float = 1. if i < 14 else -1.
		_require(_ratio(mark) * sign_pan > 4., "数声 %d 应响在舀水侧" % i)
	_require(_energy(stamps[17] + .49, stamps[17] + 1.4).length() > 1.e-6, "末声后有结果")
	_require(_energy(10.68, 10.9).length() < 1.e-9, "收尾后无残音")


func _check_fixture() -> void:
	var result: String = Sound.Events.RESULT[winner]
	_require(capture.get_discarded_frames() == 0, "采集漏帧")
	_require(stamps.size() == events.size() and not audio._active, "样例日志未播完")
	_require(audio._pending.is_empty() and audio._mix.last_take.has(result), "胜负提示被吞")
	_require(_energy(stop_at - .18, stop_at - .05).length() < 1.e-9, "退出残音")
	var peak: float = 0.
	for f: Vector2 in pcm:
		peak = maxf(peak, maxf(absf(f.x), absf(f.y)))
	_require(peak > .10 and peak < .91, "样例电平或削波")
	print("%s ×%.1f，%d 条，%s，峰值 %.1f dBFS" %
			[fixture, speed, stamps.size(), result, linear_to_db(peak)])


func _save() -> void:
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(4 * pcm.size())
	for i: int in pcm.size():
		samples.encode_s16(i * 4, roundi(pcm[i].x * 32767.))
		samples.encode_s16(i * 4 + 2, roundi(pcm[i].y * 32767.))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = rate
	wav.data = samples
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DUMP))
	var stem: String = "battle-probe" if fixture.is_empty() else "%s-%sx" % [fixture, str(speed)]
	_require(wav.save_to_wav(DUMP.path_join(stem + ".wav")) == OK, "试听文件")
