class_name AfterAnalysis
extends RefCounted
## 战后只读回放。正式结果优先用规则层的话，不自行拼“拿掉它就会输”一类推断。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
var game := Replay.new()
var words: Array[String] = []
var stats: Dictionary = {}
var trace: Array[Dictionary] = []
var turns: Array[Dictionary] = []
var quiet: Array[String] = ["",""]
var max_diff: int = 1
var can_retry: bool = true
var retry_reason: String = ""
var _milestones: Array[Dictionary] = []
var _action_at: Dictionary = {}

func setup(me: Dictionary, foe: Dictionary, logbook: Array, cards: Variant, result: Dictionary,
		opts: Dictionary = {}) -> bool:
	if not game.setup(me,foe,logbook,cards,opts):
		return false
	game.seek(logbook.size()-1)
	can_retry = bool(result.get("can_retry",true))
	retry_reason = str(result.get("retry_reason","这场不能重压"))
	_stats(logbook,result.get("shares",[]))
	_curve(logbook,result.get("timeline",[]))
	_mark_turns(result.get("turns",[]))
	words.clear()
	for word: Variant in result.get("words", []):
		if words.size() >= 4:
			break
		var line := str(word.get("text","")) if word is Dictionary else str(word)
		if not line.is_empty():
			words.append(line)
	if words.is_empty():
		_facts()
	return true

func _stats(events: Array, shares: Array) -> void:
	stats.clear()
	quiet = ["",""]
	for ref: String in game.cards:
		var item: Dictionary = game.cards[ref]
		stats[ref] = {"name":item.name, "side":int(item.side), "rings":0, "n":0, "last":0,
			"idle":0, "cell":int(item.cell), "first":-1, "uid":int(item.get("uid",-1))}
	for e: Dictionary in events:
		if not stats.has(e.s):
			continue
		var row: Dictionary = stats[e.s]
		if e.k in ["响","应"]:
			row.rings += 1
			row.last = int(e.t)
			if row.first < 0:
				row.first = int(e.i)
		if e.k == "落":
			row.n += int(e.n)
	for ref: String in stats:
		var row: Dictionary = stats[ref]
		var side := int(row.side)
		row.idle = game.score.last_tick-int(row.last)
		for share: Dictionary in shares:
			var known: bool = row.uid > 0 and int(share.get("uid",0)) > 0
			var same: bool = row.uid == int(share.uid) if known else row.cell == int(share.get("cell",-1))
			if side == 0 and same:
				row.n = int(share.get("n",row.n))
				row.rings = int(share.get("rings",row.rings))
				row.idle = int(share.get("idle",row.idle))
				if share.get("idlest",false):
					quiet[side] = ref
				break
		if not quiet[side] or row.idle > stats[quiet[side]].idle:
			quiet[side] = ref

func for_side(side: int) -> Array[String]:
	var refs: Array[String] = []
	for ref: String in stats:
		if int(stats[ref].side) == side:
			refs.append(ref)
	refs.sort_custom(func(a: String,b: String) -> bool: return stats[a].cell < stats[b].cell)
	return refs

func _curve(events: Array, timeline: Array) -> void:
	trace.clear()
	_milestones.clear()
	_action_at.clear()
	max_diff = 1
	var d := 0
	var last := 0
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
			_milestones.append({"i":action,"t":int(e.t),"d":d,"rank":abs(d-last),
				"word":"翻边" if signi(d) != signi(last) and last else "压差"})
			last = d
		if e.k in ["沾","离","崩","断"]:
			var rank := 200000 if e.k == "离" and int(e.n) else 90000
			if e.k == "崩" and int(e.n) == 0:
				rank = 190000
			var word := str({"沾":"沾水","离":"洒水","崩":"崩钉","断":"断声"}[e.k])
			_milestones.append({"i":int(e.i),"t":int(e.t),"d":d,"rank":rank+int(e.n)*100,
				"word":word})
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

func _mark_turns(provided: Array) -> void:
	turns.clear()
	for marker: Dictionary in provided:
		if turns.size() == 3:
			break
		var t := int(marker.t)
		var candidate := trace.front() as Dictionary
		for p: Dictionary in trace:
			if int(p.t) > t:
				break
			candidate = p
		var idx := game.score.event_at(game.score.time_for_tick(t))
		turns.append({"i":_action_at.get(t,maxi(0,idx)),"t":t,"d":candidate.d,"word":str(marker.text)})
	_milestones.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.t > b.t if a.rank == b.rank else a.rank > b.rank)
	for point: Dictionary in _milestones:
		if turns.size() >= 3:
			break
		if point.t < 1:
			continue
		var near := false
		for other: Dictionary in turns:
			if absf(float(other.t)-point.t) < game.score.last_tick*0.17:
				near = true
		if near:
			continue
		turns.append(point)
	turns.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.t < b.t)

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
			spill = "%.1f 秒，%s的斗洒掉了 %d 格水。" % [e.t*0.1,Cut.who(int(e.o)),max_spill]
		if e.k == "沾":
			last_wet = "%.1f 秒，%s的斗浸进水里。" % [e.t*0.1,Cut.who(int(e.o))]
	if spill:
		words.append(spill)
	if last_wet:
		words.append(last_wet)
	if reason == "数满":
		words.append("%.1f 秒，%s先舀满了 %d 格。" % [finish,Cut.who(final.winner),game.need[final.winner]])
	elif reason == "钉子没崩完":
		words.append("%.1f 秒，板上还有 %d 根钉子。" % [finish,final.nails])
	else:
		words.append("%.1f 秒，雨停了。" % finish)
	if words.size() < 3:
		words.append("最后一刻，对面压了 %d，我压了 %d。" % [game.pressure(1),game.pressure(0)])
	if words.size() < 3:
		words.append("两头最后差了 %d。" % absi(final.diff))
