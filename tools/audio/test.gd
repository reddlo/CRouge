## headless 测试。实际资源也一并解码，避免「表里有，包里找不到」。
extends SceneTree

const Sound = preload("res://src/audio/audio.gd")
const E = preload("res://src/audio/events.gd")
const Bank = preload("res://src/audio/bank.gd")
const Music = preload("res://src/audio/music.gd")
const Mixer = preload("res://src/audio/mixer.gd")
const BATTLES := "res://tests/fixtures/battles/"

var audio: Sound
var errors: int = 0
var assertions: int = 0


func _initialize() -> void:
	call_deferred("_test")


func check(ok: bool, why: String) -> void:
	assertions += 1
	if not ok:
		errors += 1
		printerr("失败 ", why)


func _test() -> void:
	var before: int = AudioServer.bus_count
	audio = Sound.new()
	root.add_child(audio)
	check(AudioServer.bus_count == before + 4, "独立总线")
	_load_clips()
	_routing()
	_fixtures()
	_board()
	_count()
	_release()
	_fast_forward()
	_pool()
	_music()
	_layer_mix()
	_ui()
	_speech()
	audio.free()
	check(AudioServer.bus_count == before, "移除声音后总线回收")
	print("声音 %d 项断言，%d 错误" % [assertions, errors])
	quit(0 if errors == 0 else 1)


func _load_clips() -> void:
	for key: String in Bank.CUES:
		var row: Array = Bank.CUES[key]
		var count: int = row[0]
		var loop: bool = row[2] in ["air", "beam"]
		for i: int in range(1, count + 1):
			var file: String = key if count == 1 else "%s-%d" % [key, i]
			var clip: AudioStreamOggVorbis = audio._mix.clip("res://assets/audio/sfx/" + file + ".ogg", loop)
			check(clip != null, file)
			if clip != null:
				check(absf(clip.get_length() * 1000.0 - float(row[3])) < 30.0, file + " 时长")
				check(clip.loop == loop, file + " 循环")


func _routing() -> void:
	check(E.cue({"k": "应", "s": "1:板2"}) == "plank", "板材生效")
	check(E.cue({"k": "钉"}) == "pin", "钉块不同于崩钉")
	check(E.cue({"k": "减", "x": {"how": "吞"}}) == "", "吞一口只响一次")
	check(E.cue({"k": "声", "n": 4}) == "four", "第四声")
	check(E.cue({"k": "完", "n": -1}) == "draw", "平局")
	check(E.side({"k": "移", "o": "0/1/圆", "x": {"to": "1/1/圆"}}) == 1, "过板随落点")
	check(E.side({"k": "变", "o": "0/1/圆", "s": "1:板1", "x": {"to": "方"}}) == 0, "变形留在原处")
	check(E.cue({"k": "口", "x": {"how": "坏"}}) == "?", "拒绝未知状态")
	for calls: int in [0, 1, 2]:
		check(E.spill_gain(calls) < E.spill_gain(calls + 1), "水多时洒得响")
		check(E.pitch("spill", calls) > E.pitch("spill", calls + 1), "水多时洒得久")
	for shape: String in ["方", "圆", "软", "气"]:
		var e: Dictionary = {"k": "落", "o": "0/1/" + shape}
		check(E.cue(e) == E.FALL[shape], "落" + shape)
		var last: float = 2.0
		for n: int in [1, 8, 27, 65, 130, 200, 660]:
			var pitch: float = E.pitch(E.cue(e), n)
			check(last > pitch, "%s %d 应更低" % [shape, n])
			last = pitch


func _fixtures() -> void:
	var total: int = 0
	var files: PackedStringArray = DirAccess.get_files_at(BATTLES)
	for file: String in files:
		if not file.ends_with(".json"):
			continue
		var source: String = FileAccess.get_file_as_string(BATTLES.path_join(file))
		var data: Dictionary = JSON.parse_string(source)
		audio.begin_battle(data, int(data.day))
		var tick: int = 0
		for event: Dictionary in data.log:
			var key: String = E.cue(event)
			check(key == "" or Bank.CUES.has(key), "%s 第 %d 条 %s" % [file, event.i, key])
			audio._process(0.1 * (int(event.t) - tick))
			tick = int(event.t)
			audio.battle_event(event)
			if event.has("d"):
				check(audio._diff == int(event.d), "%s 第 %d 条压力" % [file, event.i])
			if event.k == "压":
				check(audio._diff == int(event.x.me - event.x.foe), file + " 压")
			total += 1
		check(not audio._active, file + " 结束")
		check(audio._diff == int(data.result.pressure[0] - data.result.pressure[1]), file + " 最终压力")
		audio.end_battle()
	check(total >= 3000, "真实样例数量")
	print("战斗样例 %d 场，%d 条日志" % [files.size(), total])


func _board() -> void:
	var e: Dictionary = {"k": "压", "n": 0, "x": {"me": 140, "foe": 0, "line": 100}}
	audio.begin_battle({"line": 100, "nails": 1}, 8)
	audio.battle_event(e)
	audio._process(.3)
	check(audio._tilt == 0.0 and audio._beds[1].volume_linear == 0.0, "有钉时静止")
	audio.battle_event({"k": "崩", "n": 0, "x": {"diff": 140}})
	audio._process(.06)
	check(audio._tilt > 0.0 and audio._tilt < audio._target, "平滑过渡")
	check(audio._beds[1].pitch_scale < 1.0 and audio._mix.beam_pan.pan > .2, "我低")
	e.x.foe = 280
	audio.battle_event(e)
	audio._process(.3)
	check(audio._beds[1].pitch_scale > 1.0 and audio._mix.beam_pan.pan < -.2, "对面低")
	audio.set_battle_paused(true)
	audio._process(.2)
	check(not audio._beds[0].stream_paused and audio._beds[1].stream_paused, "暂停只冻结木板")
	audio.set_battle_paused(false)
	check(not audio._beds[0].stream_paused, "恢复")
	audio.seek_battle({"line": 100}, [e, {"k": "落", "d": 44}], 0)
	check(audio._diff == -140 and audio._motion == 0.0, "静默回看")
	audio.set_volume("ambient", 0.0)
	audio._process(.25)
	check(audio._beds[0].volume_linear == 0.0, "只关雨")
	check(audio._beds[1].volume_linear > 0.0, "音效保留")
	audio.set_volume("ambient", 1.0)


func _count() -> void:
	audio.begin_battle({"line": 180})
	audio._process(.25)
	audio.battle_event({"k": "沾", "n": 0, "o": "0"})
	audio.battle_event({"k": "声", "n": 3, "o": "0"})
	for i: int in 4:
		audio._process(1.0 / 60.0)
		audio._mix._process(1.0 / 60.0)
	check(audio._beds[0].volume_linear > 0.0 and audio._beds[0].volume_linear < 0.4 * audio._mix.volume.ambient * 0.26,
		"数数时雨压低不收到零")
	for voice: Mixer.Voice in audio._mix.voices:
		if voice.live() and voice.group != "count":
			check(is_equal_approx(voice.player.volume_linear, voice.level * minf(0.25, Mixer.FOCUS_DUCK)) \
				or is_equal_approx(voice.player.volume_linear, voice.level * 0.25), "数数时其他音效跟着压低 %s" % voice.key)
	audio.battle_event({"k": "完", "n": 0})
	check(audio._pending.size() == 1, "胜利等第三声")
	audio.end_battle()
	audio._process(.5)
	check(audio._pending.is_empty() and audio._mix.last_take.has("win"), "末声后播胜利")
	audio.begin_battle({"line": 180})
	audio.battle_event({"k": "声", "n": 2, "o": "1"})
	audio.battle_event({"k": "断", "n": 10, "o": "1"})
	audio._process(.5)
	check(audio._mix.last_take.has("cut") and audio._beds[0].volume_linear > 0., "断声后雨回来")


## 木敲压低而不收：雨、板、正在响的短音压到三四成，30 毫秒内压下，不掐断；木敲期间新来的落块照常响；
## 木敲尾巴里就开始渐回，不一帧跳回；斗响后的让位也是渐回。
func _release() -> void:
	var dt: float = 1.0 / 60.0
	audio.begin_battle({"line": 180})
	audio._process(.3)
	var full: float = audio._beds[0].volume_linear
	audio.battle_event({"k": "落", "n": 30, "o": "0/1/圆", "d": 30})
	var hit: Mixer.Voice
	for v: Mixer.Voice in audio._mix.voices:
		if v.key == "round" and v.live():
			hit = v
	var hit_full: float = hit.player.volume_linear if hit != null else 0.0
	audio.battle_event({"k": "声", "n": 1, "o": "0"})
	var sample: float = float(Bank.CUES.one[3]) * .001
	var t: float = 0.0
	var low: float = 1.0
	var ducked_at: float = -1.0
	var back_at: float = -1.0
	var step_up: float = 0.0
	var last: float = audio._beds[0].volume_linear
	var kept: bool = true
	var during: bool = false
	while t < sample + 0.3:
		audio._process(dt)
		if audio._mix.has_method("_process"):
			audio._mix._process(dt)
		t += dt
		var rain: float = audio._beds[0].volume_linear
		if t < sample:
			low = minf(low, rain / full)
		if ducked_at < 0.0 and rain <= full * 0.45:
			ducked_at = t
		if ducked_at > 0.0 and back_at < 0.0 and rain > last + 0.0001:
			back_at = t
		step_up = maxf(step_up, (rain - last) / full)
		last = rain
		if t < 0.1:
			kept = kept and hit.key == "round" and hit.player.playing and hit.player.volume_linear > 0.25 * hit_full
		if is_equal_approx(t, 5 * dt):
			audio.battle_event({"k": "落", "n": 30, "o": "1/1/方", "d": 0})
			during = _live_key("square")
	check(low >= 0.25, "木敲时雨压低不收掉（最低 %.0f%%）" % (low * 100.0))
	check(ducked_at > 0.0 and ducked_at <= 0.05, "木敲 50 毫秒内压下（%.3f 秒）" % ducked_at)
	check(back_at > 0.0 and back_at < sample - 0.02, "木敲尾巴里雨已开始回来（%.3f 秒，样本 %.2f 秒）" % [back_at, sample])
	check(step_up <= 0.4, "雨渐回，一帧最多回 %.0f%%" % (step_up * 100.0))
	check(kept, "正在响的落块跟着压低，不掐断")
	check(during, "木敲期间新来的落块照常响")
	audio.end_battle()
	audio.begin_battle({"line": 180})
	audio._process(.3)
	audio.battle_event({"k": "声", "n": 1, "o": "0"})
	audio.battle_event({"k": "断", "n": 10, "o": "0"})
	var cut_at: float = -1.0
	t = 0.0
	while t < 0.5 and cut_at < 0.0:
		audio._process(dt)
		t += dt
		if audio._pending.is_empty():
			cut_at = t
	# 斗响等最后一下敲击落定（一下木敲 15 毫秒起头 + 30 毫秒），不等舀水尾巴；比画面晚不超过 120 毫秒。
	check(cut_at >= 0.045 - 0.001 and cut_at <= 0.12, "排着的断声等木敲敲完就放（%.3f 秒）" % cut_at)
	audio._process(.5)
	if audio._mix.has_method("_process"):
		audio._mix._process(.5)
	audio.battle_event({"k": "沾", "n": 0, "o": "1"})
	check(absf(audio._beds[0].volume_linear - full * 0.30) < 0.001, "斗响时雨让位")
	audio.battle_event({"k": "落", "n": 30, "o": "1/1/方", "d": -30})
	var knock: Mixer.Voice
	for v: Mixer.Voice in audio._mix.voices:
		if v.key == "square" and v.live():
			knock = v
	var top: float = knock.level * float(audio._mix.volume.sfx)
	var jump_rain: float = 0.0
	var jump_hit: float = 0.0
	var rain_was: float = audio._beds[0].volume_linear
	var hit_was: float = knock.player.volume_linear
	for i: int in 60:
		audio._process(dt)
		if audio._mix.has_method("_process"):
			audio._mix._process(dt)
		jump_rain = maxf(jump_rain, (audio._beds[0].volume_linear - rain_was) / full)
		rain_was = audio._beds[0].volume_linear
		if knock.player.playing:
			jump_hit = maxf(jump_hit, (knock.player.volume_linear - hit_was) / top)
			hit_was = knock.player.volume_linear
	check(jump_rain <= 0.4 and absf(audio._beds[0].volume_linear - full) < 0.001, "斗响完雨渐回原电平（一帧 %.0f%%）" % (jump_rain * 100.0))
	check(jump_hit <= 0.4, "斗响完细响渐回（一帧 %.0f%%）" % (jump_hit * 100.0))
	audio.end_battle()
	# 最后一声木敲和胜负之间也不留空：板和雨等胜负真响起来才收。
	audio.begin_battle({"line": 180})
	audio._process(.3)
	audio.battle_event({"k": "声", "n": 3, "o": "0"})
	audio.battle_event({"k": "完", "n": 0})
	var rain_at_result: float = -1.0
	for i: int in 90:
		var queued: bool = not audio._pending.is_empty()
		var rain_before: float = audio._beds[0].volume_linear if not audio._beds.is_empty() else 0.0
		audio._process(dt)
		if queued and audio._pending.is_empty():
			rain_at_result = maxf(rain_before, audio._beds[0].volume_linear if not audio._beds.is_empty() else 0.0)
	check(rain_at_result > 0.0, "末声和胜负之间雨还在（%.3f）" % rain_at_result)
	for i: int in 60:
		audio._process(dt)
	check(audio._beds.is_empty(), "胜负响起后板和雨收掉")
	audio.end_battle()


func _live_key(key: String) -> bool:
	for v: Mixer.Voice in audio._mix.voices:
		if v.key == key and v.live():
			return true
	return false


func _fast_forward() -> void:
	var opts: Dictionary = {"line": 180}
	var burst: Array = [
		{"k": "声", "n": 1, "o": "1"},
		{"k": "抢", "n": 10, "o": "1"},
		{"k": "抢", "n": 5, "o": "1"},
		{"k": "声", "n": 2, "o": "1"},
		{"k": "声", "n": 3, "o": "1"},
		{"k": "完", "n": 1},
	]
	audio.begin_battle(opts)
	for e: Dictionary in burst:
		audio.battle_event(e)
	audio._process(.35)
	var take: int = audio._mix.last_take.steal
	check(audio._pending.size() == 4 and audio._water_gap > 0., "第一瓢水响独立")
	audio._process(.12)
	check(audio._pending.size() == 3 and audio._mix.last_take.steal != take, "第二瓢不同")
	audio._process(.12)
	check(audio._pending.size() == 2 and audio._hold > 0., "第二声等水响")
	audio._process(.38)
	check(audio._pending.size() == 1 and audio._hold > 0., "第三声等第二声")
	audio._process(.42)
	check(audio._pending.is_empty() and audio._mix.last_take.has("lose"), "快进仍有结果")
	audio.seek_battle(opts, burst, 1, 8, "wild")
	check(audio._music.current == "battle", "第八天非夜战回看不进封口")
	audio.seek_battle(opts, burst, 5)
	check(not audio._active and audio._beds.is_empty() and audio._music.current == "", "回看至完静默")


func _pool() -> void:
	audio.begin_battle({"line": 180})
	var mix: Mixer = audio._mix
	for i: int in 24:
		var last: int = int(mix.last_take.get("square", 0))
		check(mix.fire("square") and mix.last_take.square != last, "变体不连播")
		mix.stop_voices()
	for i: int in 3:
		check(mix.fire("square"), "未满上限")
	check(not mix.fire("square"), "同名上限")
	for key: String in ["roll", "push", "carve", "open", "drain", "tide", "rise", "stick"]:
		for i: int in 2:
			mix.fire(key)
	check(mix.voices.size() == Mixer.MAX_VOICES, "全局同时数")
	check(mix.fire("one"), "垫子抢占低优先级")
	audio.set_volume("master", 0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(mix.out_bus)), "总静音")
	audio.set_volume("master", 1.0)
	audio.end_battle()


func _music() -> void:
	var m: Music = audio._music
	for id: String in ["title", "day", "dusk", "seal", "ending"]:
		audio.set_music(id)
		audio._process(0.6)
		var p: AudioStreamPlayer = m.front
		check(m.current == id and p.playing and p.volume_linear > 0., id + " 播放")
		check(m.tails == null, id + " 上一首已收")
		var clip: AudioStreamOggVorbis = p.stream as AudioStreamOggVorbis
		check(clip.loop == (id != "ending") and clip.loop_offset == 0., id + " 循环")
		check(absf(clip.get_length() - float(Music.Bank.TRACKS[id][1])) < .03, id + " 曲长")
		audio.set_music(id)
		check(p == m.front, id + " 同场景不重启")
	audio.finish_ending()
	check(m.front == null and m.tails == null, "末句黑屏无音乐")
	audio.begin_battle({"line": 100, "nails": 2}, 8)
	check(m.current == "seal", "第八晚")
	audio.battle_event({"k": "崩", "n": 1, "x": {"diff": 44}})
	check(m.current == "seal", "仍有钉")
	audio.battle_event({"k": "崩", "n": 0, "x": {"diff": 90}})
	check(m.current == "battle", "最后一根崩后进三层")
	audio.end_battle()
	audio.begin_battle({"line": 100}, 8, "wild")
	check(m.current == "battle", "第八天小板不提前泄露封口曲")
	var first_pos: float = m.entry
	audio.end_battle()
	audio.begin_battle({"line": 100})
	check(not is_equal_approx(first_pos, m.entry), "下一场从另一乐句进")


func _power(clip: AudioStreamSynchronized, at: float) -> float:
	var p: AudioStreamPlayback = clip.instantiate_playback()
	p.start(at)
	# 第三轨开头留了三格空拍，覆盖整秒再查。
	var frames: PackedVector2Array = p.mix_audio(1.0, int(AudioServer.get_mix_rate()))
	var total: float = 0.0
	for f: Vector2 in frames:
		total += f.length_squared()
	p.stop()
	return total


func _layer_mix() -> void:
	var m: Music = audio._music
	check(m.layers.stream_count == 3, "三条同钟")
	audio._process(.9)
	check(m.gains == Vector3.RIGHT, "板平只留底")
	audio.battle_event({"k": "压", "n": 0, "x": {"me": 50, "foe": 0, "line": 100}})
	audio._process(.9)
	check(m.gains.y > .2 and m.gains.z == 0., "歪时加手拍")
	audio.battle_event({"k": "沾", "n": 0, "o": "0", "x": {"diff": 104}})
	audio._process(.9)
	check(m.gains.z > .36 and is_equal_approx(m.gains.length(), 1.), "沾水时三层等功率")
	for i: int in 3:
		for j: int in 3:
			m.layers.set_sync_stream_volume(j, 0.0 if i == j else -80.0)
		check(_power(m.layers, 0.) > .5, "分轨 %d 解码出声" % (i + 1))
		m.layers.set_sync_stream_volume(i, -80.0)
		check(_power(m.layers, 0.) < .0001, "分轨 %d 可独立静音" % (i + 1))
	audio.set_battle_paused(true)
	audio._process(.2)
	check(not m.front.stream_paused and m.front.volume_linear > 0., "暂停时音乐低声续播")
	audio.set_battle_paused(false)
	audio._process(.5)
	var music_full: float = m.front.volume_linear
	audio.battle_event({"k": "声", "n": 1, "o": "0"})
	audio._process(.05)
	var ratio: float = m.front.volume_linear / music_full
	check(ratio > .2 and ratio < .45, "数声时音乐压低不收到零（%.2f）" % ratio)
	audio._process(.7)
	check(m.front.volume_linear > 0., "数完音乐恢复")
	audio.set_volume("music", 0.)
	check(m.front.volume_linear == 0. and audio._beds[0].volume_linear > 0., "音乐与雨独立")
	audio.set_volume("music", 1.)
	audio.end_battle()


func _ui() -> void:
	var actions: Dictionary = {
		"拿起": "lift", "放下": "place", "放不下": "reject", "买": "buy", "卖": "sell",
		"合并": "merge", "套进去": "nest", "换件": "swap-part", "翻页": "page",
	}
	for label: String in actions:
		check(audio.ui_event(label), label)
		check(audio._mix.last_take.has(actions[label]), "中文界面事件 " + label)
	for action: String in ["buy", "move", "bag", "sell", "merge", "nest", "take_out", "swap_part",
			"scrap", "reroll", "go", "choose", "pick", "leave", "fight", "next"]:
		check(audio.ui_event({"do": action}), "动作 " + action)
	var prev: int = audio._mix.last_take.reject
	check(audio.ui_event({"do": "buy"}, false), "拒绝操作")
	check(audio._mix.last_take.reject != prev, "失败提示不重复")
	audio._mix.stop_voices(true)


func _speech() -> void:
	var path: String = "res://data/story/barks.json"
	var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var people: Dictionary = story.people
	check(people.size() == 20 and Bank.PEOPLE.size() == 20, "对齐二十位居民")
	audio.set_music("day")
	audio._process(.9)
	var before: float = audio._music.front.volume_linear
	for who: String in people:
		check(Bank.PEOPLE.has(who), "登记 " + who)
		var key: String = Bank.PEOPLE[who]
		var row: Array = Bank.CUES[key]
		check(row[0] >= 3 and row[0] <= 4, "变体 " + who)
		check(audio.speak(who), "无台词的招呼 " + who)
		var short: float = audio._speech
		var prev: int = audio._mix.last_take[key]
		check(audio.speak(who, "一二三四五六七八九十".repeat(6)), "长句 " + who)
		check(audio._speech > short, "句长改变时长 " + who)
		check(audio._mix.last_take[key] != prev, "变体不连播 " + who)
	for alias: String in ["薄的", "厚的", "小的"]:
		check(audio.speak(alias, "嗯。"), "剧情别名 " + alias)
	check(not audio.speak(null) and not audio.speak("你"), "无署名与提手静音")
	var live: int = 0
	for v: Mixer.Voice in audio._mix.voices:
		if v.live() and v.group == "resident":
			live += 1
	check(live == 1, "跳句不叠居民")
	audio._process(.08)
	check(audio._music.front.volume_linear < before, "对白时配乐退后")
	audio._process(.9)
	check(is_equal_approx(audio._music.front.volume_linear, before), "对白完配乐恢复")
	audio.finish_ending()
