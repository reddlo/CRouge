## 只在本节点存活期间使用四条私有总线。主音量和限幅都不碰游戏的 Master。
extends Node

const Bank = preload("res://src/audio/bank.gd")
const SFX := "res://assets/audio/sfx/"
const MAX_VOICES := 12
const PRIORITY: Dictionary = {
	"detail": 0, "action": 1, "hit": 2, "ui": 3, "resident": 3,
	"bucket": 4, "result": 5, "count": 6,
}
const LEVEL: Dictionary = {
	"detail": 0.48, "action": 0.59, "hit": 0.73, "bucket": 0.82,
	"result": 0.90, "count": 0.92, "ui": 0.78, "resident": 0.86,
}

class Voice:
	var player: AudioStreamPlayer
	var key: String = ""
	var group: String = ""
	var level: float = 0.0

	func _init(p: AudioStreamPlayer) -> void:
		player = p

	func live() -> bool:
		return player.playing or player.stream_paused


var volume: Dictionary = {"master": 1.0, "music": 1.0, "sfx": 1.0, "ambient": 1.0}
var background_gain: float = 1.0 # 暂停时只压音乐和雨，不改设置值或音效试听电平。
var out_bus: StringName
var beam_pan: AudioEffectPanner = AudioEffectPanner.new()
var voices: Array[Voice] = []
var last_take: Dictionary = {}
var _buses: Array[StringName] = []
var _sides: Array[StringName] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _streams: Dictionary = {}
var _solo: bool = false
var _focus: bool = false
var _focus_gain: float = 1.0 # 斗响时细响让到 FOCUS_DUCK，斗响完 RELEASE 秒渐回，不在半截一下跳回原电平
var _count_gain: float = 1.0 # 木敲时木敲以外的短音压到 COUNT_DUCK_SHORT，当帧压下，RELEASE 秒渐回
## 木敲时雨、板、音乐压到 COUNT_DUCK，其余短音压到 COUNT_DUCK_SHORT，都不收到零（09-audio.md「收和放」）。
## 短音压得深一点：木敲前几十毫秒刚落下的块（沉水、落方）正在最响，0.35 时木敲起头只比它高 6 dB。
const COUNT_DUCK := 0.35
const COUNT_DUCK_SHORT := 0.25
const FOCUS_DUCK := 0.38
const ATTACK := 0.03
const RELEASE := 0.12


func _ready() -> void:
	_rng.randomize()
	out_bus = _bus("sum", &"Master")
	var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
	limiter.ceiling_db = -2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(out_bus), limiter)
	for direction: int in [1, -1]:
		var pan: AudioEffectPanner = AudioEffectPanner.new()
		pan.pan = 0.55 * direction
		_sides.append(_bus(str(direction), out_bus, pan))
	_bus("beam", out_bus, beam_pan)
	for i: int in MAX_VOICES:
		voices.append(Voice.new(new_player()))


func _bus(label: String, send: StringName, effect: AudioEffect = null) -> StringName:
	var index: int = AudioServer.bus_count
	AudioServer.add_bus()
	var title: StringName = StringName("Heavy_%d_%s" % [get_instance_id(), label])
	AudioServer.set_bus_name(index, title)
	AudioServer.set_bus_send(index, send)
	if effect != null:
		AudioServer.add_bus_effect(index, effect)
	_buses.append(title)
	return title


func _exit_tree() -> void:
	_buses.reverse()
	for title: StringName in _buses:
		var index: int = AudioServer.get_bus_index(title)
		if index > 0:
			AudioServer.remove_bus(index)
	_buses.clear()


func set_volume(track: String, linear: float) -> void:
	if not volume.has(track) or not is_finite(linear):
		push_error("声音轨道或音量无效 %s = %s" % [track, linear])
		return
	volume[track] = clampf(linear, 0.0, 1.0)
	if track == "master":
		var i: int = AudioServer.get_bus_index(out_bus)
		AudioServer.set_bus_volume_linear(i, volume.master)
		AudioServer.set_bus_mute(i, volume.master == 0.0)
	_refresh()


func new_player() -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.bus = out_bus
	add_child(p)
	return p


func bed(key: String) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = new_player()
	if Bank.CUES[key][2] == "beam":
		p.bus = _buses.back()
	p.volume_linear = 0.0
	p.stream = clip(SFX + key + ".ogg", true)
	if p.stream != null:
		p.play()
	return p


func clip(path: String, loop: bool) -> AudioStreamOggVorbis:
	if _streams.has(path):
		return _streams[path]
	var source: AudioStreamOggVorbis
	# 导出包走资源映射。全新检出还没导入时，测试也能直接读 Ogg。
	if FileAccess.file_exists(path):
		source = AudioStreamOggVorbis.load_from_file(path)
	elif ResourceLoader.exists(path):
		source = load(path) as AudioStreamOggVorbis
	if source == null:
		push_error("声音文件损坏或不存在 %s" % path)
		return null
	source.loop = loop
	source.loop_offset = 0.0
	_streams[path] = source
	return source


func _pick(key: String, takes: int) -> String:
	if takes == 1:
		return key
	# 排除上一条，剩余编号等概率。不消耗规则或一局的随机序列。
	var previous: int = int(last_take.get(key, 0))
	var next: int = _rng.randi_range(1, takes if previous == 0 else takes - 1)
	if previous != 0 and next >= previous:
		next += 1
	last_take[key] = next
	return "%s-%d" % [key, next]


func _slot(key: String, cap: int, group: String, retrigger: bool) -> Voice:
	var candidate: Voice
	var rank: int = PRIORITY[group]
	var active: int = 0
	for v: Voice in voices:
		if not v.live():
			candidate = v
			rank = -1
			continue
		if group == "resident" and v.group == group:
			return v
		if v.key == key:
			active += 1
			if active >= cap:
				return v if retrigger or group in ["ui", "resident", "result", "count", "bucket"] else null
		if PRIORITY[v.group] < rank:
			candidate = v
			rank = PRIORITY[v.group]
	return candidate


func fire(key: String, side: int = -1, pitch: float = 1.0, gain: float = 1.0, retrigger: bool = false) -> bool:
	if not Bank.CUES.has(key):
		push_error("声音清单缺少 %s" % key)
		return false
	var row: Array = Bank.CUES[key]
	var group: String = row[2]
	var v: Voice = _slot(key, row[1], group, retrigger)
	if v == null:
		return false
	var path: String = SFX + _pick(key, row[0]) + ".ogg"
	var source: AudioStreamOggVorbis = clip(path, false)
	if source == null:
		return false
	v.key = key
	v.group = group
	v.level = LEVEL[group] * gain
	v.player.stop()
	v.player.stream = source
	v.player.bus = _sides[side] if side == 0 or side == 1 else out_bus
	v.player.pitch_scale = pitch
	v.player.volume_linear = _level(v)
	v.player.play()
	return true


func _level(v: Voice) -> float:
	if v.group == "count":
		return float(volume.sfx) * v.level
	var duck: float = minf(_count_gain, _focus_gain if v.group in ["detail", "action", "hit"] else 1.0)
	return float(volume.sfx) * v.level * duck


func _refresh() -> void:
	for v: Voice in voices:
		if v.live():
			v.player.volume_linear = _level(v)


func _process(delta: float) -> void:
	var before: Vector2 = Vector2(_focus_gain, _count_gain)
	if not _focus:
		_focus_gain = move_toward(_focus_gain, 1.0, delta * (1.0 - FOCUS_DUCK) / RELEASE)
	_count_gain = COUNT_DUCK_SHORT if _solo else move_toward(_count_gain, 1.0, delta * (1.0 - COUNT_DUCK_SHORT) / RELEASE)
	if Vector2(_focus_gain, _count_gain) != before:
		_refresh()


## 木敲的压低：ATTACK 秒压到 COUNT_DUCK，RELEASE 秒放回 1。雨、板也用它。
static func step_duck(gain: float, ducked: bool, delta: float) -> float:
	if ducked:
		return move_toward(gain, COUNT_DUCK, delta * (1.0 - COUNT_DUCK) / ATTACK)
	return move_toward(gain, 1.0, delta * (1.0 - COUNT_DUCK) / RELEASE)


## 木敲时正在响的、新来的短音都跟着压低，自然放完，不掐断。
func duck(solo: bool, focus: bool) -> void:
	if _solo != solo or _focus != focus:
		if focus:
			_focus_gain = FOCUS_DUCK
		if solo and not _solo:
			# 短音当帧压到底（引擎在一个混音块约 10 毫秒里抹平），木敲起头盖得住；连续的雨、板、音乐才用 ATTACK。
			_count_gain = COUNT_DUCK_SHORT
		_solo = solo
		_focus = focus
		_refresh()


func stop_voices(include_ui: bool = false) -> void:
	for v: Voice in voices:
		if not include_ui and v.group in ["ui", "resident"]:
			continue
		v.player.stop()
		v.player.stream_paused = false
