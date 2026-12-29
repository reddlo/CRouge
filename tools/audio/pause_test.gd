extends SceneTree
## 直接调用设置页的拖动、提交和取消逻辑。声音由正式私有总线采集。
const Sound = preload("res://src/shell/sound.gd")
const Audio = preload("res://src/audio/audio.gd")
const Settings = preload("res://src/view/screens/settings.gd")
const Battle = preload("res://src/view/battle/battle_view.gd")
const Fixtures = preload("res://tests/view/battle/fixtures.gd")

class FastBattle extends Control:
	signal event_hit(e: Dictionary)
	var clock: float = 0.
	var speed: float = 1.
	var effective_speed: float = 3.
	var playing: bool = true
	var ready_to_play: bool = true
	var replay: Dictionary = {"cursor": 0}


var sound: Sound = Sound.new()
var settings: Settings = Settings.new()
var battle: BattleView = BattleView.new()
var prefs: Dictionary = {"music": 100, "ambient": 100, "sfx": 100, "master": 100}
var capture: AudioEffectCapture = AudioEffectCapture.new()
var audio: Audio
var checks: int = 0
var errors: int = 0
var saves: int = 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("失败 ", reason)


func _run() -> void:
	root.add_child(sound)
	root.add_child(battle)
	root.add_child(settings)
	settings.hide()
	settings.acted.connect(_commit)
	audio = sound.audio as Audio
	sound.volumes(prefs)
	var b: Dictionary = Fixtures.battle("day3-1")
	if not battle.setup(b.me, b.foe, b.log, Fixtures.items(), b.opts):
		quit(1)
		return
	sound.attach_battle(battle, b.opts, b.log, 3, "night")
	battle.set_process(false)
	var bus: int = AudioServer.get_bus_index(audio._mix.out_bus)
	capture.buffer_length = 5.
	AudioServer.add_bus_effect(bus, capture)
	await _pause()
	_drag_volumes()
	await _effects()
	_short_click()
	_count_priority()
	await _resume()
	_speed(b)
	_review(b)
	_end_step(b)
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	settings.free()
	battle.free()
	sound.free()
	await create_timer(.2).timeout
	print("暂停试听 %d 项，%d 错误" % [checks, errors])
	quit(1 if errors else 0)


func _settings() -> void:
	var data: Dictionary = {"phase": "settings", "body": prefs.duplicate(), "settings": {"motion": 0}}
	settings.show_view(data)
	sound.on_view(data, settings)


func _commit(action: Dictionary) -> void:
	sound.on_page_turn()
	prefs[action.key] = int(action.value)
	saves += 1
	sound.volumes(prefs)
	_settings()


func _drag(key: String, value: int) -> void:
	var x: float = _slider_x(value)
	settings.focus_id = key
	settings.pointer = Vector2(x, 0.)
	settings.click(true)
	sound._process(.016)


## 滑条坐标跟设置页走（原来写死 84 + 6.5 × 值，设置页重排后滑条改到 50 起、540 宽，拖到的值全错了）。
func _slider_x(value: int) -> float:
	return Settings.SLIDER_X + Settings.SLIDER_W * value / 100.


func _move(value: int) -> void:
	settings.point_at(Vector2(_slider_x(value), 0.))
	sound._process(.016)


func _peak() -> float:
	var n: int = capture.get_frames_available()
	check(n > 0 and capture.get_discarded_frames() == 0, "采集连续")
	var peak: float = 0.
	for f: Vector2 in capture.get_buffer(n):
		peak = maxf(peak, maxf(absf(f.x), absf(f.y)))
	return linear_to_db(maxf(peak, .000001))


func _pause() -> void:
	await create_timer(.5).timeout
	var music: AudioStreamPlayer = audio._music.front
	var rain: AudioStreamPlayer = audio._beds[0]
	var normal: Vector2 = Vector2(music.volume_linear, rain.volume_linear)
	var before: float = rain.get_playback_position()
	battle.pause()
	sound.on_view({"phase": "pause"}, null)
	_settings()
	await create_timer(.35).timeout
	var ratios: Vector2 = Vector2(music.volume_linear, rain.volume_linear) / normal
	print("暂停时音乐、雨声相对电平 ", ratios)
	check(audio._paused and audio._active, "暂停不结束战斗")
	check(not music.stream_paused and not rain.stream_paused, "暂停时音乐和雨仍续播")
	check(audio._beds[1].stream_paused and audio._beds[2].stream_paused, "板子冻结")
	check(rain.get_playback_position() > before + .1, "雨声播放位置前进")
	check(ratios.is_equal_approx(Vector2(.4, .4)), "音乐与雨都压到四成")
	check(rain.pitch_scale == 1. and music.pitch_scale == 1., "保留原音调")
	check(not audio._mix.last_take.has("square"), "启动和刚进设置不播样音")


func _drag_volumes() -> void:
	var music: AudioStreamPlayer = audio._music.front
	var rain: AudioStreamPlayer = audio._beds[0]
	var start: Vector2 = Vector2(music.volume_linear, rain.volume_linear)
	_drag("music", 50)
	check(is_equal_approx(music.volume_linear, .5 * start.x), "松手前音乐实时预览")
	check(is_equal_approx(rain.volume_linear, start.y), "拖音乐不改雨")
	_move(20)
	check(is_equal_approx(music.volume_linear, .2 * start.x), "继续拖动音乐")
	check(prefs.music == 100 and saves == 0, "拖动过程不写偏好")
	settings.back()
	sound._process(.016)
	check(is_equal_approx(music.volume_linear, start.x), "取消恢复音乐")
	_drag("ambient", 25)
	check(is_equal_approx(rain.volume_linear, .25 * start.y), "松手前雨声实时预览")
	settings.click(false)
	check(prefs.ambient == 25 and saves == 1, "松手仅提交一次")
	check(is_equal_approx(rain.volume_linear, .25 * start.y), "保存后不再乘一次暂停衰减")
	_drag("sfx", 0)
	check(audio._mix.volume.sfx == 0. and not audio._mix.last_take.has("square"), "拖到零保持无声")
	settings.back()
	sound._process(.016)
	check(audio._mix.volume.sfx == 1., "取消恢复音效")
	_drag("master", 12)
	settings._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	sound._process(.016)
	check(audio._mix.volume.master == 1. and prefs.master == 100, "窗口失焦也能撤销预览")


func _effects() -> void:
	_drag("music", 0)
	settings.click(false)
	_drag("ambient", 100)
	settings.click(false)
	await create_timer(.4).timeout
	capture.clear_buffer()
	await create_timer(.6).timeout
	var rain: float = _peak()
	_drag("ambient", 0)
	settings.click(false)
	await create_timer(.4).timeout
	capture.clear_buffer()
	await create_timer(.2).timeout
	var silent: float = _peak()
	_drag("sfx", 100)
	check(not audio._mix.last_take.has("square"), "按住音效原位置不抢先播放")
	_move(36)
	var sample: int = int(audio._mix.last_take.get("square", 0))
	_move(75)
	check(sample > 0 and sample == audio._mix.last_take.get("square", 0), "一次拖动只触发一声方块")
	await create_timer(.45).timeout
	var effect: float = _peak()
	settings.click(false)
	check(sample == audio._mix.last_take.get("square", 0), "提交不再重复样音")
	await create_timer(.35).timeout
	var extra: float = _peak()
	print("雨声、静音、样音、松手后峰值 dBFS ", [rain, silent, effect, extra])
	check(rain > -65. and silent < -95., "环境轨独立可听、可静音")
	check(effect > -50. and extra < -95., "音效样音可听，松手没有翻页声")
	settings.focus_id = "sfx"
	settings.key(KEY_RIGHT)
	check(prefs.sfx == 80 and audio._mix.last_take.get("square", 0) != sample, "键盘调音效也有新样音")
	_drag("music", 100)
	settings.click(false)
	await create_timer(.45).timeout
	capture.clear_buffer()
	await create_timer(2.8).timeout
	var music: float = _peak()
	print("暂停音乐单轨峰值 dBFS ", music)
	check(music > -65., "音乐轨独立可听")


func _short_click() -> void:
	var last: int = audio._mix.last_take.square
	settings.focus_id = "sfx"
	settings.pointer = Vector2(_slider_x(61), 0.)
	settings.click(true)
	settings.click(false)
	check(prefs.sfx == 61 and last != audio._mix.last_take.square, "同帧点按也有样音")
	last = audio._mix.last_take.square
	_drag("master", 0)
	settings.click(false)
	_drag("sfx", 70)
	settings.click(false)
	_drag("master", 100)
	settings.click(false)
	sound._process(.016)
	check(last == audio._mix.last_take.square, "总静音时不播样音，恢复时也不补")


func _count_priority() -> void:
	var last: int = audio._mix.last_take.square
	audio.battle_event({"k": "声", "n": 1})
	_drag("sfx", 58)
	settings.click(false)
	check(last == audio._mix.last_take.square, "木敲时松手不抢独响")
	audio._process(.34)
	sound._process(.016)
	check(last != audio._mix.last_take.square, "数完再补一次试听")
	last = audio._mix.last_take.square
	sound._process(.016)
	check(last == audio._mix.last_take.square, "补完不再重播")
	audio.battle_event({"k": "声", "n": 2})
	_drag("sfx", 47)
	settings.click(false)
	sound.on_view({"phase": "pause"}, null)
	audio._process(.50)
	_settings()
	sound._process(.016)
	check(last == audio._mix.last_take.square, "离开设置就撤销没响的样音")


func _resume() -> void:
	_drag("ambient", 50)
	settings.click(false)
	var music: AudioStreamPlayer = audio._music.front
	var rain: AudioStreamPlayer = audio._beds[0]
	var entry: float = audio._music.entry
	sound.on_view({"phase": "pause"}, null)
	battle.play()
	battle.set_process(false)
	sound.on_view({"phase": "battle"}, battle)
	await create_timer(.3).timeout
	check(not audio._paused and not audio._beds[1].stream_paused, "恢复板声")
	check(audio._music.front == music and audio._music.entry == entry and audio._beds[0] == rain, "返回不重开")
	check(is_equal_approx(music.volume_linear, .35) and is_equal_approx(rain.volume_linear, .13), "按保存值恢复")
	battle.pause()
	sound.on_view({"phase": "pause"}, null)
	battle.play()
	battle.set_process(false)
	sound.on_view({"phase": "battle"}, battle)
	sound._watch_battle()
	check(not audio._paused, "同帧开关暂停也能恢复")
	sound.on_view({"phase": "map"}, null)


func _speed(b: Dictionary) -> void:
	var fast: FastBattle = FastBattle.new()
	sound.attach_battle(fast, b.opts, b.log, 3, "night")
	var front: AudioStreamPlayer = audio._music.front
	var dt: float = sound.get_process_delta_time()
	fast.clock = .05 + 6. * dt
	sound._watch_battle()
	check(dt > 0. and audio._music.front == front, "三倍空档按 effective_speed 算阈值，不当成跳转")
	check(front.pitch_scale == 1. and audio._beds[0].pitch_scale == 1., "空档加速不升调")
	fast.clock += 2.
	sound._watch_battle()
	check(audio._music.front != front, "实际大跳仍按游标重置")
	sound.on_view({"phase": "map"}, null)
	fast.free()


func _review(b: Dictionary) -> void:
	var opts: Dictionary = b.opts.duplicate()
	opts.review = true
	audio.seek_battle(opts, b.log, 12, 3)
	audio.set_battle_paused(true)
	check(audio._music.front.stream_paused and audio._beds[0].stream_paused, "战后只定位时保持静音")
	audio.end_battle()


func _end_step(b: Dictionary) -> void:
	audio.begin_battle(b.opts, 3)
	audio.set_battle_paused(true)
	audio._process(.25)
	audio.battle_event({"k": "完", "n": 0})
	check(not audio._paused, "胜负后清掉战斗暂停状态")
	audio.end_battle()
	audio.set_music("day")
	audio._process(2.)
	check(is_equal_approx(audio._music.front.volume_linear, .6), "逐步到胜负再离场，白天不沿用暂停衰减")
