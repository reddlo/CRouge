class_name BattleReplay
extends RefCounted
## 仅还原日志。每层保留最初落下的事件编号，移动、拆分、换形都不得抹掉来历。

const Water := preload("res://src/view/common/cup_text.gd")
const Score := preload("res://src/view/battle/battle_score.gd")
const Live := preload("res://src/rules/phrase_live.gd")
const Phrase := preload("res://src/rules/phrase.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const Motion := preload("res://src/view/common/water_motion.gd")
const LogReadT := preload("res://src/rules/log_read.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const SNAPSHOT := 24
const SHAPES := ["方", "圆", "软", "气"]
const SEGMENTS := ["","Inner","Middle","Outer"]
const COUNTS := ["0","1","2","3","4","5"]
var score := Score.new()
var cards: Dictionary = {}
var names: Dictionary = {}
var planks: Dictionary = {}
var wood_by_segment: Dictionary = {}
var sides: Array[Dictionary] = []
var options: Dictionary = {}
var start_line: int = 1
var call_ticks: int = 10
var need: Array[int]:
	get: return state.need
var _free_call: Array[int] = [0,0]
var _opening: Array[int] = [3,3]
var _cause: Array[String] = ["",""]
var count_from: int = 60
var day: int = 1
var state: Dictionary = {}
var cursor: int = -1
var diff_changes := PackedInt32Array()
var totals := PackedInt32Array()
## 出横条的那几条（日志序号）
var banner_ok: Dictionary = {}
## 每件物品、两只计分水桶的「水账」：受力、倒空、涨水、减速、封住（20 号文档第四节）。
var tracks: Dictionary = {}
var buckets: Array = []
## 提前触发放下的块：日志序号 → 只有几成力（试玩五 0428）
var hurried: Dictionary = {}
var _hurry_src: Dictionary = {}
var _snapshots: Array[Dictionary] = []

func setup(me: Dictionary, foe: Dictionary, logbook: Array, catalog: Variant,
		opts: Dictionary = {}) -> bool:
	if not score.build(logbook, str(opts.get("source", "battle.log"))):
		push_error(score.error)
		return false
	sides = [me, foe]
	options = opts
	_setup_ramp(logbook)
	var source_day := str(opts.get("source","")).get_slice("-",0)
	var fallback := int(source_day) if source_day.is_valid_int() else 1
	day = int(opts.get("day",int(me.get("ctx",{}).get("nights",fallback-1))+1))
	start_line = int(opts.get("line", _first_line()))
	call_ticks = int(opts.get("call_ticks", 10))
	if call_ticks <= 0:
		call_ticks = 10
	count_from = int(opts.get("count_from", 60))
	for side: int in 2:
		_free_call[side] = 0
		for unit: Dictionary in sides[side].get("items",[]):
			_free_call[side] = maxi(_free_call[side],int(unit.get("free_call",0)))
	_set_cards(catalog)
	state = {"weights":{}, "piles":{}, "pins":{}, "water":{}, "mouths":{}, "mods":{}, "belly":{},
		"rings":{}, "arms":{}, "pressure":[0,0], "diff":0, "line":start_line, "pose":0, "wet":-1,
		"need":_initial_need(), "depth":["",""], "free_used":[false,false],
		"since":0, "base":0, "called":0, "nails":int(opts.get("nails",0)), "winner":-2,
		"rise":0, "shift":0, "why":"", "last":{}, "lift":[0,0], "banked":[0,0], "dry":[0,0]}
	_opening_depth()
	hurried.clear()
	_hurry_src.clear()
	pushes.clear()
	tracks.clear()
	buckets = [Motion.track("bucket0"), Motion.track("bucket1")]
	_snapshots.clear()
	diff_changes.resize(score.events.size())
	totals.resize(score.events.size())
	for i: int in score.events.size():
		if i % SNAPSHOT == 0:
			_snapshots.append(state.duplicate(true))
		var diff := int(state.diff)
		_note_water(score.events[i], i)
		_apply(score.events[i])
		diff_changes[i] = int(state.diff) - diff
		totals[i] = int(state.pressure[0]) + int(state.pressure[1])
		_note_push(score.events[i], diff_changes[i])
	_pick_banners()
	# 每件上了架的物品都有水账，没受过力的也照样轻轻起伏
	for ref: String in cards:
		if not ref in planks:
			_track(ref)
	cursor = score.events.size() - 1
	seek(-1)
	return true

## 谁放的块最压秤（第六轮试玩二 1：输了看不出为什么）：每件物品放下的块一共给自己那边加了多少总重、
## 落在哪一段（按加的重量算哪段最多）。只算「落」，倍数照落下那一刻的算。
var pushes: Dictionary = {}

func _note_push(e: Dictionary, change: int) -> void:
	if e.k != "落" or not names.has(e.s):
		return
	var side := actor_side(e.s)
	# 第七轮试玩：记原重（块本身多重，不乘倍数），跟失败框「对方的船桨放了 1212」同一个口径；倍数在那句里另写
	if not str(e.o).begins_with("%d/" % side) or str(e.o).ends_with("气"):
		return
	var gained := int(e.n)
	if gained <= 0:
		return
	var row: Dictionary = pushes.get(e.s,{"ref":e.s,"side":side,"total":0,"segs":{}})
	row.total = int(row.total) + gained
	var seg := clampi(int(str(e.o)[2]),1,3) if str(e.o).length() > 2 and str(e.o)[2].is_valid_int() else 0
	var key := "%d×%d" % [seg,arm_at(e.o)]
	row.segs[key] = int(row.segs.get(key,0)) + gained
	pushes[e.s] = row

## 第八晚的钉子（第六轮试玩二 2）：引擎每拍看 diff×nail_div ≥ 开场线×(已崩+1) 就崩一根。
## 给画面：共几根、还剩几根、现在比它重多少、再重多少崩下一根（还没比它重时 ahead 为假）。
static var _nail_div := 0
func nail_info() -> Dictionary:
	var total := int(options.get("nails",0))
	var left := int(state.nails)
	if total <= 0 or left <= 0:
		return {}
	if _nail_div <= 0:
		var rules: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json"))
		_nail_div = maxi(1,int(rules.get("nail_div",4)) if rules is Dictionary else 4)
	var popped := total-left
	var need := ceili(float(start_line*(popped+1))/_nail_div)
	var d := int(state.diff)
	return {"total":total,"left":left,"diff":d,"need":need,"more":maxi(0,need-d),"ahead":d > 0}

## 这一边最压秤的那件：{ref, total, seg, arm, share}（share 是那一段占它总量的几成）；没有给空。
func top_push(side: int) -> Dictionary:
	var best: Dictionary = {}
	for ref: String in pushes:
		var row: Dictionary = pushes[ref]
		if int(row.side) == side and (best.is_empty() or int(row.total) > int(best.total)):
			best = row
	if best.is_empty():
		return {}
	var top_key := ""
	for k: String in best.segs:
		if top_key == "" or int(best.segs[k]) > int(best.segs[top_key]):
			top_key = k
	var parts := top_key.split("×")
	return {"ref":best.ref,"total":int(best.total),"seg":int(parts[0]),"arm":int(parts[1]),
		"share":float(best.segs[top_key])/maxf(1,float(best.total))}

## 记水账：在这条事件生效前看一眼（倒空前的水位要在清零前取）。
func _note_water(e: Dictionary, i: int) -> void:
	var at: float = score.hits[i]
	var src := str(e.s)
	var obj := str(e.o)
	match e.k:
		"响":
			var t := _track(src)
			if state.water.has(src) and float(state.water[src].cap) > 0:
				t.drains.append([at, water_at(src, float(e.t)) / float(state.water[src].cap)])
			t.kicks.append([at, 0.03, 0.0])
		"应":
			_track(src).kicks.append([at, 0.02, 0.0])
		"水":
			# 没响就清零的是提前触发：也是倒空
			if int(e.n) == 0 and state.water.has(src) and float(state.water[src].cap) > 0:
				var had := water_at(src, float(e.t))
				if had > 0.0:
					_track(src).drains.append([at, had / float(state.water[src].cap)])
		"灌", "溢":
			var t := _track(obj)
			t.kicks.append([at, 0.025, 0.03])
			t.fills.append([at, 0.01])
		"抽":
			_track(obj).kicks.append([at, 0.02, -0.03])
		"姿态":
			for ref: String in cards:
				if not (cards[ref] is Dictionary) or ref in planks:
					continue
				_track(ref).kicks.append([at, 0.012, 0.05 * signf(float(int(e.n)) * (1.0 if int(cards[ref].get("side",0)) == 0 else -1.0))])
			for side: int in 2:
				(buckets[side] as Motion.Track).kicks.append([at, 0.02, 0.06 * float(int(e.n))])
		"声", "沾":
			var b: Motion.Track = buckets[clampi(int(obj),0,1)]
			b.kicks.append([at, 0.025, 0.0])
			if e.k == "声":
				b.fills.append([at, 1.0])
		"离":
			(buckets[clampi(int(obj),0,1)] as Motion.Track).kicks.append([at, 0.03, 0.04])
		"口":
			var how := str(e.get("x",{}).get("how",""))
			var until := score.time_for_tick(float(e.get("x",{}).get("until", e.t)))
			if how == "糊":
				_track(obj).slow.append([at, until])
			elif how == "盖":
				_track(obj).stop.append([at, until])
		"揭":
			var t := _track(obj)
			var was := str(e.get("x",{}).get("was",""))
			var spans: Array = t.slow if was == "糊" else (t.stop if was == "盖" else [])
			if not spans.is_empty() and float(spans[-1][1]) > at:
				spans[-1][1] = at

func _track(ref: String) -> Motion.Track:
	if not tracks.has(ref):
		tracks[ref] = Motion.track(ref)
	return tracks[ref]

## 统筹（第五轮）：小动静不占横条——快进、倒退不到 0.5 秒，加减不到总重 2% 的，只留物品自己的动画；
## 横条一秒内最多一条，挤在一起时加减最大的那条赢（换边那一击总在）。
const BANNER_KINDS := ["落","移","减","变","钉","口","灌","溢","抽","\u767d\u6d41"]
const BANNER_GAP := 1.0
const SMALL_SECS := 0.5
const SMALL_SHARE := 0.02

func _pick_banners() -> void:
	banner_ok.clear()
	var wanted: Array = []
	for i: int in score.events.size():
		var e: Dictionary = score.events[i]
		if e.k not in BANNER_KINDS:
			continue
		var size := float(absi(diff_changes[i]))
		if e.k in ["灌","溢","抽","\u767d\u6d41"]:
			var ref := str(e.s) if e.k == "\u767d\u6d41" else str(e.o)
			var cells := maxi(1, int(cards.get(ref,{}).get("cells",1)))
			if int(e.n) / (100.0*cells) / 10.0 < SMALL_SECS:
				continue
			size = 0.0
		elif size > 0.0 and size < SMALL_SHARE * maxi(1, totals[i]):
			continue
		if score.decisive.has(i):
			size = INF
		wanted.append([size,i])
	wanted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var shown: Array[float] = []
	for w: Array in wanted:
		var at: float = score.starts[int(w[1])]
		if shown.any(func(t: float) -> bool: return absf(t-at) < BANNER_GAP):
			continue
		shown.append(at)
		banner_ok[int(w[1])] = true

func _initial_need() -> Array[int]:
	var start: Array[int] = [3,3]
	for side: int in 2:
		start[side] = maxi(1,int(sides[side].get("calls_need",3)))
	var final: Array = options.get("calls_need",[])
	if final.size()!=2:
		return start
	# 新日志从每次加深的命中帧起生效。旧版只有开场斗沿板，才用结果给的最终值。
	for e: Dictionary in score.events:
		if e.k=="加" and e.x.how=="加深" and e.x.has_all(["need0","need1"]):
			return start
	for side: int in 2:
		start[side] = maxi(1,int(final[side]))
	return start

## 只预告开场造成的格数。日志的生效时刻和回拖快照仍由 _change 控制。
func _opening_depth() -> void:
	_opening = need.duplicate()
	_cause = ["",""]
	for e: Dictionary in score.events:
		if int(e.t)>0:
			break
		if e.k!="加" or e.x.how!="加深":
			continue
		for side: int in 2:
			var amount := int(e.x.get("need%d"%side,_opening[side]))
			if amount>_opening[side] or (_opening[side]>3 and not _cause[side]):
				_opening[side] = amount
				_cause[side] = label(e.s)

func goal_count(side: int) -> int:
	return maxi(_opening[side],need[side])

static func count_word(n: int) -> String:
	return COUNTS[n] if n>=0 and n<COUNTS.size() else str(n)

func goal(side: int) -> String:
	var cause := str(state.depth[side]) if state.depth[side] else _cause[side]
	var number := count_word(goal_count(side))
	return cause+"  Goal: "+str(goal_count(side))+" buckets" if cause else "Fill %d buckets first to win." % goal_count(side)

func _first_line() -> int:
	for e: Dictionary in score.events:
		if e.k == "压":
			return int(e.x.line)
	return 1

func _set_cards(catalog: Variant) -> void:
	cards.clear()
	planks.clear()
	wood_by_segment.clear()
	names = LogReadT.names_of(score.events,options.get("catalog"))
	var table: Dictionary = {}
	if catalog is Dictionary:
		table = catalog.duplicate()
	elif catalog is Array:
		for entry: Dictionary in catalog:
			if int(entry.get("cell",0)) > 0:
				table["%d:%d" % [int(entry.get("side",0)),int(entry.cell)]] = entry
			else:
				table[entry.id] = entry
	for side: int in 2:
		var frozen: Array = options.get("me_cards",[]) if side==0 else options.get("foe_cards",[])
		if side==0 and frozen.is_empty():
			frozen = options.get("shelf_cards",[])
		for shown: Dictionary in frozen:
			if int(shown.get("cell",0))>0:
				var ref := "%d:%d" % [side,int(shown.cell)]
				if names.get(ref,{}).get("id")==shown.get("id"):
					table[ref] = shown
	var placed := {}
	var values := {}
	for side: int in 2:
		_collect(side,placed,values)
	for e: Dictionary in score.events:
		if e.k != "开场" or not names.has(e.s):
			continue
		var unit: Dictionary = placed.get(e.s,{})
		var actor: Dictionary = names[e.s]
		var template: Dictionary = unit.def if unit.get("def") is Dictionary else table.get(actor.id,{})
		var card := template.duplicate(true)
		if table.has(e.s):
			card.merge(table[e.s].duplicate(true),true)
		if actor.name == actor.id:
			actor.name = str(card.get("name",unit.get("name",actor.id)))
		if actor.plank:
			_set_plank(e.s,actor,unit,card,values.get(e.s,{}))
		else:
			_set_item(e,actor,unit,card,table,values.get(e.s,{}))

func _collect(side: int, placed: Dictionary, values: Dictionary) -> void:
	var line := sides[side]
	for unit: Dictionary in line.get("items",[]):
		placed["%d:%d" % [side,int(unit.cell)]] = unit
	var boards: Array = line.get("planks",[])
	for i: int in boards.size():
		placed["%d:板%d" % [side,i+1]] = boards[i]
	var k := 0
	for live: Dictionary in Live.side_cards(line,options.get("catalog")):
		if live.has("error"):
			return  # 旧回放可能依赖已经下架的物品，仍能按原卡和日志画。
		if side == 1:
			live = _mirrored(live)   # 对方架子画成镜像：它的卡左右对调着写（战前那页同向画，不走这里）
		if live.plank:
			k += 1
			values["%d:板%d" % [side,k]] = live
		else:
			values["%d:%d" % [side,int(live.cell)]] = live

static func _mirrored(live: Dictionary) -> Dictionary:
	var out: Dictionary = live.duplicate(true)
	var lines: Array = out.get("lines",[]) if out.get("lines") is Array else []
	for j: int in lines.size():
		var line: Variant = lines[j]
		if line is String:
			lines[j] = Phrase.mirror_lr(line)
			continue
		if not line is Dictionary:
			continue
		for k: String in ["on","do","to","limit"]:
			if line.has(k):
				line[k] = Phrase.mirror_lr(str(line[k]))
	if out.get("text") is String:
		out["text"] = Phrase.mirror_lr(out.text)
	for row: Variant in out.get("says",[]):
		if row is Dictionary:
			row["text"] = Phrase.mirror_lr(str(row.get("text","")))
	return out

func _set_item(e: Dictionary, actor: Dictionary, unit: Dictionary, card: Dictionary,
		table: Dictionary, live: Dictionary) -> void:
	var frozen := table.has(e.s)
	if not frozen and not unit.has_all(["patched","belly","dents"]):
		card["hidden_parts"] = true
	for key: String in ["uid","secs","dents","patched","lines","flavor","star","belly"]:
		if unit.has(key) and (not frozen or not card.has(key)):
			card[key] = unit[key]
	if unit.get("inner") is Dictionary and not (frozen and card.has("belly")):
		var inner: Dictionary = unit.inner.duplicate(true)
		if card.get("belly") is Dictionary and card.belly.get("kind")=="套":
			inner.merge(card.belly,true)
		var title := str(inner.get("name",table.get(inner.id,{}).get("name","")))
		inner["kind"] = "套"
		inner["name"] = title if title and title!=inner.id else "Item"
		card.belly = inner
	var cell := int(unit.get("cell",card.get("cell",1)))
	card.merge({"id":actor.id, "tier":int(e.n), "cell":cell, "name":actor.name,
		"cells":int(actor.cells), "side":int(actor.side)}, true)
	if live:
		card["lines"] = live.lines
		if live.has("says"):
			card["says"] = live.says   # 卡面先读 says：不换的话战斗里写的是静态数，不是实算的
		card["terms"] = live.get("terms",card.get("terms",[]))
		if live.has("badges"):
			card["badges"] = live.badges   # 卡头小标签跟实算卡走（防减速可能是配件给的）
		card["n"] = int(live.n)
	if int(actor.side) == 1:
		# 试玩五（乙）：对方架子画成镜像，卡上的左右按玩家看到的写。实算的 says 已在 _mirrored 对调过，
		# 没有实算卡（旧回放）时这里对调；★那行实算卡不带，总在这里对调。
		if not live:
			card = _mirrored(card)
		if card.get("star") is Dictionary and card.star.has("text"):
			card.star["text"] = Phrase.mirror_lr(str(card.star.text))
		card = foe_voice(card)
	cards[e.s] = card

## 试玩四（甲 0129、0149、0961）：对方卡上的「我方」「对方」是站在它那边说的，玩家全看反。
## 战斗里对方的卡一律换成「它那边」「你这边」，上色的位置按新句重算。
## 对手卡口气全游戏只一个入口：外壳线的 Copy.pov_text / pov_row（对方→你、我方→它，「你的外侧」「它的圆球」），
## 这里只负责把战斗卡的每一处字都交给它。
static func foe_words(s: String) -> String:
	return Copy.pov_text(s)

static func foe_voice(card: Dictionary) -> Dictionary:
	var out: Dictionary = card.duplicate(true)
	if out.get("says") is Array:
		var says: Array = []
		for row: Variant in out.says:
			if row is Dictionary and row.has("text"):
				says.append(Copy.pov_row(row))
			else:
				says.append(foe_words(str(row)) if row is String else row)
		out["says"] = says
	if out.get("lines") is Array:
		var lines: Array = out.lines
		for j: int in lines.size():
			var line: Variant = lines[j]
			if line is String:
				lines[j] = foe_words(line)
			elif line is Dictionary:
				for k: String in ["on","do","to","limit"]:
					if line.has(k):
						line[k] = foe_words(str(line[k]))
	if out.get("text") is String:
		out["text"] = foe_words(out.text)
	if out.get("star") is Dictionary and out.star.has("text"):
		out.star["text"] = foe_words(str(out.star.text))
	return out

func _set_plank(ref: String, actor: Dictionary, unit: Dictionary, card: Dictionary, live: Dictionary) -> void:
	var board_key := "%d/%d" % [int(actor.side),int(actor.seg)]
	var slots: Array = wood_by_segment.get_or_add(board_key,[])
	var detail := str(unit.get("text",card.get("text","")))
	if live and not live.lines.is_empty():
		var words := PackedStringArray()
		for line: Dictionary in live.lines:
			words.append("%s %s" % [line.on,line.do])
		detail = ", ".join(words)
	planks[ref] = {"key":board_key,"name":actor.name,"slot":slots.size(),"text":Water.line(detail),
		"id":actor.id, "side":int(actor.side), "seg":int(actor.seg)}
	slots.append(ref)

func label(ref: String) -> String:
	return str(names.get(ref,{}).get("name",ref))

func actor_side(ref: String) -> int:
	return int(names.get(ref,{}).get("side",-1))

static func cups(drops: int) -> String:
	return Water.amount(drops)

func lift_for(e: Dictionary, heights: Array) -> void:
	var side := actor_side(e.s)
	if side >= 0 and e.x.how == "撑着":
		heights[1-side] = maxi(heights[1-side],int(e.n))

static func threshold(level: int, heights: Array, side: int) -> int:
	return floori(level*(100+int(heights[side])) / 100.0)

func line_for(side: int) -> int:
	return threshold(int(state.line),state.lift,side)

func seek(index: int) -> void:
	index = clampi(index, -1, score.events.size()-1)
	if cursor == index:
		return
	if index < cursor or index - cursor > SNAPSHOT:
		var page := floori(maxi(0,index) / float(SNAPSHOT))
		state = _snapshots[page].duplicate(true)
		cursor = page * SNAPSHOT - 1
	while cursor < index:
		cursor += 1
		_apply(score.events[cursor])

func _apply(e: Dictionary) -> void:
	var x: Dictionary = e.get("x", {})
	var n := int(e.n)
	var obj := str(e.o)
	var src := str(e.s)
	# 当前拍可能先离水，只有上一拍已计数才抢先记账。
	if int(e.t)>count_from+1 and state.wet>=0:
		_claim_free()
	state.last[e.k] = int(e.i)
	match e.k:
		"落", "减", "移", "变", "钉", "臂":
			_board(e, obj, n, x)
		"水":
			# 试玩五 0428：没响就把水清零的是「提前触发」，这一下的力气按清掉前攒了几成算
			if n == 0 and state.water.has(src):
				var had := water_at(src, float(e.t))
				var cap := float(state.water[src].cap)
				if had > 0.0 and cap > 0.0:
					_hurry_src[src] = {"t":int(e.t), "pct":mini(99, floori(100.0*had/cap))}
			state.water[src] = {"n":n, "since":int(x.since), "rate":int(x.rate), "cap":int(x.cap)}
		"响":
			state.rings[src] = n
			if state.water.has(src):
				state.water[src].n = 0
				state.water[src].since = int(e.t)
		"口":
			if not state.mouths.has(obj):
				state.mouths[obj] = {}
			state.mouths[obj][x.how] = int(x.until)
		"揭":
			state.mouths.get(obj, {}).erase(x.was)
		"加": _change(e,obj,x,n)
		"攒", "吞":
			state.belly[obj] = int(x.get("total",int(state.belly.get(obj,0))+n))
			var giver := str(x.get("from",src))
			if x.get("how")=="递" and x.has("left") and giver!=obj:
				state.belly[giver] = int(x.left)
		"倒": state.belly[obj] = 0
		"姿态": state.pose = n
		"涨":
			state.line = int(x.line)
			state.rise = n
		"潮": state.shift = int(x.get("shift", 0))
		"压":
			state.pressure = [int(x.me), int(x.foe)]
			state.diff = int(x.me) - int(x.foe)
			state.line = int(x.line)
		"崩": state.nails = n
		"沾", "声", "离", "断", "抢": _bucket(e, n, x)
		"完":
			state.winner = n
			state.why = str(x.why)
	if e.has("d"):
		state.diff = int(e.d)

func _change(e: Dictionary, obj: String, x: Dictionary, n: int) -> void:
	if x.how=="加深" and x.has_all(["need0","need1"]):
		for side: int in 2:
			var target := int(x["need%d"%side])
			if target>need[side]:
				state.depth[side] = label(e.s)
			need[side] = target
	lift_for(e,state.lift)
	var mods: Dictionary = state.mods.get_or_add(obj,{})
	var mod := str(x.get("tag",x.how))
	mods[mod] = int(mods.get(mod,0))+n

func _claim_free() -> void:
	var side := int(state.wet)
	if side>=0 and _free_call[side]>0 and not state.free_used[side]:
		state.free_used[side] = true
		state.base += _free_call[side]

func _bucket(e: Dictionary, n: int, x: Dictionary) -> void:
	if x.has("w"):
		_bucket_logged(e, n, x)
		return
	match e.k:
		# 规则（17 第二节 1）：装满一桶就锁住（banked），离水只丢没满的那截，再沾水从锁住的桶数接着装。
		"沾":
			var side := int(e.o)
			state.wet = side
			state.called = int(state.banked[side])
			state.base = int(state.banked[side])*period(side)
			state.since = maxi(maxi(int(e.t)-1, count_from), int(state.dry[side])-1)
			if int(e.t)>count_from and not int(state.banked[side]):
				_claim_free()
		"声":
			_claim_free()
			state.called = n
			state.banked[int(e.o)] = n
		"离":
			state.wet = -1
			state.base = 0
		"断":
			# 「让对方 N 秒装不进水」：沾着也不涨，到期接着装（不再倒扣）
			var side := int(e.o)
			if x.has("left"):   # 旧日志：断了就倒扣到 left
				_claim_free()
				state.base = int(x.left)
				state.since = int(e.t)
				state.called = mini(state.called, floori(int(x.left) / float(period(side))))
				return
			if x.has("until"):
				state.dry[side] = int(x.until)
			if int(state.wet) == side:
				var now := int(e.t)
				state.base = int(state.base) + maxi(0, now-int(state.since))
				state.since = maxi(now, int(state.dry[side])-1)
		"抢":
			_claim_free()
			state.base = int(x.left)
			# 审查四 8：多装发生在「装不进水」期间时，到期前一拍之前都不再涨
			state.since = maxi(int(e.t), int(state.dry[int(e.o)])-1)

## 审查四 8：日志自己带桶里的水（引擎 29cfc0ab：w 这件事之后 o 那边多少拍，done 这一拍数过没有），回放不再猜。
## 之后每拍涨一拍：done 为真从下一拍起，为假这一拍就算；装不进水（断的 until）和第 6 秒之前不涨。
func _bucket_logged(e: Dictionary, n: int, x: Dictionary) -> void:
	var side := int(e.o)
	var t := int(e.t)
	var w := int(x.w)
	if e.k == "断" and x.has("until"):
		state.dry[side] = int(x.until)
	match e.k:
		"沾": state.wet = side
		"离":
			state.wet = -1
			state.banked[side] = maxi(int(state.banked[side]), floori(w / float(unit(side))))
		"声": state.banked[side] = n
	if w > 0 and int(x.get("done",0)):
		state.free_used[side] = true   # 头一回计数的赠送只在空桶时给，桶里有水就不会再给
	var wet := int(state.wet)
	if wet < 0:
		state.base = 0
		return
	# 正在装的那一边：w0 / w1 是这件事之后两边各多少拍（旧一点的日志只有 o 那边的 w）
	var key := "w%d" % wet
	if not x.has(key) and wet != side:
		return
	state.base = int(x.get(key, w))
	state.called = maxi(int(state.banked[wet]), floori(int(state.base) / float(unit(wet))))
	# 「沾」是数水那一步里先记的，这一拍随后还会数：和 done 为假一样从这一拍算
	var counted: bool = int(x.get("done",0)) != 0 and e.k != "沾"
	state.since = maxi(maxi(t if counted else t-1, count_from), int(state.dry[wet])-1)

func _board(e: Dictionary, obj: String, n: int, x: Dictionary) -> void:
	match e.k:
		"落":
			var hurry: Dictionary = _hurry_src.get(str(e.s), {})
			if not hurry.is_empty() and int(hurry.t) == int(e.t):
				hurried[int(e.i)] = int(hurry.pct)
			var pin := int(x.get("nail",0))
			_put(obj, [{"source":str(e.s), "n":n, "i":int(e.i), "t":int(e.t), "pin":pin}])
			if state.mods.has(e.s):
				state.mods[e.s].erase("下一块")
		"移", "变":
			_put(Score.destination(e), _take(obj,n))
		"减":
			_take(obj,n)
		"钉":
			var left := n
			var layers: Array = state.piles.get(obj, [])
			for i: int in range(layers.size()-1,-1,-1):
				var layer: Dictionary = layers[i]
				var take := mini(left, layer.n - layer.pin)
				layer.pin += take
				left -= take
				if left <= 0:
					break
			state.pins[obj] = int(state.pins.get(obj,0)) + n - left
		"臂":
			var key := obj + "/" + str(int(x.up))
			if n:
				state.arms[key] = {"amount":n,"until":int(x.get("until",0)),"from":str(e.s),"at":int(e.t)}
			else:
				state.arms.erase(key)

func _put(obj: String, incoming: Array) -> void:
	if not state.piles.has(obj):
		state.piles[obj] = []
	for layer: Dictionary in incoming:
		state.piles[obj].append(layer)
		state.weights[obj] = int(state.weights.get(obj,0)) + int(layer.n)
		state.pins[obj] = int(state.pins.get(obj,0)) + int(layer.pin)

func _take(obj: String, n: int) -> Array:
	var layers: Array = state.piles.get(obj, [])
	var moved: Array = []
	# 先拿未钉住的，从顶层向下。敲得足够重时才动钉子。
	for pinned: bool in [false, true]:
		for i: int in range(layers.size()-1,-1,-1):
			if n <= 0:
				break
			var layer: Dictionary = layers[i]
			var amount := mini(n, layer.pin if pinned else layer.n - layer.pin)
			if amount <= 0:
				continue
			var part := layer.duplicate()
			part.n = amount
			part.pin = amount if pinned else 0
			moved.push_front(part)
			layer.n -= amount
			layer.pin -= part.pin
			state.weights[obj] -= amount
			state.pins[obj] -= part.pin
			n -= amount
			if layer.n <= 0:
				layers.remove_at(i)
	return moved

func water_at(ref: String, tick: float) -> float:
	if not state.water.has(ref):
		return 0.0
	var w: Dictionary = state.water[ref]
	var cells := int(cards.get(ref,{}).get("cells",1))
	return clampf(w.n + cells * w.rate * maxf(0.0, tick - w.since), 0.0, w.cap)

func bucket_at(side: int, tick: float) -> float:
	if int(state.wet) != side:
		return float(state.get("banked",[0,0])[side])   # 不在水里：锁住的那几桶还在
	# 跨过起数拍而中途没有日志时，纯采样也要呈现赠送的水位，不能写回快照。
	if not _ramp_on:
		var bonus := _free_call[side] if tick>=count_from+1 and not state.free_used[side] else 0
		var progress := (int(state.base)+bonus+maxf(0,tick-state.since)) / period(side)
		return clampf(maxf(progress, state.called), 0.0, need[side])
	var u := unit(side)
	var w := float(int(state.base))
	if tick>=count_from+1 and not state.free_used[side] and int(state.base) == 0:
		w += _free_call[side] * (u / bucket_ticks(side, 0, count_from+1))
	w = water_after(side, w, int(state.since), tick)
	return clampf(maxf(w / u, state.called), 0.0, need[side])

## 每桶最短时间（模拟台 00d5e6b2，rules.call_ramp）：一桶按 RAMP_UNIT 份记，第 k 桶每拍装 份数 ÷ 那一桶的拍数；
## 25 秒以后每桶至多 call_ramp_late 拍；一声几拍改过的一边按同样比例。照引擎 b_base.bucket_ticks / bucket_inc。
const RAMP_UNIT := 600
var _ramp_on := false
var _ramp := PackedInt32Array()
var _ramp_late := 0
var _ramp_late_ticks := 0
var _rules_call := 10

func _setup_ramp(logbook: Array) -> void:
	var rules: Dictionary = CatalogT.default_catalog().rules
	_ramp = PackedInt32Array(Array(options.get("call_ramp", rules.get("call_ramp", []))).map(func(v): return int(v)))
	var late: Array = options.get("call_ramp_late", rules.get("call_ramp_late", []))
	_ramp_late = int(late[0]) if late.size() == 2 else 0
	_ramp_late_ticks = int(late[1]) if late.size() == 2 else 0
	_rules_call = int(rules.get("call_ticks", 10))
	# 旧日志没有桶数字段（w），照旧按一桶 call_ticks 拍画
	_ramp_on = not _ramp.is_empty() and logbook.any(func(e: Dictionary) -> bool: return e.get("x",{}).has("w"))

## 第一桶最快几秒（我方）；没开每桶最短时间时是 0。
func first_bucket_secs() -> int:
	return roundi(bucket_ticks(0, 0, 0) / 10.0) if _ramp_on else 0

func unit(side: int) -> int:
	return RAMP_UNIT if _ramp_on else period(side)

func bucket_ticks(side: int, k: int, t: int) -> int:
	if not _ramp_on:
		return period(side)
	var tk := _ramp[mini(k, _ramp.size()-1)]
	if _ramp_late > 0 and t >= _ramp_late:
		tk = mini(tk, _ramp_late_ticks)
	return maxi(1, tk * (period(side) * 100 / maxi(1, _rules_call)) / 100)

## 从 since 那一拍的 w 份往后数到 tick：第 6 秒前不数、装不进水时不数，每拍按眼下这一桶的快慢加；分段跳着算。
func water_after(side: int, w: float, since: int, tick: float) -> float:
	var u := unit(side)
	var cap := float(need[side] * u)
	var dry := int(state.dry[side])
	var end := floori(tick)
	var t := since
	while t < end and w < cap:
		var nt := t + 1
		if nt <= count_from:
			t = mini(end, count_from)
			continue
		if nt < dry:
			t = mini(end, dry - 1)
			continue
		var k := floori(w / u)
		var inc := u / bucket_ticks(side, k, nt)
		var n := end - t
		n = mini(n, maxi(1, ceili((float(u) * (k + 1) - w) / inc)))
		if _ramp_late > 0 and nt < _ramp_late:
			n = mini(n, _ramp_late - nt)
		n = maxi(1, n)
		w += float(n * inc)
		t += n
	var part := tick - float(end)
	if part > 0.0 and end + 1 > count_from and end + 1 >= dry and w < cap:
		w += part * float(u / bucket_ticks(side, floori(w / u), end + 1))
	return minf(w, cap)

func period(side: int) -> int:
	var specific := int(sides[side].get("call_ticks",0))
	return specific if specific > 0 else call_ticks

func mouth_at(ref: String) -> String:
	var statuses: Dictionary = state.mouths.get(ref,{})
	for key: String in ["盖", "糊", "敞"]:
		if statuses.has(key):
			return key
	return ""

func pressure(side: int) -> int:
	var total := 0
	for segment: int in range(1,4):
		total += segment_pressure("%d/%d" % [side,segment])
	return total

func segment_pressure(key: String) -> int:
	var net := net_at(key)
	return net*arm_at(key)+_extra(key,net)

func net_at(key: String) -> int:
	var prefix := key.left(3)+"/"
	var net := 0
	for shape: String in SHAPES:
		net += int(state.weights.get(prefix+shape,0)) * (-1 if shape == "气" else 1)
	return maxi(0,net)

func _extra(key: String, net: int) -> int:
	var prefix := key.left(3)+"/"
	return mini(net,state.arms.get(prefix+"1",{}).get("amount",0)) \
		-mini(net,state.arms.get(prefix+"0",{}).get("amount",0))

func arm_at(key: String) -> int:
	var arms: Array = sides[int(key[0])].get("arms", [1,2,3])
	return int(arms[int(key[2])-1])

## 只给部分净重加倍时，列出基数和实际加减的压力，不能把整堆都写成两倍。
func factor(key: String) -> String:
	var base := arm_at(key)
	var net := net_at(key)
	var extra := _extra(key,net)
	if extra==0 or absi(extra)==net:
		return "×%d" % (base+signi(extra))
	return "×%d%s%d" % [base,"+" if extra>0 else "−",absi(extra)]

func lever_title(key: String, up: bool) -> String:
	var seg := int(key[2])
	# 主人 12-27：「内侧倍数 +1」，哪一方看牌子颜色
	var prefix := str(SEGMENTS[seg])
	var step := 1 if up else -1
	var multiplier := arm_at(key)+step
	if multiplier==0:
		return prefix+" no weight"
	return "%s multiplier %+d" % [prefix,step]

## 试玩五（0119、0282）：写生效后的真倍数和哪一段，「内侧重量 ×2」「中间这段不算重量」，第二行「还剩 0.5 秒」。
func lever_note(key: String, tick: float) -> Dictionary:
	var up := key.ends_with("1")
	var player := int(key[0])
	var arm: Dictionary = state.arms[key]
	var until := int(arm.until)
	var left := maxf(0,until-tick)
	var time := "All fight" if left>600 or not until else "%.1fs" % (left/10.0)
	var seg := key.left(4)
	var now := arm_at(key) + int(seg+"1" in state.arms) - int(seg+"0" in state.arms)
	var where := str(SEGMENTS[int(key[2])])
	var head := ("%s: no weight" % where) if now <= 0 else ("%s weight x%d" % [where,now])
	var short := ("%s x0" % where) if now <= 0 else ("%s ×%d" % [where,now])
	return {"title":lever_title(key,up),"side":player if up else 1-player,"time":time,
		"head":head,"short":short,"left":"All fight" if time == "All fight" else "Left: "+time,
		"from":str(arm.get("from","")),"age":tick-float(arm.get("at",-999))}

const SHAPE_WORDS := {"方":"block","圆":"ball","软":"mud","气":"bubble"}

## 落块和卡面同一种说法：「落软泥 63 → 近段 ×1，压力+63」。倍数和压力都取日志差值。
## 15：「放了一团重 63 的泥巴」是主句；「内侧 ×1，总重 +63」是后面小一号的那句，用「｜」隔开。
const PUT_WORDS := {"方":"a %d block","圆":"a %d ball","软":"%d mud","气":"a %d bubble"}   # 照引擎 e6cce16b 的写法
const SIDE_WORDS := ["","Inner","Middle","Outer"]

func fall_text(e: Dictionary) -> String:
	var what: String = str(PUT_WORDS.get(str(e.o[4]),"a %d "+str(SHAPE_WORDS.get(str(e.o[4]),"piece")))) % int(e.n)
	var where: String = SIDE_WORDS[clampi(int(e.o[2]),0,3)]
	var side := int(e.o[0])
	var signed := diff_changes[int(e.i)] * (1 if side == 0 else -1)
	var tail := "%s ×%d" % [where,arm_at(e.o)]
	tail += ", total %s%d" % ["+" if signed >= 0 else "−",absi(signed)] if signed else ", total unchanged"
	return "Dropped %s|%s" % [what,tail]

## 掉下去的块：这一边真少了多少重（倍数都算进去），没少就是 0；buoyed 为真是气泡顶着、这块本来不算重。
func lost(e: Dictionary) -> Dictionary:
	var side := int(e.o[0])
	var signed := diff_changes[int(e.i)] * (1 if side == 0 else -1)
	var key := str(e.o).left(4)
	return {"n": absi(signed), "buoyed": not signed and int(state.weights.get(key+"气",0)) > 0 and not str(e.o).ends_with("气")}

## 落、减只改一边。直接取日志差值，遇到顶气、临时臂就不写失真的乘式。
func impact(e: Dictionary) -> String:
	var side := int(e.o[0])
	var signed := diff_changes[int(e.i)] * (1 if side == 0 else -1)
	var arm := arm_at(e.o)
	var n := int(e.n)
	if not signed:
		var key := str(e.o).left(4)
		if arm == 1 and key+"0" in state.arms:
			return "%d, %s, total unchanged" % [n,lever_title(key,false)]
		if int(state.weights.get(key+"气",0)) and not str(e.o).ends_with("气"):
			return "%d, held up by a bubble" % n
		return "%d, total unchanged" % n
	if arm * n == absi(signed):
		return "%d x%d, total %s%d" % [n,arm,"+" if signed >= 0 else "−",absi(signed)]
	return "%d, total %s%d" % [n,"+" if signed >= 0 else "−",absi(signed)]
