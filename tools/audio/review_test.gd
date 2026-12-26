extends SceneTree
## 审查 1、2、5、8 和战后预览接口。真实的声音胶水、逐步时钟和音频池。
const Sound = preload("res://src/shell/sound.gd")
const Battle = preload("res://src/view/battle/battle_view.gd")
const Fixtures = preload("res://tests/view/battle/fixtures.gd")
const Event = preload("res://src/view/screens/event.gd")
const Events = preload("res://src/audio/events.gd")
const Mixer = preload("res://src/audio/mixer.gd")

class Recorder extends "res://src/audio/audio.gd":
	var spoken: Array[String] = []
	var seeks: int = 0

	func speak(who: Variant, text: String = "") -> bool:
		if not super.speak(who, text):
			return false
		spoken.append(str(who) + "|" + text)
		return true

	func seek_battle(opts: Dictionary, events: Array, through: int, day: int = 1, kind: String = "night") -> void:
		seeks += 1
		super.seek_battle(opts, events, through, day, kind)


class PreviewHost extends Control:
	signal preview_opened(view_node: Control)
	signal preview_closed


var sound: Sound = Sound.new()
var audio: Recorder = Recorder.new()
var battle: Battle = Battle.new()
var page: Event = Event.new()
var host: PreviewHost = PreviewHost.new()
var sample: Dictionary
var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("失败 ", message)


func _run() -> void:
	root.add_child(sound)
	sound.set_process(false)
	sound.audio.free()
	sound.audio = audio
	sound.add_child(audio)
	root.add_child(battle)
	root.add_child(page)
	page.hide()
	sample = Fixtures.battle("day1-0")
	if not battle.setup(sample.me, sample.foe, sample.log, Fixtures.items(), sample.opts):
		printerr("战斗画面未能载入样例")
		quit(1)
		return
	_steps()
	_dialogue()
	_blow()
	_actions()
	_shop()
	_ending()
	_preview()
	await process_frame
	await process_frame
	await create_timer(.2).timeout
	page.free()
	host.free()
	battle.free()
	sound.free()
	await create_timer(.12).timeout # 给混音线程留出处理最后一批 stop 的时间。
	print("声音审查回归 %d 项，%d 错误" % [checks, failures])
	quit(1 if failures else 0)


func _live(key: String) -> bool:
	for v: Mixer.Voice in audio._mix.voices:
		if v.live() and v.key == key and v.player.volume_linear > 0.:
			return true
	return false


func _steps() -> void:
	sound.attach_battle(battle, sample.opts, sample.log, 1, "night")
	battle.pause()
	sound._watch_battle()
	var initial: AudioStreamPlayer = audio._music.front
	var audible: int = 0
	var expected: int = 0
	var last: int = -1
	for i: int in 90:
		audio._process(1.)
		audio._mix.stop_voices()
		battle.step()
		sound._watch_battle()
		var index: int = battle.replay.cursor
		if index == last or index < 0:
			break
		last = index
		var key: String = Events.cue(sample.log[index])
		if key == "":
			continue
		expected += 1
		if _live(key):
			audible += 1
	print("第 1 条，逐步保留 %d/%d，误跳转 %d 次" % [audible, expected, audio.seeks])
	check(expected >= 24 and audible == expected, "1 逐步时当前动作短音应保留")
	check(audio.seeks == 0 and audio._music.front == initial, "1 逐步不能重开音乐")
	var before: int = audio.seeks
	battle.step(-1)
	sound._watch_battle()
	check(audio.seeks == before + 1 and audio._paused, "1 真正回退仍应静默还原并暂停")
	check(not _live("square") and not _live("ring"), "1 回退不重放落块或物品响")
	sound.on_view({"phase": "map"}, page)


func _event(data: Dictionary, n: int) -> void:
	page.body = data
	page.spoken = n
	sound.on_view({"phase": "event", "body": data, "top": {"day": 2, "step": 1}}, page)
	sound._watch_speech()


func _overlay() -> void:
	for phase: String in ["pause", "settings", "seen", "pause"]:
		sound.on_view({"phase": phase, "body": {}}, page)
		sound._watch_speech()


func _dialogue() -> void:
	for id: String in ["aige_lend_cash", "biehuang_dust"]:
		var data: Dictionary = Fixtures.read("res://data/story/scenes/" + id + ".json")
		audio.spoken.clear()
		_event(data, 1)
		var first: Array[String] = audio.spoken.duplicate()
		_overlay()
		_event(data.duplicate(true), 1)
		check(audio.spoken == first, "2 暂停回来不重喊开头 " + id)
		page.spoken = data.lines.size()
		sound._watch_speech()
		var reply: Dictionary = data.choices[0].reply
		data.reply = reply
		audio.spoken.clear()
		_event(data, data.lines.size())
		var wanted: String = str(reply.who) + "|" + str(reply.text)
		check(audio.spoken == [wanted], "2 只响答话人的句子 " + id + " 实听 " + str(audio.spoken))
		_overlay()
		_event(data, data.lines.size())
		check(audio.spoken == [wanted], "2 答复刷新和暂停不重复 " + id)
		sound.on_view({"phase": "map"}, page)
		audio.spoken.clear()
		data.reply = null
		_event(data, 1)
		check(audio.spoken == first and not first.is_empty(), "2 离场后同一场事能重新出声")
		data.reply = {"who": "", "text": "", "aside": "一阵风。"}
		audio.spoken.clear()
		_event(data, data.lines.size())
		check(audio.spoken.is_empty(), "2 旁白答复不重喊旧台词")
		sound.on_view({"phase": "pick"}, page)


func _blow() -> void:
	audio.begin_battle({"line": 100})
	audio.battle_event({"k": "压", "n": 0, "x": {"me": 60, "foe": 0}})
	var e: Dictionary = {"i": 1, "k": "移", "o": "0/2/气", "n": 28, "d": -28,
		"x": {"to": "0/3/气", "how": "吹"}}
	audio.battle_event(e)
	check(audio._diff == -28 and audio._target < 0., "5 风箱吹动后立即更新板面")
	check(_live("push") or _live("gas"), "5 风箱有移动提示音")
	audio.end_battle()


func _actions() -> void:
	var keys: Dictionary = {"lay": "place", "arrange": "place", "retry": "page", "unflaw": "swap-part"}
	for action: String in keys:
		audio._mix.stop_voices(true)
		sound.on_act({"do": action}, true)
		check(_live(keys[action]), "8 成功操作 " + action)
		audio._mix.stop_voices(true)
		sound.on_act({"do": action}, false)
		check(_live("reject"), "8 失败操作 " + action)


func _shop() -> void:
	var data: Dictionary = Fixtures.read("res://tests/fixtures/views/shop.json")
	audio.spoken.clear()
	sound.on_view(data, page)
	check(audio.spoken == [data.body.who + "|" + data.body.line], "8 进摊子听到摊主")
	data.body.goods.clear()
	sound.on_view(data.duplicate(true), page)
	_overlay()
	sound.on_view(data, page)
	check(audio.spoken.size() == 1, "8 购买、重掷和暂停回来不重喊")
	data.top.step += 1
	sound.on_view(data, page)
	data.top.day += 1
	sound.on_view(data, page)
	check(audio.spoken.size() == 3, "8 下一步、下一天能再招呼")
	data.body.line = ""
	sound.on_view(data, page)
	check(audio.spoken.size() == 4 and audio.spoken.back() == data.body.who + "|", "8 空招呼也有动静")
	sound.on_view({"phase": "map"}, page)
	sound.on_view(data, page)
	check(audio.spoken.size() == 5, "8 离开重进摊位")


func _ending() -> void:
	var data: Dictionary = Fixtures.read("res://tests/fixtures/views/end-high.json")
	var line: Dictionary = data.body.lines.back()
	data.body.lines.push_front({"who": "浅浅", "text": "先一句。"})
	data.body.lines.append({"who": "", "text": "后一句。"})
	audio.spoken.clear()
	sound.on_view(data, page)
	check(audio.spoken == [line.who + "|" + line.text], "8 结局只响最后一位署名居民")
	_overlay()
	sound.on_view(data.duplicate(true), page)
	data.body.done = true
	sound.on_view(data, page)
	check(audio.spoken.size() == 1, "8 结局暂停、收场不重喊")
	sound.on_view({"phase": "title"}, page)
	sound.on_view(Fixtures.read("res://tests/fixtures/views/end-swallowed.json"), page)
	check(audio.spoken.size() == 1, "8 结局提手静音")


func _preview() -> void:
	var data: Dictionary = {"phase": "result", "body": {"kind": "wild"}, "top": {"day": 8}}
	sound.on_view(data, host)
	sound.on_view(data, host)
	var through: int = -1
	for e: Dictionary in sample.log:
		if e.k == "落" and e.get("d", 0) != 0:
			through = int(e.i)
			break
	battle.pause()
	battle.seek_event(through)
	var before: int = audio.seeks
	host.preview_opened.emit(battle)
	check(audio._active and audio._paused and audio._music.current == "battle", "3 定位后暂停，不误播封口曲")
	check(audio._diff == int(sample.log[through].d) and not _live("square"), "3 还原压力，不重播落块")
	check(audio.seeks == before + 1, "3 重绘结果页不重复绑定")
	host.preview_closed.emit()
	check(not audio._active and audio._beds.is_empty() and not battle.event_hit.is_connected(sound._send),
			"3 隐藏时断开、停雨、结束战斗")
	battle.play()
	host.preview_opened.emit(battle)
	check(audio._active and not audio._paused and battle.event_hit.is_connected(sound._send), "3 再开同一预览")
	host.preview_closed.emit()
	sound.on_view({"phase": "map"}, page)
	host.preview_opened.emit(battle)
	check(not audio._active, "3 离开结果页后旧预览不能开声")
