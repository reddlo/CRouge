## 《沉的那头》声音入口。场景只需创建一个实例，add_child 后按演出顺序送事件。
class_name HeavyAudio
extends Node

const Events = preload("res://src/audio/events.gd")
const Mixer = preload("res://src/audio/mixer.gd")
const Music = preload("res://src/audio/music.gd")
const Bank = preload("res://src/audio/bank.gd")
const PAUSE_GAIN := 0.40
## 木敲时雨、板、音乐和其余短音压到 Mixer.COUNT_DUCK，不收到零：约 30 毫秒压下，
## 最后一下敲击起头后 STRIKE_BODY 秒开始用 RELEASE 秒渐回（docs/design/09-audio.md「收和放」）。
## 原先全收到样本放完，木敲尾音那段整条总线空一下，听着像卡。
## 各木敲最后一下敲击的起头（秒，原速）。按成品量的：一下、两下、两短一实、三轻一沉，之后是舀水的尾巴。
const LAST_STRIKE: Dictionary = {"one": 0.015, "two": 0.10, "three": 0.15, "four": 0.195}
const STRIKE_BODY := 0.08
## 斗响（沾、离、抢、断、崩）排在木敲后面时，最后一下敲击起头后再等这么久就放，不等舀水尾巴走完。
## 下一声木敲和胜负仍等整个样本（_hold）。画面不等木敲，声音晚多少就是比画面晚多少。
const STRIKE_SETTLE := 0.03
const RELEASE := 0.12
const FOCUS_BED := 0.30

var _mix: Mixer = Mixer.new()
var _music: Music = Music.new(_mix)
var _beds: Array[AudioStreamPlayer] = []
const SHORE := "res://assets/audio/ambient/shore.ogg"
const SHORE_GAIN := {"title": .105, "day": .15, "dusk": .13, "ending": .09}
var _shore: AudioStreamPlayer
var _shore_level := 0.0
var _shore_paused := false
var _shore_pause_gain := 1.0
var _line: int = 1
var _base: int = 1
var _nails: int = 0
var _diff: int = 0
var _tilt: float = 0.0
var _target: float = 0.0
var _motion: float = 0.0
var _air: float = 0.0
var _active: bool = false
var _wet: bool = false
var _paused: bool = false
var _review: bool = false
var _hold: float = 0.0
var _duck_left: float = 0.0  # 木敲还要压着别的声音多久
var _strike_left: float = 0.0 # 木敲最后一下敲完还要多久，排着的斗响等它
var _end_music: bool = false # 收到「完」，等胜负真响起来再停乐
var _water_gap: float = 0.0
var _focus: float = 0.0
var _speech: float = 0.0
var _gate: float = 1.0       # 雨和木板随木敲的压低，COUNT_DUCK..1
var _bed_focus: float = 1.0  # 斗响时雨和木板让到 FOCUS_BED，回来同样渐回
var _pending: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_mix)


## 四轨为 master / music / sfx / ambient。线性 0..1，0 完全静音。
func set_volume(track: String, linear: float) -> void:
	_mix.set_volume(track, linear)
	_music.refresh()
	_apply_beds()


## 用已有的方块落地声试听，走音效轨，不向战斗日志补动作。
func preview_sfx() -> bool:
	if _mix.volume.master == 0.0 or _mix.volume.sfx == 0.0 or _hold > 0.0:
		return false
	return _mix.fire("square", -1, 1.0, 1.0, true)


## title / day / dusk / battle / seal / ending。空串淡出，重复调用同一首不会重播。
func set_music(id: String) -> void:
	_music.play(id)
	if id in SHORE_GAIN:
		if _shore == null:
			_shore = _mix.new_player()
			_shore.stream = _mix.clip(SHORE, true)
		if not _shore.playing:
			_shore.volume_linear = 0.0
			_shore.play()


## 外壳盖在非战斗页面时只压低岸边声，不触发战斗暂停或改动播放位置。
func set_shore_paused(paused: bool) -> void:
	_shore_paused = paused


func _stop_shore() -> void:
	_shore_level = 0.0
	if _shore != null:
		_shore.stop()


func _shore_tick(delta: float) -> void:
	if _shore == null or not _shore.playing:
		return
	# 由白天进战斗，水边声退场的 250 ms 正好和雨声入场重叠。
	var target := float(SHORE_GAIN.get(_music.current, 0.0))
	_shore_level = move_toward(_shore_level, target, delta*.6)
	_shore_pause_gain = move_toward(_shore_pause_gain, PAUSE_GAIN if _shore_paused else 1.0, delta*6.0)
	if _shore_level == 0.0 and target == 0.0:
		_stop_shore()


## 支持直接传 RunFlow 的动作字典，也支持传拿起、翻页等本地手势名。
func ui_event(action: Variant, ok: bool = true) -> bool:
	var key: String = Events.ui(action, ok)
	if key == "?":
		push_error("声音未识别界面动作 %s" % str(action))
		return false
	return _mix.fire(key)


## 每句首次显示时调用一次。招呼用完仍可传空串，只响该居民的动静。
func speak(who: Variant, text: String = "") -> bool:
	if who == null or who in ["", "旁白", "你", "旧提手", "全场"]:
		return false
	var name_text: String = str(who)
	var person: String = Events.SPEAKERS.get(name_text, name_text)
	if not Bank.PEOPLE.has(person):
		push_error("声音清单没有居民 %s" % name_text)
		return false
	var key: String = Bank.PEOPLE[person]
	var pitch: float = Events.speech_pitch(name_text, text)
	if not _mix.fire(key, -1, pitch):
		return false
	_speech = float(Bank.CUES[key][3]) * .001 / pitch
	return true


## 最后一句之后只留一声板响，平结局可传 false。
func finish_ending(moved: bool = false) -> void:
	_clear()
	_music.stop_now()
	_stop_shore()
	_mix.stop_voices(true)
	if moved:
		_mix.fire("plank", 0, 0.83)


func begin_battle(opts: Dictionary, day: int = 1, kind: String = "night") -> void:
	var line: int = int(opts.get("line", 0))
	var nails: int = int(opts.get("nails", 0))
	if line < 1 or nails < 0 or day < 1:
		push_error("开战参数错误 day=%s opts=%s" % [day, opts])
		return
	_clear()
	_base = line
	_line = line
	_nails = nails
	_active = true
	_review = bool(opts.get("review", false))
	_shore_paused = false
	if _review:
		_stop_shore()
	set_music("seal" if nails > 0 or (day == 8 and kind == "night") else "battle")
	for key: String in ["rain", "timber", "stress"]:
		_beds.append(_mix.bed(key))


func _clear() -> void:
	_active = false
	_wet = false
	_paused = false
	_review = false
	_mix.background_gain = 1.0
	if _music.current in ["battle", "seal"]:
		_music.stop_now()
	_tilt = 0.0
	_diff = 0
	_target = 0.0
	_air = 0.0
	_motion = 0.0
	_hold = 0.0
	_duck_left = 0.0
	_strike_left = 0.0
	_end_music = false
	_water_gap = 0.0
	_focus = 0.0
	_speech = 0.0
	_gate = 1.0
	_bed_focus = 1.0
	_pending.clear()
	_mix.stop_voices()
	_mix.duck(false, false)
	_free_beds()


func _free_beds() -> void:
	for p: AudioStreamPlayer in _beds:
		p.stop()
		p.queue_free()
	_beds.clear()


func end_battle() -> void:
	if _active:
		_clear() # 中途退出或跳转，不留已经过时的木敲。
	else:
		_free_beds() # 已经收到「完」时，让末声和结果自然响完。


func set_battle_paused(paused: bool) -> void:
	_paused = paused and _active
	# 截面回看只定位，不启动背景。通常暂停时音乐与雨继续走，木板随画面冻结。
	var silent: bool = _paused and _review
	_music.pause(silent)
	for i: int in _beds.size():
		_beds[i].stream_paused = silent if i == 0 else _paused
	# 短音按自然长度收尾，暂停后逐步送进来的动作仍有回馈。


## 从战后页跳回某一刻时，静默还原板面，不能把历史事件一起放出来。
func seek_battle(opts: Dictionary, events: Array, through: int, day: int = 1, kind: String = "night") -> void:
	if through < -1 or through >= events.size():
		push_error("战斗声音跳转越界 %d / %d" % [through, events.size()])
		return
	if through >= 0 and events[through].k == "完":
		_clear()
		_music.stop_now()
		_stop_shore()
		return
	begin_battle(opts, day, kind)
	for i: int in range(through + 1):
		_pressure(events[i])
	_tilt = _target
	_motion = 0.0


func battle_event(e: Dictionary) -> void:
	if not _active:
		return
	if not e.has("k") or not e.has("n") or not e.get("x", {}) is Dictionary:
		push_error("声音收到无效战斗日志 %s" % e)
		return
	# 姿态由日志决定。即使新动作还没有配上短音，也要在这一帧更新木板。
	_pressure(e)
	var key: String = Events.cue(e, _paused)
	if key == "?":
		push_error("声音未识别战斗日志第 %s 条 %s" % [e.get("i", "?"), e])
		return
	if key == "":
		return
	if e.k == "完":
		_active = false
		_paused = false
		_music.pause(false)
		# 胜负要排在末声后面时，音乐等胜负真响起来再停，末声尾巴里不空。
		if _hold > 0.0 or _water_gap > 0.0 or not _pending.is_empty():
			_end_music = true
		else:
			set_music("")
	var side: int = Events.side(e)
	var group: String = Bank.CUES[key][2]
	if _paused or group in ["count", "bucket", "result"]:
		# 数声要完整。逐步时玩家刚点的动作顺延，连播时普通连锁不积压到下一拍。
		if not _ready_for(group) or not _pending.is_empty():
			_pending.append({"key": key, "side": side, "amount": int(e.n)})
			return
	# 木敲期间的普通动作照常响，只是跟着压低（同名上限照旧）。
	_play(key, side, int(e.n))


func _pressure(e: Dictionary) -> void:
	var x: Dictionary = e.get("x", {})
	if e.k == "沾" or e.k == "离":
		_wet = e.k == "沾"
	if e.k == "崩":
		_nails = int(e.n)
		if _nails == 0 and _music.current == "seal":
			set_music("battle")
	if e.k == "压" and x.has("me") and x.has("foe"):
		_diff = int(x.me) - int(x.foe)
	elif e.has("d"):
		_diff = int(e.d)
	elif x.has("diff"):
		_diff = int(x.diff)
	if x.has("line"):
		_line = maxi(1, int(x.line))
	# 歪线过小也要保留动态范围。钉子在，不能提前泄露一个并不存在的倾斜方向。
	var scale_line: float = maxf(float(_line), float(_base) * 0.24)
	var next: float = 0.0 if _nails > 0 else tanh(float(_diff) / (0.83 * scale_line))
	_motion = minf(1.0, _motion + 2.5 * absf(_target - next))
	_target = next


func _play(key: String, side: int, amount: int) -> void:
	var info: Array = Bank.CUES[key]
	var pitch: float = Events.pitch(key, amount)
	var gain: float = Events.spill_gain(amount) if key == "spill" else 1.0
	var duration: float = float(info[3]) * 0.001 / pitch
	if info[2] == "count":
		_hold = duration + 0.018
		_duck_left = (float(LAST_STRIKE.get(key, 0.0)) + STRIKE_BODY) / pitch
		_strike_left = (float(LAST_STRIKE.get(key, 0.0)) + STRIKE_SETTLE) / pitch
		_gate = Mixer.step_duck(_gate, true, Mixer.ATTACK * 0.5)  # 当帧先压一半
	elif info[2] in ["bucket", "result"]:
		if info[2] == "result" and _end_music:
			_end_music = false
			set_music("")
		_focus = maxf(_focus, duration)
		_bed_focus = FOCUS_BED
		if key in ["steal", "cut", "spill"]:
			_water_gap = minf(.14, duration * .4)
	_mix.duck(_solo(), _focus > 0.0)
	_update_music(0.0)
	_apply_beds()
	_mix.fire(key, side, pitch, gain, _paused)


func _process(delta: float) -> void:
	_mix.background_gain = move_toward(_mix.background_gain, PAUSE_GAIN if _paused else 1.0, delta * 6.0)
	_hold = maxf(_hold - delta, 0.0)
	_duck_left = maxf(_duck_left - delta, 0.0)
	_strike_left = maxf(_strike_left - delta, 0.0)
	_water_gap = maxf(_water_gap - delta, 0.0)
	_focus = maxf(_focus - delta, 0.0)
	_speech = maxf(_speech - delta, 0.0)
	if not _pending.is_empty() and _ready_for(Bank.CUES[_pending[0].key][2]):
		var next: Dictionary = _pending.pop_front()
		_play(next.key, next.side, next.amount)
	_gate = Mixer.step_duck(_gate, _solo(), delta)
	_bed_focus = FOCUS_BED if _focus > 0.0 else move_toward(_bed_focus, 1.0, delta * (1.0 - FOCUS_BED) / RELEASE)
	_mix.duck(_solo(), _focus > 0.0)
	_update_music(delta)
	_shore_tick(delta)
	if _beds.is_empty():
		_apply_beds()
		return
	if not _paused:
		_tilt = lerpf(_tilt, _target, 1.0 - exp(-13.0 * delta))
		_motion *= exp(-3.6 * delta)
	# 「完」之后板和雨等末声和胜负真响起来才收，木敲和胜负之间不留一段数字静音。
	var waiting: bool = _hold > 0.0 or not _pending.is_empty()
	_air = move_toward(_air, 1.0 if _active or waiting else 0.0, delta * 4.0)
	_apply_beds()
	if not _active and _air == 0.0:
		_free_beds()


## 排队的声音能不能放：斗响等木敲最后一下敲完和瓢间空隙；木敲、胜负和逐步时的动作等整个木敲样本。
func _ready_for(group: String) -> bool:
	if _water_gap > 0.0:
		return false
	if group == "bucket" and not _paused:
		return _strike_left == 0.0
	return _hold == 0.0


## 木敲还在压着别的声音：敲击没敲完。舀水的尾巴里就放回来，排队的斗响仍等 _hold 走完。
func _solo() -> bool:
	return _duck_left > 0.0


func _update_music(delta: float) -> void:
	var strength: float = float(absi(_diff)) / float(_line)
	_music.tick(delta, strength, _wet, _solo(), _focus > 0.0 or _speech > 0.0)


func _apply_beds() -> void:
	if _shore != null and _shore.playing:
		_shore.volume_linear = float(_mix.volume.ambient)*_shore_level*_shore_pause_gain*minf(_gate,_bed_focus)*_mix.background_gain
	if _beds.is_empty():
		return
	var gain: float = _air * minf(_gate, _bed_focus)  # 木敲和斗响一起压时取深的那个，不相乘
	_beds[0].volume_linear = float(_mix.volume.ambient) * gain * 0.26 * _mix.background_gain
	# 0 在画面右侧，压力差为正时往右沉，吱呀也往低处走。单声道仍能听音高。
	var tension: float = absf(_tilt)
	_mix.beam_pan.pan = 0.84 * tanh(2.3 * _tilt)
	var pitch: float = pow(2.0, -0.57 * _tilt)
	var wood: float = float(_mix.volume.sfx) * gain
	_beds[1].pitch_scale = pitch
	_beds[1].volume_linear = wood * (0.12 * tension + 0.47 * _motion)
	_beds[2].pitch_scale = pitch * (1.0 + 0.04 * _motion)
	_beds[2].volume_linear = wood * tension * (0.13 * tension + 0.33 * _motion)
