## 同一播放器内的分轨共用采样时钟。换场时只保留一条淡出的旧曲。
extends RefCounted

const Bank = preload("res://src/audio/music_bank.gd")
const Mixer = preload("res://src/audio/mixer.gd")
const DIR := "res://assets/audio/music/"
const HANDS := 0.56
const RIM := 0.50

var current: String = ""
var front: AudioStreamPlayer
var tails: AudioStreamPlayer
var layers: AudioStreamSynchronized
var entry: float = 0.0
var gains: Vector3 = Vector3.RIGHT
var _mix: Mixer
var _day_pos: float = 0.0
var _visit: Dictionary = {}
var _front_level: float = 0.0
var _tail_level: float = 0.0
var _duck: float = 1.0
var _paused: bool = false


func _init(mix: Mixer) -> void:
	_mix = mix


func _load_layers(names: Array, loop: bool) -> AudioStream:
	var stream: AudioStreamSynchronized = AudioStreamSynchronized.new()
	stream.stream_count = names.size()
	for i: int in names.size():
		var source: AudioStreamOggVorbis = _mix.clip(DIR + names[i] + ".ogg", loop)
		if source == null:
			return null
		if names.size() == 1:
			return source
		stream.set_sync_stream(i, source)
		stream.set_sync_stream_volume(i, 0.0 if i == 0 else -80.0)
	return stream


func _entry_for(id: String, row: Array) -> float:
	if id == "day":
		return fposmod(_day_pos, float(row[1]))
	if id not in ["battle", "dusk"]:
		return 0.0
	# 开战只听十几秒也能轮到后面的乐句。每次换八小节，不复位到第一个音。
	var visit: int = int(_visit.get(id, 1 if id == "battle" else 0))
	_visit[id] = visit + 1
	return fposmod(8.0 * visit * float(row[2]), float(row[1]))


func play(id: String) -> void:
	if id == current:
		return
	if id != "" and not Bank.TRACKS.has(id):
		push_error("声音清单没有这首音乐 %s" % id)
		return
	var row: Array = Bank.TRACKS.get(id, [])
	var source: AudioStream
	if id != "":
		source = _load_layers(row[0], id != "ending")
		if source == null:
			return
	_retire()
	current = id
	if id == "":
		return
	front = _mix.new_player()
	front.stream = source
	layers = source as AudioStreamSynchronized
	gains = Vector3.RIGHT
	entry = _entry_for(id, row)
	front.volume_linear = 0.0
	front.play(entry)
	front.stream_paused = _paused


func _retire() -> void:
	_drop_tail()
	if front == null:
		return
	if current == "day":
		_day_pos = front.get_playback_position()
	tails = front
	_tail_level = _front_level
	front = null
	layers = null
	_front_level = 0.0


func _drop_tail() -> void:
	if tails != null:
		tails.stop()
		tails.queue_free()
		tails = null
	_tail_level = 0.0


func stop_now() -> void:
	_retire()
	_drop_tail()
	current = ""
	_paused = false


func pause(paused: bool) -> void:
	_paused = paused
	if front != null:
		front.stream_paused = paused
	if tails != null:
		tails.stream_paused = paused


func tick(delta: float, pressure: float, wet: bool, solo: bool, focus: bool) -> void:
	if _paused:
		return
	if layers != null:
		_layer_mix(delta, pressure, wet)
	var target: float = 0.42 if focus else 1.0
	# 木敲时压到 Mixer.COUNT_DUCK，约 30 毫秒压下，不收到零。
	if solo:
		target = minf(target, Mixer.COUNT_DUCK)
	_duck = move_toward(_duck, target, delta * (3.8 if target > _duck else (22.0 if solo else 15.0)))
	if front != null:
		var level: float = 0.35 if current in ["battle", "seal"] else 0.60
		_front_level = move_toward(_front_level, level, delta * 1.60)
	if tails != null:
		_tail_level = move_toward(_tail_level, 0.0, delta * 1.80)
		if _tail_level <= 0.0:
			_drop_tail()
	refresh()


func refresh() -> void:
	var gain: float = float(_mix.volume.music) * _duck * _mix.background_gain
	if front != null:
		front.volume_linear = _front_level * gain
	if tails != null:
		tails.volume_linear = _tail_level * gain


func _layer_mix(delta: float, pressure: float, wet: bool) -> void:
	var hands: float = smoothstep(0.16, 0.70, pressure)
	var rim: float = 1.0 if wet else smoothstep(0.59, 1.02, pressure)
	var target: Vector3 = Vector3(1.0, HANDS * hands, RIM * rim).normalized()
	gains = gains.lerp(target, 1.0 - exp(-4.4 * delta)).normalized()
	# 打击和拨弦填进了底轨的空拍。等功率合层实测少 1.1 / 1.3 LU，随实际推子补回。
	var trim_db: float = 1.1 * gains.y / (HANDS * gains.x) + 0.2 * gains.z / (RIM * gains.x)
	for i: int in 3:
		layers.set_sync_stream_volume(i, linear_to_db(maxf(0.0001, gains[i])) + trim_db)
