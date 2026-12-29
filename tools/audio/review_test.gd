extends SceneTree
## 审查 1、2、5、8 和战后预览接口。真实的声音胶水、逐步时钟和音频池。
const Sound = preload("res://src/shell/sound.gd")
const Battle = preload("res://src/view/battle/battle_view.gd")
const Fixtures = preload("res://tests/view/battle/fixtures.gd")
const Event = preload("res://src/view/screens/event.gd")
const Events = preload("res://src/audio/events.gd")
const Mixer = preload("res://src/audio/mixer.gd")
const Rules = preload("res://src/rules/battle.gd")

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
var battle: BattleView = BattleView.new()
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
	await _steps()
	sample = Fixtures.battle("day1-0")
	if not battle.setup(sample.me, sample.foe, sample.log, Fixtures.items(), sample.opts):
		printerr("战斗画面未能载入样例")
		quit(1)
		return
	_backwards()
	_paused_actions()
	_dialogue()
	_dialogue_page()
	await _all_replies()
	_blow()
	_wind_battle()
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
	var cards: Dictionary = Fixtures.items()
	var total: int = 0
	var cases: int = 0
	var seeks: int = audio.seeks
	sound.tracing = true
	for file: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if file.get_extension() != "json":
			continue
		var data: Dictionary = Fixtures.battle(file.get_basename())
		if not battle.setup(data.me, data.foe, data.log, cards, data.opts):
			check(false, "1 无法加载战斗样例 " + file)
			continue
		sound.attach_battle(battle, data.opts, data.log, int(data.day), "night")
		var played: int = await _walk(data.log, file)
		check(played > 0, "1 至少有一个逐步动作 " + file)
		total += played
		cases += 1
		sound.on_view({"phase": "map"}, page)
	sound.tracing = false
	check(cases > 0 and audio.seeks == seeks, "1 逐步不能重开音乐或触发跳转")
	print("第 1 条，%d 场 %d 个逐步停点，误跳转 %d 次" % [cases, total, audio.seeks - seeks])


func _walk(log: Array, file: String) -> int:
	var played: int = 0
	var initial: AudioStreamPlayer = audio._music.front
	var result: String = ""
	for i: int in battle.replay.score.steps.size() + 1:
		# 在相邻步骤之间清掉前一步的尾声，确保本步确实自己起了声。
		if result.is_empty():
			audio._process(1.)
			audio._mix.stop_voices()
		sound.trace.clear()
		battle.step()
		sound._watch_battle()
		if sound.trace.is_empty():
			check(not result.is_empty() and _live(result), "1 到结束帧不截断胜负尾音 " + file)
			break
		var index: int = sound.trace.back().i
		var e: Dictionary = log[index]
		var key: String = Events.cue(e, true)
		if e.k == "完":
			result = key
		var at: String = "%s 第 %d 条 %s" % [file, index, e.k]
		check(sound.trace.size() == 1 and key != "" and _live(key), "1 动作声 " + at)
		check(audio._diff == battle.replay.pressure(0) - battle.replay.pressure(1), "1 画面压力 " + at)
		if file == "day1-0.json" and e.k != "完":
			check(audio._music.front == initial, "1 逐步不换曲 " + at)
		played += 1
		if played % 25 == 0:
			await process_frame
	return played


func _backwards() -> void:
	sound.attach_battle(battle, sample.opts, sample.log, 1, "night")
	battle.step()
	sound._watch_battle()
	battle.step()
	sound._watch_battle()
	var before: int = audio.seeks
	battle.step(-1)
	sound._watch_battle()
	check(audio.seeks == before + 1 and audio._paused, "1 真正回退仍应静默还原并暂停")
	check(not _live("square") and not _live("ring"), "1 回退不重放落块或物品响")
	sound.on_view({"phase": "map"}, page)


func _paused_actions() -> void:
	audio.begin_battle({"line": 180})
	var stance: Dictionary = {"k": "姿态", "n": 1, "x": {"diff": 70}}
	var move: Dictionary = {"k": "减", "n": 10, "o": "1/1/方", "d": 12, "x": {"how": "吞"}}
	audio.battle_event(stance)
	audio.battle_event(move)
	check(not _live("plank") and not _live("push"), "1 连播中姿态随木板走，吞只响一回")
	audio.set_battle_paused(true)
	audio.battle_event(move)
	check(_live("push") and not _live("gulp"), "1 单独停到减吞时先有移入声，不提前咽")
	audio._mix.stop_voices()
	audio.battle_event({"k": "声", "n": 1, "o": "0"})
	audio.battle_event({"k": "落", "o": "0/1/方", "n": 70, "d": 100})
	check(not _live("square"), "1 快速逐步也要先让垫子数完")
	audio._process(.4)
	check(_live("square"), "1 垫子数完后刚按的落块不能被吞掉")
	var rise: Dictionary = {"k": "涨", "n": 1, "x": {"line": 120}}
	audio.battle_event(rise)
	var take: int = audio._mix.last_take.rise
	audio.battle_event(rise)
	check(take != audio._mix.last_take.rise, "1 连按两次同种动作也要重触发，不叠加同名声部")
	audio.end_battle()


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
		# 场事开头可能是旁白（静音），从第一句有人说的话起算。
		var opening: int = 1
		while opening < data.lines.size() and str(data.lines[opening - 1].get("who", "")) in ["", "<null>"]:
			opening += 1
		_event(data, opening)
		var first: Array[String] = audio.spoken.duplicate()
		_overlay()
		_event(data.duplicate(true), opening)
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
		_event(data, opening)
		check(audio.spoken == first and not first.is_empty(), "2 离场后同一场事能重新出声")
		data.reply = {"who": "", "text": "", "aside": "一阵风。"}
		audio.spoken.clear()
		_event(data, data.lines.size())
		check(audio.spoken.is_empty(), "2 旁白答复不重喊旧台词")
		sound.on_view({"phase": "pick"}, page)


func _dialogue_page() -> void:
	# 让正式事件页自行算 spoken 和 current，覆盖答话页把 spoken 一次设满的情况。
	var data: Dictionary = Fixtures.read("res://tests/fixtures/views/event.json")
	var story: Dictionary = Fixtures.read("res://data/story/scenes/aige_lend_cash.json")
	data.body.lines = story.lines
	data.body.who = story.cast[0]
	data.body.title = story.title
	audio.spoken.clear()
	page.show_view(data)
	sound.on_view(data, page)
	check(audio.spoken.size() == 1 and audio.spoken.back().begins_with("挨个儿|"), "2 正式事件页首句")
	page.activate({"id": "more"})
	sound._watch_speech()
	check(audio.spoken.size() == 2 and audio.spoken.back().begins_with("浅浅|"), "2 正式事件页翻句")
	data.body.reply = story.choices[0].reply
	data.body.choices = []
	data.can = ["next"]
	page.show_view(data)
	sound.on_view(data, page)
	check(page.current() == data.body.reply and audio.spoken.size() == 3 and
			audio.spoken.back() == "挨个儿|" + page.current().text, "2 真正答话显示与发声一致")
	_overlay()
	page.show_view(data)
	sound.on_view(data, page)
	check(audio.spoken.size() == 3, "2 正式事件页暂停回来不重播")


func _all_replies() -> void:
	var total: int = 0
	var quiet: int = 0
	var folder: String = "res://data/story/scenes/"
	for path: String in DirAccess.get_files_at(folder):
		if path.get_extension() != "json":
			continue
		var story: Dictionary = Fixtures.read(folder + path)
		for choice: Dictionary in story.get("choices", []):
			if not choice.get("reply") is Dictionary:
				continue
			var reply: Dictionary = choice.reply
			var who: Variant = reply.get("who")
			var expected: Array[String] = []
			if who == null or who in ["", "旁白", "全场", "你", "旧提手"]:
				quiet += 1
			else:
				expected.append(str(who) + "|" + str(reply.get("text", "")))
			sound.on_view({"phase": "map"}, page)
			story.reply = reply
			audio.spoken.clear()
			_event(story, story.lines.size())
			_event(story, story.lines.size())
			check(audio.spoken == expected, "2 答复 " + path + " " + str(who))
			total += 1
			if total % 20 == 0:
				await process_frame
	print("第 2 条，带答复选项 %d，按约定静音 %d" % [total, quiet])
	check(total > 0 and quiet > 0, "2 有署名及无署名答复都验到")


func _blow() -> void:
	audio.begin_battle({"line": 100})
	audio.battle_event({"k": "压", "n": 0, "x": {"me": 60, "foe": 0}})
	var e: Dictionary = {"i": 1, "k": "移", "o": "0/2/气", "n": 28, "d": -28,
		"x": {"to": "0/3/气", "how": "吹"}}
	audio.battle_event(e)
	check(audio._diff == -28 and audio._target < 0., "5 风箱吹动后立即更新板面")
	check(_live("push") or _live("gas"), "5 风箱有移动提示音")
	audio.end_battle()


func _wind_battle() -> void:
	var side: Dictionary = {"items": [{"id": "fengxiang", "cell": 1, "tier": 0}]}
	var opts: Dictionary = {"line": 1150, "nails": 0, "log": true}
	var result: Dictionary = Rules.run(side, side, opts)
	check(not result.has("error"), "5 生产风箱阵容合法")
	var count: int = 0
	var tick: int = 0
	audio.begin_battle(opts)
	for e: Dictionary in result.log:
		audio._process(.1 * (int(e.t) - tick))
		tick = int(e.t)
		audio.battle_event(e)
		if e.k == "移" and e.x.how == "吹":
			check(Events.cue(e) == "push" and audio._diff == int(e.d), "5 风箱日志 " + str(e.i))
			count += 1
	check(count > 0 and not audio._active, "5 真实对局命中移吹并播放至结束")
	print("第 5 条，风箱对风箱 %d 行，其中吹 %d 次" % [result.log.size(), count])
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
