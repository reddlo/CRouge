extends SceneTree
## 深查八：声音。真的 HeavyAudio（headless 下是哑驱动，播放器照样走），不听，只数：
##   同时响的短音不超过上限；四倍速把一整场日志灌进去，排着的数声有数、打完几秒内放完；
##   一场接一场、暂停、中途切页，播放器和总线不越攒越多；中途切页短音全停、木板声和雨收掉；
##   四条音量各设到 0，那一条上的每个播放器音量真是 0（总音量是整条静音）；
##   规则日志里声音该认得的都认得（掉出板外、第五桶以后）。
##   godot --headless --path . -s tests/deep/audio_deep.gd
## 有没过的退出码 1。

const Events := preload("res://src/audio/events.gd")
const Mixer := preload("res://src/audio/mixer.gd")

var fails: Array[String] = []
var count := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	count += 1
	if not cond:
		fails.append(what)


func _run() -> void:
	for name: String in ["cues_known", "flood_fast", "no_pileup", "leave_mid_battle", "zero_is_silent"]:
		var before := fails.size()
		await call(name)
		print("%s %s" % ["过" if fails.size() == before else "没过", name])
	for f: String in fails:
		print("失败：", f)
	print("声音深查 %d 条，失败 %d 条" % [count, fails.size()])
	quit(1 if not fails.is_empty() else 0)


func _log(name: String) -> Dictionary:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/battles/%s.json" % name))
	var r: Dictionary = RunBattle.run(rec.me, rec.foe, {"line": int(rec.line), "nails": int(rec.nails), "log": true})
	return {"opts": {"line": int(rec.line), "nails": int(rec.nails)}, "log": r["log"]}


func _audio() -> Node:
	var a: Node = load("res://src/audio/audio.gd").new()
	root.add_child(a)
	await process_frame
	return a


func _live(a: Node) -> int:
	var n := 0
	for v in a._mix.voices:
		if v.live():
			n += 1
	return n


## 委托「多出来的一粒」把块分一半到外面，最外一段那一半掉出板外（减／掉）；要装五桶以上的局会报第五桶。
func cues_known() -> void:
	ok(Events.cue({"k": "减", "n": 15, "o": "1/3/方", "s": "1:8", "x": {"how": "掉"}}) != "?", "块掉出板外，声音认得")
	for n in [1, 4, 5, 6, 9]:
		ok(Events.cue({"k": "声", "n": n, "o": "0", "s": "垫子", "x": {}}) != "?", "装满第 %d 桶，声音认得" % n)
	for act in RunFlow.CAN.values():
		for what in act:
			ok(Events.ui({"do": what}, false) != "?", "动作 %s 没做成时有回应" % what)


## 四倍速：一帧里好几条日志。短音不超过十二个，排队的数声有上限，打完以后几秒内放完。
func flood_fast() -> void:
	var a := await _audio()
	var b := _log("day8-1")
	a.begin_battle(b.opts, 8, "night")
	var peak := 0
	var queue_peak := 0
	var i := 0
	var log: Array = b.log
	var per_frame := maxi(1, ceili(log.size() / (60.0 * 6.0)))     # 整场压在 6 秒里放完，比四倍速还快
	while i < log.size():
		for k in per_frame:
			if i < log.size():
				a.battle_event(log[i])
				i += 1
		a._process(1.0 / 60.0)
		peak = maxi(peak, _live(a))
		queue_peak = maxi(queue_peak, a._pending.size())
	ok(peak <= Mixer.MAX_VOICES, "同时响的短音 %d 个，上限 %d" % [peak, Mixer.MAX_VOICES])
	ok(queue_peak <= 12, "排着等放的数声最多 %d 条" % queue_peak)
	a.end_battle()
	var secs := 0.0
	while not a._pending.is_empty() and secs < 20.0:
		a._process(1.0 / 60.0)
		secs += 1.0 / 60.0
	print("  一场 %d 条日志，同时最多 %d 个短音，排队最多 %d 条，离开战斗后还放了 %.1f 秒" % [log.size(), peak, queue_peak, secs])
	ok(secs <= 4.0, "离开战斗以后排着的声音 %.1f 秒才放完" % secs)
	for n in 30:
		a._process(1.0 / 60.0)
		await process_frame
	ok(a._beds.is_empty(), "打完以后雨和木板声收掉了")
	a.queue_free()
	await process_frame


## 一场接一场，夹着暂停和跳转：播放器、总线不越攒越多。
func no_pileup() -> void:
	var a := await _audio()
	var b := _log("day3-1")
	var marks: Array = []
	for round in 40:
		a.set_music("day")
		a.begin_battle(b.opts, 3, "night")
		for i in mini(120, b.log.size()):
			a.battle_event(b.log[i])
			if i % 7 == 0:
				a._process(1.0 / 60.0)
			if i == 40:
				a.set_battle_paused(true)
			if i == 60:
				a.set_battle_paused(false)
			if i == 80:
				a.seek_battle(b.opts, b.log, 30, 3, "night")
		a.end_battle()
		a.set_music("dusk" if round % 2 == 0 else "title")
		for n in 4:
			a._process(0.5)
			await process_frame
		if round == 4 or round == 39:
			marks.append([a._mix.get_child_count(), AudioServer.bus_count, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	print("  第 5 场后 %s，第 40 场后 %s（混音器下的播放器、总线、节点）" % [marks[0], marks[1]])
	ok(marks[1][0] <= marks[0][0], "播放器从 %d 涨到 %d" % [marks[0][0], marks[1][0]])
	ok(marks[1][1] == marks[0][1], "总线从 %d 变成 %d" % [marks[0][1], marks[1][1]])
	a.queue_free()
	await process_frame
	await process_frame
	ok(AudioServer.bus_count == 1, "声音节点走了以后，私有总线都收掉了（还剩 %d 条）" % AudioServer.bus_count)


## 战斗放到一半切页：短音全停，木板和雨收掉，战斗曲停掉，排着的不再响。
func leave_mid_battle() -> void:
	var a := await _audio()
	var b := _log("day3-1")
	a.begin_battle(b.opts, 3, "night")
	for i in mini(90, b.log.size()):
		a.battle_event(b.log[i])
	a._process(1.0 / 60.0)
	a.end_battle()
	var battle_voices := 0
	for v in a._mix.voices:
		if v.live() and not v.group in ["ui", "resident"]:
			battle_voices += 1
	ok(battle_voices == 0, "切页以后还有 %d 个战斗短音在响" % battle_voices)
	ok(a._beds.is_empty() and a._pending.is_empty(), "切页以后雨、木板声、排着的数声都没了")
	ok(a._music.current == "", "切页以后战斗曲停了（现在是 %s）" % a._music.current)
	a.queue_free()
	await process_frame


## 音量设到 0 真没声：一条条试。
func zero_is_silent() -> void:
	for track in ["master", "music", "sfx", "ambient"]:
		var a := await _audio()
		var b := _log("day3-1")
		a.set_volume(track, 0.0)
		a.set_music("day")
		a.begin_battle(b.opts, 3, "night")
		for i in mini(200, b.log.size()):
			a.battle_event(b.log[i])
			if i % 5 == 0:
				a._process(1.0 / 30.0)
		a.ui_event({"do": "buy"}, true)
		a._process(1.0 / 30.0)
		var loud: Array = []
		match track:
			"master":
				var bus := AudioServer.get_bus_index(a._mix.out_bus)
				if not AudioServer.is_bus_mute(bus):
					loud.append("总线没静音")
			"music":
				for p in [a._music.front, a._music.tails]:
					if p != null and p.volume_linear > 0.0001:
						loud.append("音乐 %.3f" % p.volume_linear)
			"sfx":
				for v in a._mix.voices:
					if v.live() and v.player.volume_linear > 0.0001:
						loud.append("短音 %s %.3f" % [v.key, v.player.volume_linear])
				for k in [1, 2]:
					if a._beds.size() > k and a._beds[k].volume_linear > 0.0001:
						loud.append("木板声 %.3f" % a._beds[k].volume_linear)
				if a.preview_sfx():
					loud.append("试听还响")
			"ambient":
				if not a._beds.is_empty() and a._beds[0].volume_linear > 0.0001:
					loud.append("雨 %.3f" % a._beds[0].volume_linear)
		ok(loud.is_empty(), "%s 设到 0 还有声：%s" % [track, "、".join(loud)])
		a.queue_free()
		await process_frame
