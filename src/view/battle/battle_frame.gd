class_name BattleFrame
extends RefCounted
## 全景、特写、点击判定共用这套坐标。每帧均为演出时刻的纯采样，拖回去不会多抖一下。

const Replay := preload("res://src/view/battle/battle_replay.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Score := preload("res://src/view/battle/battle_score.gd")
const Motion := preload("res://src/view/common/water_motion.gd")
const PIVOT := Vector2(960, 673)
const RADIUS := 782.0
const SEA := 966.0
const WELL := 213.0
const RACK := 112.0
const RACK_INSET := 28.0
const ITEM_Y := 263.0
const ITEM_HEIGHT := 248.0
const SEG := 214.0
const SIGN_HEIGHT := 66.0
const SIGN_STEP := SIGN_HEIGHT+4.0
const SEGMENTS := ["","Inner","Middle","Outer"]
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
var focus: String = ""
var action: Dictionary = {}
var rails: Array[PackedFloat32Array] = []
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

func measure_rack(replay: Replay) -> void:
	rails.clear()
	for side: int in 2:
		var cells := clampi(int(replay.sides[side].get("cells",9)),1,9)
		for card: Dictionary in replay.cards.values():
			if int(card.side) == side:
				cells = maxi(cells,int(card.cell)+int(card.cells)-1)
		var widths := PackedFloat32Array()
		widths.resize(cells)
		widths.fill(0.21)
		# 开场小课：每格一样宽、位置不随挂了什么变，玩家才认得出「同一格」（23-tutorial 第一节）
		var even := bool(replay.options.get("even_rack",false))
		if even:
			widths.fill(1.0)
		for card: Dictionary in replay.cards.values():
			if int(card.side) != side or even:
				continue
			var count := int(card.cells)
			for j: int in range(int(card.cell)-1,int(card.cell)-1+count):
				widths[j] = [0.0,1.20,1.0,0.89][count]
		var points := PackedFloat32Array([0.0])
		for w: float in widths:
			points.append(points[-1]+w)
		var pitch := minf(186.0,895.0/points[-1])
		for j: int in points.size():
			points[j] *= pitch
		rails.append(points)

func item_rect(card: Dictionary) -> Rect2:
	var rail := rails[int(card.side)]
	var first := int(card.cell)-1
	var last := first+int(card.cells)
	var dx := RACK_INSET + (rail[first]+rail[last])*0.5
	var pos := Vector2(960 + sign_side(int(card.side)) * dx, ITEM_Y)
	var size := Vector2(rail[last]-rail[first]-7,ITEM_HEIGHT)
	return Rect2(pos - size * 0.5, size)

static func segment(key: String) -> float:
	return sign_side(int(key[0])) * ((int(key[2]) - 0.5) * SEG + 8.0)

func _keyframes() -> void:
	var diff := 0
	var level := game.start_line
	var lift := [0,0]
	var water := SEA
	var wet := -1
	var nails := int(game.options.get("nails", 0))
	var pose := 0
	for i: int in score.events.size():
		var e: Dictionary = score.events[i]
		if e.get("x", {}).get("how") == "滚":
			_rolls.append(i)
		if e.has("d"):
			diff = int(e.d)
		elif e.k == "涨":
			water = SEA - int(e.n) * 7.0
			level = int(e.x.line)
			_rises.append(i)
		elif e.k == "加" and e.x.how == "撑着":
			game.lift_for(e,lift)
		elif e.k == "沾":
			wet = int(e.o)
		elif e.k == "离":
			wet = -1
		elif e.k == "崩":
			nails = int(e.n)
		elif e.k == "姿态":
			pose = int(e.n)
		else:
			continue
		var reach := water - PIVOT.y - WELL
		var line := game.threshold(level,lift,0 if diff >= 0 else 1)
		var slope := clampf(diff / float(maxi(1, line)), -1.0, 1.0) * (reach - 9)
		# 改压和离水分两条写。压力已被另一头赶过时，不能还把旧斗锁在水面。
		if wet >= 0 and sign_side(wet) * diff >= line:
			slope = sign_side(wet) * (reach + 17 + minf(18.0, absf(diff) / float(maxi(1, line)) * 4))
		# 试玩五 0043：规则按「差得不多」算平（姿态 0）时，板子也画平，免得写着「是平的」看着却歪
		var target := 0.0 if nails or (pose == 0 and wet < 0) else atan(slope / RADIUS)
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
	var c := FrameCost.begin()
	game.seek(score.state_at(sec))
	state = game.state
	FrameCost.add("·模拟", c)
	c = FrameCost.begin()
	_focus_action()
	_transform_board()
	FrameCost.add("·板角", c)
	c = FrameCost.begin()
	_arrange_piles()
	FrameCost.add("·排堆", c)
	c = FrameCost.begin()
	_anticipate()
	_update_items()
	FrameCost.add("·物品更新", c)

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
			# 最后一根崩开那一下给足分量：整块板先往上一弹再砸下去，往重的那头甩
			var last := int(e.n) == 0
			center.y -= rebound * (38.0 if last else 14.0)
			angle += rebound * (0.06 if last else 0.024) if not state.nails else 0.0
		elif e.k == "声":
			angle += sign_side(int(e.o)) * rebound * 0.013

func _arrange_piles() -> void:
	piles.clear()
	for side: int in 2:
		for seg: int in range(1,4):
			var prefix := "%d/%d/" % [side,seg]
			_segment_piles(prefix,piles)
			var gas := prefix + "气"
			var amount := int(state.weights.get(gas,0))
			if amount > 0:
				var width := block_width(amount,"气")
				piles[gas] = Rect2(segment(gas)-width/2,gas_top(gas),width,gas_height(width))

# 预告也用落定后的堆位，两个形状挤在一段时，下砸的块不会横着跳到隔壁。
func _segment_piles(prefix: String, out: Dictionary, landing: String = "", added: int = 0) -> void:
	var widths := {}
	var w := 0.0
	for shape: String in ["方","圆","软"]:
		var key := prefix + shape
		var n := int(state.weights.get(key,0)) + (added if key == landing else 0)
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
		var cx := segment(key) + sign_side(int(prefix[0])) * (dx + width/2 + 4*fit)
		out[key] = Rect2(cx-width/2,-height-11,width,height)
		dx += width+8*fit

func lever_top(key: String) -> float:
	return 101.0+60.0 if key.ends_with("1") and key.left(4)+"0" in state.arms else 101.0

## 气泡挂在压牌下面：两块压牌、内侧一块都是小签（高 36），其余一块整牌（高 66）。
func gas_top(key: String) -> float:
	var seg := key.left(4)
	var count := int(seg+"0" in state.arms) + int(seg+"1" in state.arms)
	if not count:
		return 97.0
	return 101.0 + (60.0*count if count > 1 or seg[2] == "1" else SIGN_STEP)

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
			# 预告是下一步的线索。关动效保留固定歪角，少动效缩小摆幅。
			var lean := smoothstep(0.5,0.0,left)*0.45
			if power<1.0:
				lean = 0.25 if power==0.0 else 0.17+lean*power
			tilt[e.o] = lean*signf(angle)

func _focus_action() -> void:
	focus = ""
	action = {}
	if not event:
		return
	if kind in ["响","应"]:
		focus = event.s
		for i: int in range(index+1,score.events.size()):
			var next: Dictionary = score.events[i]
			if next.k in ["水","压"]:
				continue
			if next.c == index and next.s == focus:
				action = next
			break
	elif event.s in game.planks or kind in ["落","移","减","变","钉","灌","溢","抽","口","白流","加","攒","吞","倒","臂","抢","断"]:
		if event.s in items or event.s in game.planks:
			focus = event.s
			action = event
		if kind == "溢":
			for i: int in range(index-1,-1,-1):
				var prior: Dictionary = score.events[i]
				if prior.c != event.c:
					break
				if prior.k in ["灌","溢"] and prior.o in items:
					focus = prior.o
					break

func has_path() -> bool:
	return not focus.is_empty() and (kind != "应" or phase>=0.38) and action.get("k","") in [
		"落","移","减","变","钉","口","灌","溢","抽","\u767d\u6d41"]   # 日志里的事件键，原样

func drop_path(e: Dictionary) -> PackedVector2Array:
	var key: String = e.o
	var x_at := segment(key)
	var from := anchor(e.s,"open") if e.s in items or e.s in game.planks else Vector2(960+x_at,391)
	if e.get("x",{}).get("how") == "糊掉下来" and previous("揭"):
		from = anchor(previous("揭").o,"mouth")
	if key[4] == "气":
		return PackedVector2Array([board(Vector2(x_at,238)),board(Vector2(x_at,225)),
			board(Vector2(x_at,gas_top(key)+36))])
	var final := piles
	if sec < score.hits[int(e.i)]:
		final = {}
		_segment_piles(key.left(4),final,key,int(e.n))
	if final.has(key):
		x_at = final[key].get_center().x
	var foot := board(Vector2(x_at,-5))
	if e.s in game.planks:
		return PackedVector2Array([from,Vector2(foot.x,maxf(491,foot.y-179)),foot])
	var elbow := Vector2(foot.x,from.y+minf(52,absf(from.x-foot.x)*0.6))
	return PackedVector2Array([from,elbow,foot])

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
		var active := ref == focus
		var force := 1.2 if kind in ["响","应"] else 0.37
		view.set_pose(float(active), sin(PI*pulse)*force if active else 0.0, taut)
		# 20 号文档第四节：水面按演出时钟算（暂停就停，跳着看直接到位）
		var track: Variant = game.tracks.get(ref)
		if track != null:
			view.set_motion(Motion.sample(track, sec, amount / maxf(1.0,cap)), track.seed)
		else:
			view.set_water(amount / maxf(1.0,cap))
		view.set_mouth(game.mouth_at(ref))
		view.set_contents(int(state.belly.get(ref,0)),state.mods.get(ref,{}).size())
		var side := int(game.cards[ref].side)
		var drop := 0.0
		if state.winner >= 0 and side != state.winner:
			drop = 26 * power * (1.0 - pow(1.0-phase,3))
		view.position.y = ITEM_Y - view.size.y/2 + drop
		view.modulate = Color.WHITE if active or focus.is_empty() else Color(0.89,0.89,0.89)
		view.z_index = 1 if active else 0

func board(local: Vector2) -> Vector2:
	return center + local.rotated(angle)

func inlay_rect(ref: String) -> Rect2:
	var wood: Dictionary = game.planks[ref]
	var both: bool = game.wood_by_segment[wood.key].size() > 1
	var offset := (int(wood.slot)*2-1)*sign_side(int(wood.side))*50.0 if both else 0.0
	var extent := Vector2(94 if both else 179,43)
	var p := Vector2(segment(wood.key)+offset,78)
	p.y -= inlay_pulse(ref)*10
	return Rect2(p-extent/2,extent)

func inlay_pulse(ref: String) -> float:
	if focus != ref:
		return 0.0
	var u := phase if kind != "应" or int(event.c) < 0 else clampf((phase-0.38)/0.62,0,1)
	return sin(u*PI)*power*(1.0 if kind=="应" else 0.48)

func anchor(ref: String, key: String = "center") -> Vector2:
	if ref in game.planks:
		var tile := inlay_rect(ref)
		return board(tile.get_center()-Vector2(0,19 if key=="open" else 0))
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

## 只有开口正对的格子算。两格件从靠里的格子查起，空了才查另一格。
func opposite(ref: String) -> String:
	if not game.cards.has(ref):
		return ""
	var here: Dictionary = game.cards[ref]
	var count := int(here.cells)
	var first := int(here.cell)+(0 if count==2 else count>>1)
	for cell: int in range(first,first+(2 if count==2 else 1)):
		for other: String in game.cards:
			var there: Dictionary = game.cards[other]
			if here.side!=there.side and cell>=int(there.cell) and cell<int(there.cell)+int(there.cells):
				return other
	return ""

func locate(pos: Vector2) -> String:
	for ref: String in items:
		var item: Control = items[ref]
		if item.get_rect().has_point(pos):
			return ref
	var local := (pos-center).rotated(-angle)
	for ref: String in game.planks:
		if inlay_rect(ref).has_point(local):
			return ref
	for ref: String in piles:
		if piles[ref].grow(4).has_point(local):
			return ref
	for side: int in 2:
		if Rect2(bucket(side)-Vector2(130,66),Vector2(260,260)).has_point(pos):
			return str(side)
	if pos.y < 98 and (pos.x < 308 or pos.x > 1612):
		return "压"
	if absf(local.x) < 650 and local.y >= 0 and local.y < 105+2*SIGN_STEP:
		var segment_id := clampi(1+floori((absf(local.x)-8)/SEG),1,3)
		var segment_key := "%d/%d" % [0 if local.x >= 0 else 1,segment_id]
		if local.y < maxf(114,gas_top(segment_key+"/")+4):
			return segment_key
	if pos.y > sea-8 and pos.y < 974:
		return "水面"
	return ""
