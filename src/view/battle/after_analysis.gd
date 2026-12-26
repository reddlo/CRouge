class_name AfterAnalysis
extends RefCounted
## 战后只读回放。正式结果优先用规则层的话，不自行拼“拿掉它就会输”一类推断。

const Water := preload("res://src/view/common/cup_text.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Counterfactual := preload("res://src/rules/what_if.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const LogRead := preload("res://src/rules/log_read.gd")
var game := Replay.new()
var words: Array[String] = []
var stats: Dictionary = {}
var trace: Array[Dictionary] = []
var turns: Array[Dictionary] = []
var loss_hint: String = ""
var max_diff: int = 1
var can_retry: bool = true
var retry_reason: String = ""
const Moments := preload("res://src/view/battle/after_turns.gd")
var _action_at: Dictionary = {}

func setup(me: Dictionary, foe: Dictionary, logbook: Array, cards: Variant, result: Dictionary,
		opts: Dictionary = {}) -> bool:
	var frozen := opts.duplicate()
	for key: String in ["me_cards","foe_cards","calls_need"]:
		if not result.get(key,[]).is_empty():
			frozen[key] = result[key]
	if not game.setup(me,foe,logbook,cards,frozen):
		return false
	game.seek(logbook.size()-1)
	can_retry = bool(result.get("can_retry",true))
	retry_reason = str(result.get("retry_reason","这场不能重压"))
	_stats(logbook,result.get("shares",[]))
	_curve(logbook,result.get("timeline",[]))
	turns = Moments.choose(game,result.get("turns",[]))
	for turn: Dictionary in turns:
		max_diff = maxi(max_diff,absi(int(turn.d)))
	_summary(result)
	return true

func _summary(result: Dictionary) -> void:
	words.clear()
	var data: Dictionary = result.get("without",{}) if result.get("without") is Dictionary else {}
	var comparison := _comparison(data)
	var given: Array = result.get("words", [])
	for k: int in given.size():
		var word: Variant = given[k]
		var line := str(word.get("text","")) if word is Dictionary else str(word)
		if k == 0:
			line = _verdict(line)
		if not line or "最闲" in line or "一整场一次没响" in line or "一整场只响" in line:
			continue
		line = _clean(line)
		if not line or "也赢，第" in line:
			continue
		if "没有" in line or "拿掉" in line:
			if not data:
				comparison = line
			continue
		if words.size() < 3:
			words.append(line)
	if comparison:
		words.insert(mini(1,words.size()),comparison)
		if words.size()>3:
			words.pop_back()
	if words.size() < 3:
		var provided := words.duplicate()
		words.clear()
		_facts()
		for line: String in words:
			if provided.size() < 3 and line not in provided:
				provided.append(line)
		words = provided
	loss_hint = ""
	if game.state.winner == 1:
		loss_hint = _clean(str(result.get("loss_hint","")))
		if loss_hint.is_empty():
			loss_hint = _loss()

func _clean(line: String) -> String:
	if not can_retry:
		line = line.get_slice("可以改一处再压一次",0).strip_edges()
	return Water.line(line).replace("你会","我会").replace("你在","我在").replace("己方","我")

## 骨架第一句是胜负，写着收场那一拍的秒数。认这个数而不认句子：舀满赢的那句按斗上实际要舀几瓢重写。
func _verdict(line: String) -> String:
	var final := game.state
	var tick := int(game.score.last_tick)
	if final.winner < 0 or str(final.why) != "数满" or ("第 %d.%d 秒" % [tick/10,tick%10]) not in line:
		return line
	return "%s在第 %d.%d 秒舀满%s瓢。" % [Cut.who(final.winner),tick/10,tick%10,Replay.count_word(game.need[final.winner])]

## 用骨架算好的两场结果走规则层用词，战后不再多打一局。
func _comparison(data: Dictionary) -> String:
	if not data.has_all(["name","winner_before","winner_after","ticks_before","ticks_after"]):
		return ""
	var before := {"winner":int(data.winner_before),"ticks":int(data.ticks_before)}
	var after := {"winner":int(data.winner_after),"ticks":int(data.ticks_after)}
	return Counterfactual.words({"base":before,"without":after,"name":data.name,
		"flip":before.winner!=after.winner,"same":before==after,"dsec":(after.ticks-before.ticks)*0.1},0)

func _loss() -> String:
	if game.state.why == "钉子没崩完":
		return "还剩 %d 根钉子，板子没能松开。" % int(game.state.nails)
	var wet := false
	var fullest := 0
	var spill := {}
	for e: Dictionary in game.score.events:
		if e.o != "0":
			continue
		if e.k == "沾":
			wet = true
		elif e.k == "声":
			fullest = maxi(fullest,int(e.n))
		elif e.k in ["离","断"] and int(e.n) >= int(spill.get("n",1)):
			spill = e
	if spill:
		if spill.k == "断":
			return "%.1f 秒，%s断了我的水，没能连着舀满。" % [spill.t*0.1,game.label(spill.s)]
		return "%.1f 秒，我的斗离水，洒掉了 %d 瓢。" % [spill.t*0.1,int(spill.n)]
	if wet:
		return "我的斗最多舀满 %d 瓢，还差 %d 瓢。" % [fullest,game.need[0]-fullest]
	return _dry()

func _dry() -> String:
	var closest := 2147483647
	var t := 0
	var final := game.cursor
	for e: Dictionary in game.score.events:
		var i := int(e.i)
		if i+1 < game.score.events.size() and game.score.events[i+1].t == e.t:
			continue
		game.seek(i)
		if game.state.nails or int(e.t) < game.count_from:
			continue
		var gap := game.line_for(0) - int(game.state.diff)
		if gap < closest:
			closest = gap
			t = int(e.t)
	game.seek(final)
	if closest > 0 and closest < 2147483647:
		return "%.1f 秒时，我的斗离沾水最近，还差 %d 压力。" % [t*0.1,closest]
	return "我的斗始终没沾到水，没能开始舀。"

func _stats(events: Array, shares: Array) -> void:
	stats.clear()
	for ref: String in game.cards:
		var item: Dictionary = game.cards[ref]
		stats[ref] = {"name":item.name, "side":int(item.side), "rings":0, "n":0, "goo":0, "last":0,
			"idle":0, "cell":int(item.cell), "first":-1, "uid":int(item.get("uid",-1))}
	for ref: String in game.planks:
		var plank: Dictionary = game.planks[ref]
		stats[ref] = {"name":plank.name, "side":int(plank.side), "rings":0, "n":0, "goo":0, "last":0,
			"idle":0, "cell":10+int(plank.seg)*2+int(plank.slot), "first":-1,"uid":-1, "wood":true}
	for e: Dictionary in events:
		if not stats.has(e.s):
			continue
		var row: Dictionary = stats[e.s]
		if e.k in ["响","应"]:
			row.rings += 1
			row.last = int(e.t)
			if row.first < 0:
				row.first = int(e.i)
	# 14 第 18 条：落下按引擎的 LogRead.falls 记——自己落的是 n，糊掉下来的另记 goo，气不算落。
	var fell: Dictionary = LogRead.falls(events)
	for ref: String in fell:
		if stats.has(ref):
			stats[ref].n = int(fell[ref].n)
			stats[ref].goo = int(fell[ref].goo)
	for ref: String in stats:
		var row: Dictionary = stats[ref]
		var side := int(row.side)
		row.idle = game.score.last_tick-int(row.last)
		if ref in game.planks:
			continue
		for share: Dictionary in shares:
			if share.get("plank",false) or str(share.get("ref","")).contains(":板"):
				continue
			var known: bool = row.uid > 0 and int(share.get("uid",0)) > 0
			var same: bool = row.uid == int(share.uid) if known else row.cell == int(share.get("cell",-1))
			if side == 0 and same:
				row.rings = int(share.get("rings",row.rings))
				row.idle = int(share.get("idle",row.idle))
				break

func for_side(side: int) -> Array[String]:
	var refs: Array[String] = []
	for ref: String in stats:
		if int(stats[ref].side) == side:
			refs.append(ref)
	refs.sort_custom(func(a: String,b: String) -> bool: return stats[a].cell < stats[b].cell)
	return refs

func _curve(events: Array, timeline: Array) -> void:
	trace.clear()
	_action_at.clear()
	max_diff = 1
	var d := 0
	_point(0,0,0)
	for e: Dictionary in events:
		if e.has("d"):
			d = int(e.d)
			if game.diff_changes[int(e.i)]:
				_action_at[int(e.t)] = int(e.i)
		if e.k == "压":
			d = int(e.x.me)-int(e.x.foe)
			var action := int(_action_at.get(int(e.t),e.i))
			if timeline.is_empty():
				_point(e.t,d,action)
	for point: Dictionary in timeline:
		var i := game.score.event_at(game.score.time_for_tick(float(point.t)))
		_point(int(point.t),int(point.d),int(_action_at.get(int(point.t),maxi(0,i))))
	_point(game.score.last_tick,d,events.size()-1)

func _point(t: int, d: int, i: int) -> void:
	var sample := {"t":t,"d":d,"i":i}
	if not trace.is_empty() and trace[-1].t == t:
		trace[-1] = sample
	else:
		trace.append(sample)
	max_diff = maxi(max_diff,absi(d))

func _facts() -> void:
	var final := game.state
	var reason := str(final.why)
	var finish := game.score.last_tick*0.1
	var max_spill := 0
	var spill := ""
	var last_wet := ""
	for e: Dictionary in game.score.events:
		if e.k == "离" and int(e.n) > max_spill:
			max_spill = int(e.n)
			spill = "%.1f 秒，%s的斗洒掉了 %d 瓢水。" % [e.t*0.1,Cut.who(int(e.o)),max_spill]
		if e.k == "沾":
			last_wet = "%.1f 秒，%s的斗浸进水里。" % [e.t*0.1,Cut.who(int(e.o))]
	if spill:
		words.append(spill)
	if last_wet:
		words.append(last_wet)
	if reason == "数满":
		words.append("%.1f 秒，%s先舀满了 %d 瓢。" % [finish,Cut.who(final.winner),game.need[final.winner]])
	elif reason == "钉子没崩完":
		words.append("%.1f 秒，板上还有 %d 根钉子。" % [finish,final.nails])
	else:
		words.append("%.1f 秒，雨停了。" % finish)
	if words.size() < 3:
		words.append("最后一刻，对面压了 %d，我压了 %d。" % [game.pressure(1),game.pressure(0)])
	if words.size() < 3:
		words.append("两头最后差了 %d。" % absi(final.diff))
