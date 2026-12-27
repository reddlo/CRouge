## 一场压板的状态，记日志的小工具，以及板上的事：落、挪、掉水、换形、钉、戳气、滚、临时的臂
## （细则第 5、7、8、10、12.2 节）。每改一次板子记一条带压力差的事件，再把「发生了什么」放进 out 等人响应。
extends RefCounted

const T := preload("res://src/rules/types.gd")
const BoardT := preload("res://src/rules/board.gd")

const LONG := 1000000
const NO_WIN := -9

# ---- 常数（从 rules.json 抄进来，省得每次查字典） ----
var tps: int
var stagger: int
var rate_cap: int
var react_cd: int
var chain_max: int
var leak_pct: int
var gas_leak_pct: int
var tilt_div: int
var roll_ticks: int
var count_from: int
var call_ticks: int
var side_ticks := PackedInt32Array([0, 0])   # 每边沾水时一声几拍：阵容里写了用阵容的，没写用整场的（第 19 节）
var rise_start: int
var rise_step: int
var rise_n: int
var ebb_max: int
var flow_max: int
var end_tick: int
var goo_w_per_sec: int
var money_w: int
var money_max: int
var belly_cap: int
var plank_cap: int
var nested_pct: int
var nested_max: int
var nail_div: int
var nail_deadline: int
var per_seg: int
var tier_pct: Array

# ---- 场上 ----
var catalog: RefCounted
var line: int
var log_on: bool
var events: Array = []
var units: Array = [[], []]          # 两边架上的物品，从里到外
var planks: Array = [[], []]         # 两边的板材（不占格、不接雨的物品）
var guards: Array = [[], []]         # 找「沿」用：物品和板材按格排好
var board: BoardT
var need := PackedInt32Array([3, 3])
var money := PackedInt32Array([0, 0])
var t := 0
var next_due := LONG
var rained := 0
var chain_id := 0
var chain := 0
var layer := 0
var cause := -1
var out: Array = []
var first := 0
var posture := 0
var tilt_run := 0
var shift := 0
var rise := 0
var water_line := 0
var touching := -1
var streak := 0
var called := 0
var banked := PackedInt32Array([0, 0])   # 每边已经装满、锁住的桶数（第四轮试玩：装满的桶不会丢）
var counted := false                     # 这一拍的 step_count 数过没有（装水日志的 done，给回放用）
var announced := PackedInt32Array([0, 0])   # 每边已经喊过几声（多装补满的桶先锁住，声等下一拍再喊）
var dry_until := PackedInt32Array([0, 0])   # 每边到第几拍以前装不进水（「对方 N 秒装不进水」）
var nails := 0
var popped := 0
var winner := NO_WIN
var reason := ""
var last_p0 := 0
var last_p1 := 0
var order: Array = [[], []]
var rainy: Array = []
var listen: Array = [[], []]
var mark_token := 0
var flips := 0                        # 这一场姿态变过几回
var drowned := PackedInt32Array([0, 0])   # 这一场每边掉进水里的总分量，捞从这里扣
var gas_keep := [false, false]        # 这边顶过去的气不漏
var fish_any := [false, false]        # 这边的捞也捞对面的
var lift := PackedInt32Array([0, 0])  # 这一边要沾水得多压出离水线的百分之几
var pins := PackedInt32Array([-1, -1, -1, -1, -1, -1])   # 边 × 3 + 段：按住到第几拍（-1 是没按）
var nest := 0                         # 照做、抖、催套了几层
var gaps := PackedInt32Array([0, 0])  # 每边架上空着几格
var ringing: T.Unit = null            # 正在做接满主效果的那件（空响、赊着只管这一段）
var shields: Array = []               # 护着的块：[块堆, 多少, 到第几拍]
var free_call := PackedInt32Array([0, 0])
var free_used := [false, false]
var nested_room_pct: int
var clock := T.Clock.new()
var relid_ticks: int
var goo_cap: int
var goo_rest: int
var goo_spill: int
var ramp_ticks := PackedInt32Array()     # 每桶最短时间（rules.call_ramp，第 13 节）：第 1、2、3… 桶至少几拍；空 = 照 call_ticks
var ramp_side := [false, false]           # 这一边用不用逐桶的最短时间
var ramp_pct := PackedInt32Array([100, 100])   # 开关或阵容改了一声几拍的，逐桶秒数按这个比例
const RAMP_UNIT := 600
var ramp_late := 0                        # 这一拍起每桶最短时间至多 ramp_late_ticks（rules.call_ramp_late，0 = 不换）
var ramp_late_ticks := 0


## 这一边眼下装一桶要几拍（按正在装的那一桶算，后半场按缩短后的算）。停装、多装都按它折。
func bucket_ticks(side: int) -> int:
	if not ramp_side[side]:
		return side_ticks[side]
	var tk := ramp_ticks[mini(announced[side], ramp_ticks.size() - 1)]
	if ramp_late > 0 and t >= ramp_late:
		tk = mini(tk, ramp_late_ticks)
	return maxi(1, tk * ramp_pct[side] / 100)


## 一拍装进多少份（逐桶最短时间时是 RAMP_UNIT ÷ 这一桶的拍数，平常是 1）。
func bucket_inc(side: int) -> int:
	return side_ticks[side] / bucket_ticks(side) if ramp_side[side] else 1
var rushed := PackedInt32Array([0, 0])   # 每边这一场被抢了几拍
var borrowed := false                 # 正在替别人做（套着的、照做的）：不吃加值


func setup_rules(r: Dictionary, prices: Dictionary) -> void:
	tps = r["ticks_per_sec"]
	stagger = r["rain_stagger"]
	rate_cap = r["rate_cap"]
	react_cd = r["react_cd"]
	chain_max = r["chain_max"]
	leak_pct = r["leak_pct"]
	gas_leak_pct = r["gas_leak_pct"]
	tilt_div = r["tilt_div"]
	roll_ticks = r["roll_ticks"]
	count_from = r["count_from"]
	call_ticks = r["call_ticks"]
	rise_start = r["rise_start"]
	rise_step = r["rise_step"]
	rise_n = r["rise_n"]
	ebb_max = r["ebb_max"]
	flow_max = r["flow_max"]
	end_tick = r["end_tick"]
	goo_w_per_sec = r["goo_w_per_sec"]
	money_w = r["money_w"]
	money_max = r["money_max"]
	belly_cap = r["belly_cap"]
	plank_cap = r["plank_cap"]
	nested_pct = r["nested_pct"]
	nested_max = r["nested_max"]
	nested_room_pct = r["nested_room_pct"]
	relid_ticks = r["relid_ticks"]
	goo_cap = r["goo_cap"]
	goo_rest = r["goo_rest"]
	goo_spill = r["goo_spill"]
	nail_div = r["nail_div"]
	nail_deadline = r["nail_deadline"]
	per_seg = r["cells_per_seg"]
	tier_pct = prices["tier"]


## 打完拆掉物品之间的互相引用（邻居、正对面），不然 RefCounted 成环，一场漏一架。
func release() -> void:
	for side in 2:
		for u in units[side]:
			u.nb_in = null
			u.nb_out = null
			u.front = null
			u.nb_in_x = []
			u.nb_out_x = []
	clock.due.clear()
	out = []


# ================= 日志 =================

func add_ev(k: String, s: String, c: int, o: String, n: int, ch: int, lv: int, d: Variant, x: Dictionary) -> int:
	if not log_on:
		return -1
	var i := events.size()
	var ev := {"i": i, "t": t, "k": k, "s": s, "c": c, "o": o, "n": n, "ch": ch, "lv": lv}
	if d != null:
		ev["d"] = d
	if not x.is_empty():
		ev["x"] = x
	events.append(ev)
	return i


func log_board(k: String, s: String, o: String, n: int, x: Dictionary = {}) -> int:
	if not log_on:
		return -1
	return add_ev(k, s, cause, o, n, chain, layer, board.diff(), x)


func note(k: String, u: T.Unit, o: String, n: int, x: Dictionary = {}) -> int:
	if not log_on:
		return -1
	return add_ev(k, u.ref, cause, o, n, chain, layer, null, x)


## 这一边桶里一共多少水（拍）：锁住的桶加上正在装的那一截。
func water_of(side: int) -> int:
	return streak if touching == side else banked[side] * side_ticks[side]


## 装水日志带的两边桶里水（拍），给回放用：w0 我方、w1 对方。
func water_x(x: Dictionary) -> Dictionary:
	x["w0"] = water_of(0)
	x["w1"] = water_of(1)
	return x


func miss(u: T.Unit, why: String) -> void:
	if log_on:
		add_ev("没成", u.ref, cause, "", 0, chain, layer, null, {"why": why})


func posture_of(side: int) -> int:
	return posture if side == 0 else -posture


# ================= 板上的事 =================

## 分到几段：平分，除不尽的余数给最里那一段（第 3 节）。返回 [段, 份, 段, 份, …]
static func parts(n: int, segs: PackedInt32Array) -> PackedInt32Array:
	var k := segs.size()
	if k == 1:
		return PackedInt32Array([segs[0], n])
	var each := T.fdiv(n, k)
	var res := PackedInt32Array()
	for i in k:
		res.append(segs[i])
		res.append(n - each * (k - 1) if i == 0 else each)
	return res


## 落块（第 5 节）。先戳气，再加分量。整下只算一次「落块」。带小的其中几成挪到往里一段。
func land(u: T.Unit, shape: int, weight: int, segs: PackedInt32Array) -> void:
	if weight <= 0:
		miss(u, "放的重量是零")
		return
	var inner := weight * u.leak_in / 100
	var rest := weight - inner
	var out_half := rest / 2 if u.split_out else 0     # 分两半，一半往外一段
	rest -= out_half
	var pieces := PackedInt32Array()
	for half in (PackedInt32Array([(rest + 1) / 2, rest / 2]) if u.split else PackedInt32Array([rest])):
		pieces.append_array(parts(half, segs))
	if inner:
		pieces.append(maxi(0, segs[0] - 1))
		pieces.append(inner)
	if out_half:
		var top := 0
		for s in segs:
			top = maxi(top, s)
		pieces.append(top + 1)
		pieces.append(out_half)
	var first_id := -1
	var landed := PackedInt32Array()
	var sharp := T.has_tag(u.tags, "尖")
	for j in range(0, pieces.size(), 2):
		var seg := pieces[j]
		var part := pieces[j + 1]
		if part <= 0:
			continue
		if seg > 2:                            # 梢段再往外：落下去就掉进水里
			put(u, u.side, 2, shape, part)
			sink(T.pile_id(u.side, 2, shape), part, "掉", u)
			continue
		if sharp:
			prick(u.side, seg, part, u)
		var i := put(u, u.side, seg, shape, part)
		first_id = i if first_id < 0 else first_id
		if not seg in landed:
			landed.append(seg)
	var ev := T.Ev.new(T.E_FALL, u.side, weight, u, T.pile_id(u.side, segs[0], shape), first_id, u.side)
	ev.segs = landed
	out.append(ev)
	for y in units[u.side]:                    # 赊到外侧邻居落块的，同一步里一起落下
		var yu: T.Unit = y
		if yu.owe_out and yu.owed > 0 and yu.is_out(u):
			var n := yu.owed * (100 + yu.owe_bonus) / 100
			yu.owed = 0
			land(yu, yu.owe_shape, n, yu.segs)


func put(u: T.Unit, side: int, seg: int, shape: int, n: int) -> int:
	if n <= 0:
		return -1
	var p := T.pile_id(side, seg, shape)
	board.add(p, n)
	if u != null and u.guard and shape != T.GS:      # 护着：这么多拍内对面碰不到
		shields.append(PackedInt32Array([p, n, t + u.guard]))
	var nailed := u != null and u.nailed and shape != T.GS
	if nailed:
		board.add_nail(p, n)
	if not log_on:
		return -1
	return log_board("落", u.ref, T.pile_ref(p), n, {"nail": n} if nailed else {})


## 把 n 从一堆挪到另一堆，过垫子也走这里。钉住的不会被叫来挪。
## 那一段被按住了：推、裂、归堆、对换、换形、吞、敲、滚都动不了。
func pinned(p: int, u: T.Unit) -> bool:
	if pins[p / 4] >= t:
		if u != null:
			miss(u, "被按住，动不了")
		return true
	return false


## 占座：对面送过来的块（对面动手，或滚过垫子）进不了带 guard_seg 的那件的开口那段。
func seat_guard(src: int, dst: int, u: T.Unit) -> T.Unit:
	var dside := dst / 12
	if not (u == null and src / 12 != dside) and not (u != null and u.side != dside):
		return null
	for x in units[dside]:
		if x.guard_seg and (dst % 12) / 4 in x.segs:
			return x
	return null


func move(src: int, dst: int, n: int, how: String, u: T.Unit) -> void:
	if pinned(src, u):
		return
	var keeper := seat_guard(src, dst, u)
	if keeper != null:
		if u != null:
			miss(u, "那一段被占着")
		else:
			var gi := log_board("挡", keeper.ref, T.pile_ref(src), n)
			out.append(T.Ev.new(T.E_BLOCK, dst / 12, n, keeper, src, gi, dst / 12))
		return
	board.take_loose(src, n)
	board.add(dst, n)
	var i := -1
	if log_on:
		i = log_board("移", u.ref if u else "板", T.pile_ref(src), n, {"to": T.pile_ref(dst), "how": how})
	var side := src / 12
	var dside := dst / 12
	if how == "滚" and dside == side:
		out.append(T.Ev.new(T.E_ROLL, side, n, null, dst, i))
	if dside != side:
		out.append(T.Ev.new(T.E_CROSS, dside, n, u, dst, i, u.side if u else -1))
	if u and u.side != side:
		out.append(T.Ev.new(T.E_HIT, side, n, u, src, i, u.side))


## 掉进水里：滚出头、推出头、敲下来，都算（第 8 节）。
func sink(p: int, n: int, how: String, u: T.Unit) -> void:
	if pinned(p, u):
		return
	if u != null and u.side != p / 12 and board.prot_side == p / 12:
		n = mini(n, board.w[p] - board.prot[p % 12])   # 护着的敲不掉
		if n <= 0:
			miss(u, "被护着，削不动")
			return
	var got := board.remove(p, n)
	if got <= 0:
		return
	drowned[p / 12] += got
	var i := -1
	if log_on:
		i = log_board("减", u.ref if u else "板", T.pile_ref(p), got, {"how": how})
	var side := p / 12
	out.append(T.Ev.new(T.E_SINK, side, got, u, p, i, u.side if u else -1))
	if u and u.side != side:
		out.append(T.Ev.new(T.E_HIT, side, got, u, p, i, u.side))


func swallow_pile(p: int, n: int, u: T.Unit) -> void:
	if pinned(p, u):
		return
	board.take_loose(p, n)
	u.stash += n
	var i := -1
	if log_on:
		i = log_board("减", u.ref, T.pile_ref(p), n, {"how": "吞"})
		note("吞", u, u.ref, n, {"total": u.stash})
	if p / 12 != u.side:
		out.append(T.Ev.new(T.E_HIT, p / 12, n, u, p, i, u.side))
	stashed(u, n, u)


## 肚里的数变多了（攒、吞、被递进来、放债），两侧邻居可能要应。
func stashed(x: T.Unit, n: int, actor: T.Unit) -> void:
	if n > 0:
		out.append(T.Ev.new(T.E_STASH, x.side, n, x, -1, -1, actor.side))


func turn_pile(p: int, to: int, n: int, u: T.Unit) -> void:
	if pinned(p, u):
		return
	var dst := p - p % 4 + to
	board.take_loose(p, n)
	board.add(dst, n)
	var i := -1
	if log_on:
		i = log_board("变", u.ref, T.pile_ref(p), n, {"to": T.SHAPE_NAMES[to]})
	out.append(T.Ev.new(T.E_TURN, p / 12, n, u, dst, i, u.side))
	if p / 12 != u.side:
		out.append(T.Ev.new(T.E_HIT, p / 12, n, u, p, i, u.side))


func nail_pile(p: int, n: int, u: T.Unit) -> void:
	board.add_nail(p, n)
	if log_on:
		log_board("钉", u.ref, T.pile_ref(p), n)


func prick(side: int, seg: int, n: int, u: T.Unit) -> int:
	var p := T.pile_id(side, seg, T.GS)
	var got := board.remove(p, n)
	if got:
		var i := -1
		if log_on:
			i = log_board("减", u.ref, T.pile_ref(p), got, {"how": "戳"})
		out.append(T.Ev.new(T.E_POP, side, got, u, p, i, u.side))
	return got


## 圆块往低处滚一段（第 8 节）。先算好每堆滚多少，再从最低处开始挪，免得同一块滚两回。
func roll(sides: PackedInt32Array, u: T.Unit) -> void:
	var low := 0 if posture > 0 else 1
	var path := [low, 2, low, 1, low, 0, 1 - low, 0, 1 - low, 1, 1 - low, 2]
	var plan := PackedInt32Array()
	for j in range(0, 12, 2):
		var side: int = path[j]
		var seg: int = path[j + 1]
		if not side in sides:
			continue
		var p := T.pile_id(side, seg, T.RD)
		var total := board.w[p]
		if total == 0:
			continue
		var guard := _guard(side, seg)
		if guard:
			var gi := log_board("挡", guard.ref, T.pile_ref(p), total)
			out.append(T.Ev.new(T.E_BLOCK, side, total, guard, p, gi, side))
			continue
		var n := board.can_roll(side, seg)
		if n < total and log_on and board.w[p + 1]:
			log_board("粘", "板", T.pile_ref(p), total - n)
		if n:
			plan.append(side)
			plan.append(seg)
			plan.append(n)
	for j in range(0, plan.size(), 3):
		var side := plan[j]
		var seg := plan[j + 1]
		var n := plan[j + 2]
		var src := T.pile_id(side, seg, T.RD)
		if side == low:
			if seg == 2:
				sink(src, n, "滚", u)
			else:
				move(src, src + 4, n, "滚", u)
		elif seg == 0:
			move(src, T.pile_id(low, 0, T.RD), n, "滚", u)
		else:
			move(src, src - 4, n, "滚", u)


## 这一段有没有自己人的「沿」：物品和板材按格排，同格物品在前，取最里那件。
func _guard(side: int, seg: int) -> T.Unit:
	for x in guards[side]:
		var xu: T.Unit = x
		if T.has_tag(xu.tags, "沿") and seg in xu.segs:
			return xu
	return null


func lever(side: int, seg: int, n: int, ticks: int, up: bool, u: T.Unit) -> void:
	var k := side * 3 + seg
	var old_n: int = board.plus_n[k] if up else board.minus_n[k]
	var old_until: int = board.plus_until[k] if up else board.minus_until[k]
	var top := maxi(old_n, n)
	var until := maxi(old_until, t + ticks)
	board.set_lever(up, side, seg, top, until)
	next_due = mini(next_due, until)
	if log_on:
		log_board("臂", u.ref, "%d/%d" % [side, seg + 1], top, {"up": 1 if up else 0, "until": until})
