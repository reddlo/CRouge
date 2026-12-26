class_name BattleFrame
extends RefCounted
## 全景、特写、点击判定共用这套坐标。每帧均为演出时刻的纯采样，拖回去不会多抖一下。

const Replay := preload("res://src/view/battle/battle_replay.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Score := preload("res://src/view/battle/battle_score.gd")
const PIVOT := Vector2(960, 658)
const RADIUS := 782.0
const SEA := 966.0
const WELL := 213.0
const RACK := 126.0
const ITEM_Y := 285.0
const SEG := 214.0
const OFF := -999.0

var game: Replay
var score: Score
var state: Dictionary
var sec: float
var tick: float
var index: int
var event: Dictionary = {}
var phase: float
var kind: String
var x: Dictionary
var power: float
var sea: float
var angle: float
var center: Vector2
var piles: Dictionary = {}
var notes: Array[Rect2] = []
var items: Dictionary = {}
var tilt: Dictionary = {}
var waves: float
var hover: String = ""
var alt: bool = false
var _angles := PackedFloat64Array()
var _seas := PackedFloat64Array()
var _keys := PackedFloat64Array()
var _rolls := PackedInt32Array()
var _rises := PackedInt32Array()

func setup(replay: Replay, art: Dictionary) -> void:
	game = replay
	score = game.score
	items = art
	_keys.clear()
	_angles.clear()
	_seas.clear()
	_rolls.clear()
	_rises.clear()
	_keyframes()
	sample(0.0)

static func sign_side(side: int) -> int:
	return 1 if side == 0 else -1

static func rack_spacing(cells: int) -> float:
	return minf(138.0, 840.0 / maxi(1, cells))

static func item_rect(card: Dictionary, cells: int) -> Rect2:
	var spacing := rack_spacing(cells)
	var count := int(card.cells)
	var dx := 38 + (int(card.cell) - 1 + count * 0.5) * spacing
	var pos := Vector2(960 + sign_side(int(card.side)) * dx, ITEM_Y)
	var size := Vector2(spacing * count - 13, 204)
	return Rect2(pos - size * 0.5, size)

static func segment(key: String) -> float:
	return sign_side(int(key[0])) * ((int(key[2]) - 0.5) * SEG + 8.0)

func _keyframes() -> void:
	var diff := 0
	var line := game.start_line
	var water := SEA
	var wet := -1
	var nails := int(game.options.get("nails", 0))
	for i: int in score.events.size():
		var e: Dictionary = score.events[i]
		if e.get("x", {}).get("how") == "滚":
			_rolls.append(i)
		if e.has("d"):
			diff = int(e.d)
		elif e.k == "涨":
			water = SEA - int(e.n) * 7.0
			line = int(e.x.line)
			_rises.append(i)
		elif e.k == "沾":
			wet = int(e.o)
		elif e.k == "离":
			wet = -1
		elif e.k == "崩":
			nails = int(e.n)
		elif e.k != "姿态":
			continue
		var reach := water - PIVOT.y - WELL
		var slope := clampf(diff / float(maxi(1, line)), -1.0, 1.0) * (reach - 9)
		# 改压和离水分两条写。压力已被另一头赶过时，不能还把旧斗锁在水面。
		if wet >= 0 and sign_side(wet) * diff >= line:
			slope = sign_side(wet) * (reach + 17 + minf(18.0, absf(diff) / float(maxi(1, line)) * 4))
		var target := 0.0 if nails else atan(slope / RADIUS)
		if not _angles.is_empty() and is_equal_approx(target,_angles[-1]) and water == _seas[-1]:
			continue
		_angles.append(target)
		_seas.append(water)
		_keys.append(score.hits[i])

func sample(time: float) -> void:
	sec = clampf(time, 0, score.duration)
	tick = score.tick_at(sec)
	index = score.event_at(sec)
	event = score.events[index] if index >= 0 and sec < score.ends[index] else {}
	kind = str(event.get("k", ""))
	x = event.get("x", {})
	phase = score.progress(index, sec) if event else 1.0
	power = [0.0,0.38,1.0][clampi(Cut.motion,0,2)]
	if power == 0.0 and event:
		phase = 0.68
	game.seek(score.state_at(sec))
	state = game.state
	_transform_board()
	_arrange_piles()
	_anticipate()
	_update_items()

func _transform_board() -> void:
	var key := _keys.bsearch(sec,false) - 1
	angle = 0.0
	center = PIVOT
	sea = SEA
	if key >= 0:
		var blend := smoothstep(0.0, 0.22 * power, sec - _keys[key]) if power else 1.0
		angle = lerpf(_angles[key-1] if key else 0.0, _angles[key], blend)
		sea = lerpf(_seas[key-1] if key else SEA, _seas[key], blend)
	for i: int in range(game.cursor, -1, -1):
		var u := (sec - score.hits[i]) / Score.SETTLE
		if u > 1.0:
			break
		var e: Dictionary = score.events[i]
		var rebound := sin(u*TAU) * (1.0-u) * power
		if e.k == "落":
			var force := clampf(8 + sqrt(float(e.n)) * 1.2, 10, 35) * rebound
			if str(e.o).ends_with("气"):
				force *= -0.7
			center.y += force * 0.43
			if not state.nails:
				angle += sign_side(int(e.o[0])) * force * 0.00093
		elif e.k == "崩":
			center.y -= rebound * 14
			angle += rebound * 0.024 if not state.nails else 0.0
		elif e.k == "声":
			angle += sign_side(int(e.o)) * rebound * 0.013

func _arrange_piles() -> void:
	piles.clear()
	for side: int in 2:
		for seg: int in range(1,4):
			var prefix := "%d/%d/" % [side,seg]
			var widths := {}
			var w := 0.0
			for shape: String in ["方","圆","软"]:
				var key := prefix + shape
				var n := int(state.weights.get(key,0))
				if n > 0:
					widths[key] = block_width(n,shape)
					w += float(widths[key]) + 8.0
			var fit := minf(1, (SEG-5) / maxf(w, 1.0))
			var dx := -w*fit*0.5
			for key: String in widths:
				var width := float(widths[key])*fit
				var height := width * (0.49 if key[4] == "软" else 0.99)
				if key[4] == "方" and float(widths[key]) > width * 1.26:
					height = minf(170, float(widths[key]) * float(widths[key]) / width)
				var cx := segment(key) + sign_side(side) * (dx + width/2 + 4*fit)
				piles[key] = Rect2(cx-width/2,-height-11,width,height)
				dx += width+8*fit
			var gas := prefix + "气"
			var amount := int(state.weights.get(gas,0))
			if amount > 0:
				var width := block_width(amount,"气")
				piles[gas] = Rect2(segment(gas)-width/2,gas_top(gas),width,gas_height(width))

func lever_top(key: String) -> float:
	return 145.0 if key.ends_with("1") and key.left(4)+"0" in state.arms else 101.0

func gas_top(key: String) -> float:
	var seg := key.left(4)
	var count := int(seg+"0" in state.arms) + int(seg+"1" in state.arms)
	return 97.0 + 44.0 * count

static func gas_height(width: float) -> float:
	return maxf(54.0, width*0.49)

static func block_width(n: int, shape: String) -> float:
	if shape == "气":
		# 小气团也得露出板底，分得清两侧的逸气口和板上的白色刀痕。
		return clampf(78.0+sqrt(float(n))*9.1,86,192)
	var wide := shape == "软"
	return clampf((35.0+sqrt(float(n))*7.3) * (1.5 if wide else 1.0), 45, 199 if wide else 178)

func _anticipate() -> void:
	waves = 0.0
	tilt.clear()
	for i: int in _rises:
		if score.starts[i] > sec:
			var left := score.starts[i]-sec
			waves = smoothstep(2.0,0.0,left)*power if power else float(left <= 2.0)
			break
	for i: int in _rolls:
		var left := score.starts[i]-sec
		if left > 0.5:
			break
		if left > 0:
			var e: Dictionary = score.events[i]
			tilt[e.o] = smoothstep(0.5,0.0,left) * power * signf(angle) * 0.45

func _update_items() -> void:
	for ref: String in items:
		var view: Control = items[ref]
		var w: Dictionary = state.water.get(ref,{})
		var amount := game.water_at(ref, tick)
		var cap := float(w.get("cap",0))
		var per_tick := int(w.get("rate",0)) * int(game.cards[ref].cells)
		var taut := 0.0
		if per_tick > 0 and amount < cap:
			taut = clampf(1.0-(cap-amount)/(5*per_tick),0,1)
		var pulse := phase
		if kind == "应" and int(event.c) >= 0:
			pulse = clampf((phase-0.38)/0.62,0,1)
		var active: bool = kind in ["响","应"] and ref == event.s and (kind == "响" or pulse > 0)
		view.set_pose(float(active), sin(PI*pulse) if active else 0.0, taut)
		view.set_water(amount / maxf(1.0,cap))
		view.set_mouth(game.mouth_at(ref))
		view.set_contents(int(state.belly.get(ref,0)),state.mods.get(ref,{}).size())
		var side := int(game.cards[ref].side)
		var drop := 0.0
		if state.winner >= 0 and side != state.winner:
			drop = 26 * power * (1.0 - pow(1.0-phase,3))
		view.position.y = ITEM_Y - view.size.y/2 + drop
		view.modulate = Color.WHITE if active or kind not in ["响","落","应"] else Color(0.92,0.92,0.92)

func board(local: Vector2) -> Vector2:
	return center + local.rotated(angle)

func anchor(ref: String, key: String = "center") -> Vector2:
	if ref in game.planks:
		return board(Vector2(segment(game.planks[ref].key),45))
	if items.has(ref):
		var view: Control = items[ref]
		return view.get_transform() * view.anchor(key)
	if ref in piles:
		return board(piles[ref].get_center())
	if ref.contains("/"):
		return board(Vector2(segment(ref), -60))
	if ref in ["0","1"]:
		return bucket(int(ref))
	return Vector2(960, 740)

func bucket(side: int) -> Vector2:
	var dx := sign_side(side) * RADIUS
	return Vector2(center.x + dx, center.y + tan(angle) * dx + 23)

func age(key: String) -> float:
	if not state.last.has(key):
		return INF
	return sec - score.hits[int(state.last[key])]

func previous(key: String) -> Dictionary:
	return score.events[int(state.last[key])] if state.last.has(key) else {}

func locate(pos: Vector2) -> String:
	for ref: String in items:
		var item: Control = items[ref]
		if item.get_rect().has_point(pos):
			return ref
	var local := (pos-center).rotated(-angle)
	for ref: String in piles:
		if piles[ref].grow(4).has_point(local):
			return ref
	for side: int in 2:
		if Rect2(bucket(side)-Vector2(130,66),Vector2(260,260)).has_point(pos):
			return str(side)
	if pos.y < 98 and (pos.x < 308 or pos.x > 1612):
		return "压"
	if absf(local.x) < 650 and local.y >= 0 and local.y < 189:
		var segment_id := clampi(1+floori((absf(local.x)-8)/SEG),1,3)
		var segment_key := "%d/%d" % [0 if local.x >= 0 else 1,segment_id]
		if local.y < maxf(114,gas_top(segment_key+"/")+4):
			return segment_key
	if pos.y > sea-8 and pos.y < 974:
		return "水面"
	return ""
