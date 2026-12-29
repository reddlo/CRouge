extends SceneTree
## 逐步后从限幅器之后取 0.35 秒。每一步留单独的静音间隙，不让上一步的尾声充数。
const Sound = preload("res://src/shell/sound.gd")
const Battle = preload("res://src/view/battle/battle_view.gd")
const Fixtures = preload("res://tests/view/battle/fixtures.gd")
const Events = preload("res://src/audio/events.gd")
const Audio = preload("res://src/audio/audio.gd")
const TARGET := 24

var sound: Sound = Sound.new()
var battle: BattleView = BattleView.new()
var audio: Audio
var capture: AudioEffectCapture
var entry: AudioStreamPlayer
var bus: int
var active: bool = false
var key: String = ""
var frame_count: int = 0
var rate: int
var peak: float = 0.
var low: float = 1.
var heard: int = 0
var steps: int = 0
var sampled: int = 0
var deadline: int


func _initialize() -> void:
	_setup.call_deferred()


func _setup() -> void:
	root.add_child(sound)
	root.add_child(battle)
	audio = sound.audio as Audio
	# 暂停后音乐与雨仍在播放。这里只验该步的短音，单独隔离音效轨。
	audio.set_volume("music", 0.)
	audio.set_volume("ambient", 0.)
	var s: Dictionary = Fixtures.battle("day1-0")
	if not battle.setup(s.me, s.foe, s.log, Fixtures.items(), s.opts):
		quit(1)
		return
	sound.attach_battle(battle, s.opts, s.log, 1, "night")
	entry = audio._music.front
	battle.pause()
	sound._watch_battle()
	rate = int(AudioServer.get_mix_rate())
	bus = AudioServer.get_bus_index(audio._mix.out_bus)
	capture = AudioEffectCapture.new()
	capture.buffer_length = 2.
	AudioServer.add_bus_effect(bus, capture)
	deadline = Time.get_ticks_msec() + 28000


func _process(_delta: float) -> bool:
	if capture == null:
		return false
	if Time.get_ticks_msec() > deadline:
		_finish()
		return false
	var n: int = capture.get_frames_available()
	if n == 0:
		return false
	var pcm: PackedVector2Array = capture.get_buffer(n)
	frame_count += n
	if not active:
		if frame_count > rate * .10:
			_step()
		return false
	for f: Vector2 in pcm:
		peak = maxf(peak, maxf(absf(f.x), absf(f.y)))
	if frame_count > rate * .35:
		frame_count = 0
		active = false
		audio._mix.stop_voices(true)
		if key != "":
			steps += 1
		sampled += 1
		low = minf(low, peak)
		if peak > .001:
			heard += 1
		else:
			printerr("逐步无声，日志 ", battle.replay.cursor, "，", battle.frame.kind)
		if steps == TARGET:
			_finish()
	return false


func _step() -> void:
	battle.step()
	frame_count = 0
	active = true
	peak = 0.
	key = Events.cue(battle.replay.score.events[battle.replay.cursor])


func _finish() -> void:
	var same: bool = audio._music.front == entry
	var ok: bool = steps == TARGET and heard == sampled and same and capture.get_discarded_frames() == 0
	print("逐步总线 %d/%d 有声，最小峰值 %.1f dBFS，音乐保持 %s" %
			[heard, sampled, linear_to_db(maxf(low, .000001)), str(same)])
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	capture = null
	sound.free()
	battle.free()
	await create_timer(.12).timeout
	quit(0 if ok else 1)
