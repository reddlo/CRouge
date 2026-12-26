## headless 测试。实际资源也一并解码，避免「表里有，包里找不到」。
extends SceneTree

const Sound = preload("res://src/audio/audio.gd")
const E = preload("res://src/audio/events.gd")
const Bank = preload("res://src/audio/bank.gd")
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
	_pool()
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
	check(E.cue({"k": "口", "x": {"how": "坏"}}) == "?", "拒绝未知状态")
	for shape: String in ["方", "圆", "软", "气"]:
		var e: Dictionary = {"k": "落", "o": "0/1/" + shape}
		check(E.cue(e) == E.FALL[shape], "落" + shape)
		var last: float = 2.0
		for n: int in [1, 8, 27, 65, 130, 200, 660]:
			e.n = n
			var pitch: float = E.weight_pitch(e)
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
	check(audio._beds[0].stream_paused, "暂停")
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
	for p: AudioStreamPlayer in audio._beds:
		check(p.volume_linear == 0.0, "数数时背景全收掉")
	for voice: Mixer.Voice in audio._mix.voices:
		if voice.live() and voice.group != "count":
			check(voice.player.volume_linear == 0.0, "数数时其他音效全收掉")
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


const Mixer = preload("res://src/audio/mixer.gd")


func _pool() -> void:
	audio.begin_battle({"line": 180})
	var mix: Mixer = audio._mix
	for i: int in 24:
		var last: int = int(mix.last_take.get("square", 0))
		check(mix.fire("square") and mix.last_take.square != last, "变体不连播")
		mix.stop_battle(false)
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
