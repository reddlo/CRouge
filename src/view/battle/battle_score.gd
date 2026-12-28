class_name BattleScore
extends RefCounted
## 一份日志对应一张演出表。开始、落定和结束都以演出秒数表示，规则拍数始终来自原日志。

const KINDS := ["开场","水","响","应","落","移","减","变","钉","挡","粘","灌","溢","白流","抽",
	"口","揭","加","攒","吞","倒","臂","潮","涨","姿态","沾","离","声","断","抢","崩","没成","到头","压","完"]
const REQUIRED := {
	"开场":["cells"], "水":["since","rate","cap"], "移":["to","how"], "减":["how"], "变":["to"],
	"口":["how","until"], "揭":["was"], "加":["how"], "臂":["up"], "涨":["line"],
	"断":[], "抢":["left"], "没成":["why"], "到头":["why"], "压":["me","foe","line"], "完":["why"]
}
const SETTLE := 0.25
const FALL := 0.18
const RING := 0.35
const SHORT := {
	"开场":0.0, "水":0.0, "压":0.0, "响":0.08, "应":0.10, "落":0.195, "移":0.14, "减":0.10,
	"声":0.24, "沾":0.12, "离":0.30, "断":0.25, "抢":0.18, "完":0.72, "崩":0.25,
	"姿态":0.085, "没成":0.04, "到头":0.04, "涨":0.06
}
const LONG := {
	"开场":0.0, "水":0.0, "压":0.0, "响":0.19, "应":0.23, "落":0.43, "移":0.37, "减":0.28,
	"声":0.44, "沾":0.32, "离":0.56, "断":0.45, "抢":0.34, "完":1.05, "崩":0.42,
	"姿态":0.25, "没成":0.15, "到头":0.13, "涨":0.24
}
var events: Array = []
var starts := PackedFloat64Array()
var hits := PackedFloat64Array()
var ends := PackedFloat64Array()
var steps := PackedInt32Array()
var ticks := PackedInt32Array()
var duration: float = 0.0
var last_tick: int = 0
var error: String = ""
var _spans := PackedFloat64Array()
var _rows := PackedInt32Array()
var _clock := PackedFloat64Array()
var _quiet := PackedFloat64Array()
## 试玩五：一下就让高低换边的那一击（放块、挪块、削块）。横幅停得久、字更大。
var decisive: Dictionary = {}

func build(logbook: Array, source: String = "battle.log") -> bool:
	events = logbook
	error = validate(logbook, source)
	if error:
		return false
	last_tick = int(events.back().t)
	starts.resize(events.size())
	ends.resize(events.size())
	hits.resize(events.size())
	_spans.resize(events.size())
	ticks.clear()
	steps.clear()
	_rows.clear()
	for i: int in events.size():
		var e: Dictionary = events[i]
		if ticks.is_empty() or ticks[-1] != int(e.t):
			ticks.append(int(e.t))
			_rows.append(i)
		if e.k not in ["水", "压", "开场"]:
			steps.append(i)
	_find_decisive()
	_clock.resize(ticks.size())
	# 优先保留空白段的实速。密集场借用同一簇动作后的空档，仍不改变响、落、回弹的下限。
	var cap := last_tick * 0.1595
	var borrow := _arrange(0.0, false) > cap
	var lo := -1.0 if borrow and _arrange(0.0,true) > cap else 0.0
	var hi := 0.62
	for iteration: int in 12:
		var strength := (lo + hi) * 0.5
		if _arrange(strength, borrow) <= cap:
			lo = strength
		else:
			hi = strength
	duration = _arrange(lo, borrow)
	_find_gaps()
	return true

## 只给播放用。排表、落点、拍数和逐步游标都不改。响、落和推额外预留一秒给预告。
func _find_gaps() -> void:
	_quiet.clear()
	var rest := 0.0
	var next := 0
	for j: int in steps.size():
		var i := steps[j]
		next = maxi(next,j)
		while next<steps.size():
			var e: Dictionary = events[steps[next]]
			if e.k in ["响","落"] or (e.k in ["移","减"] and e.x.how=="推"):
				break
			next += 1
		var wake := starts[i]-0.1  # 其他动作也留一拍，免得快进跨过第一帧。
		if next<steps.size():
			wake = minf(wake,starts[steps[next]]-1.0)
		if wake>rest:
			_quiet.append(rest)
			_quiet.append(wake)
		rest = maxf(rest,ends[i])
		if events[i].k in ["落","声","崩"]:
			rest = maxf(rest,hits[i]+SETTLE)
		elif events[i].k=="响":
			rest = maxf(rest,starts[i]+RING)

func in_gap(sec: float) -> bool:
	return _quiet.bsearch(sec,false)%2==1

func advance(sec: float, delta: float, speed: float) -> float:
	# 一帧可能越过空档边缘，边缘两侧用各自的速度。四倍由玩家选定，不降速。
	var j := _quiet.bsearch(sec,false)
	while j<_quiet.size():
		var rate := maxf(3.0,speed) if j%2 else speed
		var left := (_quiet[j]-sec)/rate
		if delta<=left:
			return sec+delta*rate
		delta -= left
		sec = _quiet[j]
		j += 1
	return sec+delta*speed

static func validate(book: Array, source: String) -> String:
	if book.is_empty():
		return source + " 没有日志"
	var previous := 0
	var weights := {}
	for i: int in book.size():
		var label := "%s 第 %d 条 " % [source, i]
		if not book[i] is Dictionary:
			return label + "不是事件"
		var e: Dictionary = book[i]
		var problem := _fields(e)
		if problem:
			return label + problem
		if int(e.i) != i or int(e.t) < previous or int(e.c) >= i or int(e.c) < -1:
			return label + "序号、时间或因果顺序错误"
		previous = int(e.t)
		if e.k == "完" and i+1 < book.size():
			return label + "完之后还有日志"
		if e.k in ["落","移","减","变","钉","粘","挡"]:
			if not pile_ok(str(e.o)) or int(e.n) < 0:
				return label + "块堆或重量错误"
			var before := int(weights.get(e.o, 0))
			if e.k == "落":
				weights[e.o] = before + int(e.n)
			elif e.k in ["减","移","变"]:
				if before < int(e.n):
					return label + str(e.o) + " 重量不足"
				weights[e.o] = before - int(e.n)
				if e.k != "减":
					var dest := destination(e)
					if not pile_ok(dest):
						return label + "目标块堆错误"
					weights[dest] = int(weights.get(dest, 0)) + int(e.n)
	return "" if book.back().k == "完" else source + " 缺结束事件"

static func _integer(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and value == floor(value))

static func _fields(e: Dictionary) -> String:
	for key: String in ["i","t","c","n","ch","lv"]:
		if not _integer(e.get(key)):
			return key + " 应为整数"
	for key: String in ["k","s","o"]:
		if not e.get(key) is String:
			return key + " 应为字符串"
	if not e.k in KINDS:
		return "未知事件 " + str(e.k)
	if e.has("d") and not _integer(e.d):
		return "总重差应为整数"
	if not e.get("x",{}) is Dictionary:
		return "x 应为对象"
	var x: Dictionary = e.get("x",{})
	for key: String in REQUIRED.get(e.k,[]):
		if not x.has(key):
			return str(e.k)+" 缺 x."+key
		if key in ["how","was","to","why"]:
			if not x[key] is String:
				return "x."+key+" 应为字符串"
		elif not _integer(x[key]):
			return "x."+key+" 应为整数"
	if e.k == "开场" and (not _place_ok(e.s,x) or e.n < 0 or e.n > 3):
		return "开场格位、格数或档位无效"
	if e.k == "水" and (x.cap < 0 or x.rate < 0 or e.n < 0 or e.n > x.cap):
		return "水量、容量或速率无效"
	if e.k == "臂" and not pile_ok(e.o+"/方"):
		return "臂所在段无效"
	if e.k in ["沾","离","声","断","抢"] and e.o not in ["0","1"]:
		return "水斗归属无效"
	if e.k == "完" and (int(e.n) not in [-1,0,1] or x.why not in ["数满","钉子没崩完","雨停"]):
		return "胜负或收场原因无效"
	return ""

static func _place_ok(ref: String, x: Dictionary) -> bool:
	if ref.length() < 3 or ref[0] not in ["0","1"] or ref[1] != ":":
		return false
	if not int(x.cells):
		return ref[2] == "板" and ref.substr(3).is_valid_int() and int(x.get("seg",0)) in [1,2,3]
	return ref.length() == 3 and int(ref[2]) > 0 and int(x.cells) in [1,2,3] and int(ref[2])+int(x.cells)<=10

## 试玩四（乙 0810）：规则内部的「没生效」原因，玩家用不上，画面上不说。
const QUIET_WHY := ["两秒","同链","三层","太快","套娃","找不到动手的物品","没有能做的事"]

## 「没成」的小字同一件同一句一晚只冒一次（第六轮试玩二 5）：第 i 条是不是这件这句的头一回。
var _first_notice: Dictionary = {}
func first_notice(i: int) -> bool:
	if _first_notice.is_empty():
		var seen := {}
		for j: int in events.size():
			var e: Dictionary = events[j]
			if e.k in ["没成","到头"]:
				var key := "%s|%s" % [e.s,str(e.get("x",{}).get("why",""))]
				_first_notice[j] = not seen.has(key)
				seen[key] = true
		_first_notice[-1] = true
	return bool(_first_notice.get(i,true))

static func quiet_miss(e: Dictionary) -> bool:
	# 试玩五 0282：「两秒」是从「到头」来的，两种都要藏
	return e.k in ["没成","到头"] and str(e.get("x",{}).get("why","")) in QUIET_WHY

static func pile_ok(pile: String) -> bool:
	return pile.length() == 5 and pile[0] in ["0","1"] and pile[1] == "/" and pile[2] in [
		"1","2","3"] and pile[3] == "/" and pile[4] in ["方","圆","软","气"]

static func destination(e: Dictionary) -> String:
	return str(e.o).left(4) + str(e.x.to) if e.k == "变" else str(e.x.to)

## 这一下之前谁够重装水、之后谁够重，换了边（或从没人到有人），而且这一下的量至少是装水线的一半。
func _find_decisive() -> void:
	decisive.clear()
	var line := 0
	for e: Dictionary in events:
		if e.k == "压" and e.get("x",{}).has("line"):
			line = int(e.x.line)
			break
	var d := 0
	for i: int in events.size():
		var e: Dictionary = events[i]
		if e.k in ["压","涨"] and e.get("x",{}).has("line"):
			line = int(e.x.line)
		if not e.has("d"):
			continue
		var before := d
		d = int(e.d)
		if line <= 0 or e.k not in ["落","移","减"] or str(e.s) == "钱":
			continue
		var was := 0 if before >= line else (1 if -before >= line else -1)
		var now := 0 if d >= line else (1 if -d >= line else -1)
		if now >= 0 and now != was and absi(d-before)*2 >= line:
			decisive[i] = true

func _spacings(strength: float) -> void:
	for i: int in events.size():
		var kind: String = events[i].k
		var span := lerpf(SHORT.get(kind, 0.065), LONG.get(kind, 0.25), maxf(strength,0))
		if decisive.has(i):
			span = maxf(span, lerpf(1.0,1.5,maxf(strength,0)))   # 换边的那一击：停一会儿看清
		if kind == "完" and str(events[i].get("x",{}).get("why","")) == "雨停":
			span = lerpf(1.2,1.8,maxf(strength,0))   # 雨停：先并排比水，再判
		if kind == "崩" and int(events[i].n) == 0:
			span = lerpf(0.7,1.1,maxf(strength,0))   # 最后一根：停够看清板子翻过来
		if kind == "减" and events[i].x.how in ["滚","推","裂","敲"]:
			span = lerpf(0.21,0.54,maxf(strength,0))
		# 极密连锁时，只收紧动作间的空隙及收尾。保留每次响、下落和板子的完整回弹。
		if strength < 0 and span:
			var limit := FALL + 0.0001 if kind == "落" else 1.0/60.0
			if kind in ["没成","到头"]:
				# 这两种字牌自己在场上留 1.2 秒，起笔只需把顺序排开。
				limit = 0.001
			span = lerpf(span,limit,-strength)
		_spans[i] = span
	# 一声包含鼓起与其直接引发的各段动作。独响与短动作要给足 0.35 秒。
	for i: int in steps:
		if events[i].k != "响":
			continue
		var effects := 0.0
		var j := i + 1
		while j < events.size() and int(events[j].c) == i:
			effects += _spans[j]
			j += 1
		_spans[i] = maxf(_spans[i], RING - effects)

func _arrange(strength: float, borrow: bool) -> float:
	_spacings(strength)
	var cursor := 0.0
	var row := -1
	for i: int in events.size():
		var e: Dictionary = events[i]
		if row < 0 or ticks[row] != int(e.t):
			row += 1
			var due := ticks[row] * 0.1
			if row and not borrow:
				due = _clock[row-1] + (ticks[row] - ticks[row-1]) * 0.1
			if row:
				# 上一拍末尾可能还有不占时长的「压」「水」。留出换拍间隔，避免跳到它时越过下一拍。
				cursor += minf(0.055,(ticks[row]-ticks[row-1])*0.02) * maxf(0.015,0.45+strength)
			cursor = maxf(cursor, due)
			_clock[row] = cursor
		starts[i] = cursor
		var span := _spans[i]
		var offset := 0.0
		match e.k:
			"落": offset = FALL
			"减": offset = span * 0.68
			"移", "变", "灌", "溢", "抽", "口", "加", "钉": offset = span * 0.78
		hits[i] = cursor + offset
		cursor += span
		ends[i] = cursor
	return cursor

func event_at(sec: float) -> int:
	return starts.bsearch(sec, false) - 1

func state_at(sec: float) -> int:
	return hits.bsearch(sec, false) - 1

func tick_at(sec: float) -> float:
	var row := _clock.bsearch(sec, false) - 1
	if row < 0:
		return clampf(sec*10.0,0.0,ticks[0])
	if row + 1 == ticks.size():
		return last_tick
	# 一拍内有多少次响都显示同一拍，空档才走到下一拍。实际播放和拖动共用逆映射。
	var advance := _advance_at(row)
	var gap := _clock[row + 1] - advance
	var fraction := clampf((sec - advance) / maxf(gap, 0.00001), 0, 1)
	return lerpf(ticks[row], ticks[row+1], fraction)

func _advance_at(row: int) -> float:
	return ends[_rows[row+1]-1]

func time_for_tick(tick: float) -> float:
	if tick <= 0:
		return 0.0
	if tick < ticks[0]:
		return tick * 0.1
	if tick >= last_tick:
		return _clock[-1]
	var row := maxi(0, ticks.bsearch(floori(tick), false) - 1)
	if tick == ticks[row]:
		return _clock[row]
	var factor := inverse_lerp(ticks[row], ticks[row+1], tick)
	return lerpf(_advance_at(row), _clock[row+1], factor)

func progress(i: int, sec: float) -> float:
	return clampf((sec - starts[i]) / maxf(0.00001, _spans[i]), 0, 1)

func next_step(sec: float, direction: int = 1) -> float:
	var current := event_at(sec + 0.00001)
	var n := steps.bsearch(current, false) if direction > 0 else steps.bsearch(current) - 1
	if n < 0 or n >= steps.size():
		return 0.0 if n < 0 else duration
	return starts[steps[n]]
