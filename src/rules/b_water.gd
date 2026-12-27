## 水和口：灌与溢、糊盖敞、记水位（细则第 6.2、9 节）；挑目标（第 11 节）；触发和条件（第 12.3 节）。
extends "res://src/rules/b_base.gd"

const SEG_SETS := {"near": [0], "mid": [1], "tip": [2], "away": [1, 2], "any": [0, 1, 2]}


# ================= 水 =================

## 水位只在「不按老样子涨」的时候记一笔。
func note_water(u: T.Unit) -> void:
	if log_on and u.c.cap:
		var r := 0 if u.done else u.rate(rate_cap)
		add_ev("水", u.ref, cause, "", u.water, chain, layer, null,
			{"rate": r, "cap": u.c.cap, "since": maxi(rained, u.starts)})


## 灌：水从 u 走到 target，再往外溢。每到下一件漏两成，中间每空一格再漏两成。
## 水的性子：经过 no_leak、pass_water 的那件，从它接着走的那一步不漏；pass_water、sieve 一滴不装；
## sieve 把流到的全算白流；backflow 装不下的往里走（找里侧最近、这一回还没经过的）。
func pour(u: T.Unit, target: T.Unit, n: int) -> void:
	var keep := 100 - leak_pct
	var steps := 0
	if target == u:
		steps = 0
	elif target.cell > u.cell:
		steps = target.cell - u.last_cell
	else:
		steps = u.cell - target.last_cell
	var is_first := true
	var x := target
	var came := u
	var w := n
	var seen: Array = []
	while true:
		if came == u or not (came.no_leak or came.pass_water):
			for _s in steps:
				w = T.fdiv(w * keep, 100)
		if w <= 0:
			return
		var room := 0 if (x.done or not x.c.cap or x.sieve or x.pass_water) else x.c.cap - x.water
		var take := w if w < room else room
		x.water += take
		var i := -1
		if log_on:
			i = add_ev("灌" if is_first else "溢", u.ref, cause, x.ref, take, chain, layer, null, {"come": w})
		if take:
			note_water(x)
		if x != u:
			out.append(T.Ev.new(T.E_WET, x.side, w, x, -1, i, u.side))
		w -= take
		seen.append(x)
		if w <= 0:
			return
		var nxt := _next_flow(x, seen)
		if x.sieve or nxt == null:
			if log_on:
				i = add_ev("白流", x.ref, cause, "", w, chain, layer, null, {})
			out.append(T.Ev.new(T.E_WASTE, x.side, w, x, -1, i, u.side))
			return
		out.append(T.Ev.new(T.E_SPILL, x.side, w, x, -1, i, u.side))
		steps = (x.cell - nxt.last_cell) if x.backflow else (nxt.cell - x.last_cell)
		is_first = false
		came = x
		x = nxt


## 水从 x 接着往哪件走：平常往外找最近的；倒流的往里找最近的；走过的不再去。
func _next_flow(x: T.Unit, seen: Array) -> T.Unit:
	var list: Array = units[x.side]
	if x.backflow:
		for k in range(list.size() - 1, -1, -1):
			var y: T.Unit = list[k]
			if y.cell < x.cell and not y in seen:
				return y
		return null
	for y in list:
		if y.cell > x.last_cell and not y in seen:
			return y
	return null


## 给口子上状态。同一种只留更长的，不叠时间（第 9 节）。
func mouth(x: T.Unit, kind: String, ticks: int, u: T.Unit, keep: bool = false) -> void:
	var until := t + ticks
	if kind == "糊":
		if T.has_tag(x.tags, "滑") or x.lid_until:          # 口沿磨滑了的糊不上
			miss(u, "现在减速不了它")
			return
		if not x.goo_until and t - x.ungoo_at < goo_rest:
			_goo_spill(x, u, ticks)                    # 刚掉下来糊不上：这一团当场落回去
			miss(u, "刚恢复，减不了速")
			return
		if x.goo_until:
			if _goo_more(x, ticks, u, keep):
				return
			until = x.goo_until
		else:
			_goo_spill(x, u, ticks - goo_cap)          # 一团至多 goo_cap 拍，多的当场落回去
			ticks = mini(ticks, goo_cap)
			until = t + ticks
			x.goo_until = until
			x.goo_from = t
			x.rerate(rate_cap)
			x.goo_w = _goo_weight(ticks, u)
			x.goo_src = u.ref
			x.goo_keeper = u if keep else null        # keep：到点那团落回糊它的那件开口底下
	elif kind == "盖":
		if t - x.unlid_at <= relid_ticks:                 # 揭盖后 20 拍内盖不上
			miss(u, "刚解封，封不住")
			return
		if until <= x.lid_until:
			miss(u, "已经封住了")
			return
		x.lid_until = until
		x.rerate(rate_cap)
	else:
		if until <= x.open_until:
			miss(u, "已经加速了")
			return
		x.open_until = until
		x.rerate(rate_cap)
	next_due = mini(next_due, until)
	var i := note("口", u, x.ref, ticks, {"how": kind, "until": until}) if log_on else -1
	note_water(x)
	if kind == "糊":
		out.append(T.Ev.new(T.E_GOO, x.side, ticks, x, -1, i, u.side))
	elif kind == "盖":
		out.append(T.Ev.new(T.E_LID, x.side, ticks, x, -1, i, u.side))


func _goo_weight(ticks: int, u: T.Unit) -> int:
	return T.fdiv(goo_w_per_sec * ticks * int(tier_pct[u.c.tier]), 100 * tps)


## 糊不上去的秒数当场变成软块，落回糊它的那件开口底下；糊的是带「招」的，落在被糊那件自己这边。
func _goo_spill(x: T.Unit, u: T.Unit, ticks: int) -> void:
	var n := T.fdiv(goo_spill * ticks * int(tier_pct[u.c.tier]), 100 * tps)
	if n <= 0:
		return
	var owner := x if T.has_tag(x.tags, "招") else u
	_drop_goo(owner, owner.ref, n)


## 糊上加糊（第 9 节）：接着加时间，一团糊从糊上那拍起至多 goo_cap 拍；加不下的秒数当场落回去。
## 一点也加不上时返回 true（已经记过账，不再记「口」）。
func _goo_more(x: T.Unit, ticks: int, u: T.Unit, keep: bool) -> bool:
	var add := mini(ticks, maxi(0, x.goo_from + goo_cap - x.goo_until))
	_goo_spill(x, u, ticks - add)
	if add <= 0:
		note("口", u, x.ref, 0, {"how": "糊", "until": x.goo_until})
		return true
	x.goo_until += add
	x.rerate(rate_cap)
	x.goo_w += _goo_weight(add, u)
	x.goo_src = u.ref
	x.goo_keeper = u if keep else null
	return false


## 状态没了。减速正常结束默认什么也不掉；写了 keep 的，那团软块落到施加减速那件的开口底下（统筹 12-27）。
func unmouth(x: T.Unit, kind: String, how: String, u: T.Unit = null) -> void:
	if chain == 0:
		begin_system()
	var i := -1
	if log_on:
		i = add_ev("揭", u.ref if u else "板", cause, x.ref, 0, chain, layer, null, {"how": how, "was": kind})
	if kind == "盖":
		x.lid_until = 0
		x.rerate(rate_cap)
		x.unlid_at = t
		out.append(T.Ev.new(T.E_UNLID, x.side, 0, x, -1, i))
	elif kind == "敞":
		x.open_until = 0
		x.rerate(rate_cap)
	else:
		x.goo_until = 0
		x.rerate(rate_cap)
		if how == "到点":
			x.ungoo_at = t
		var n := x.goo_w
		x.goo_w = 0
		var keeper := x.goo_keeper
		x.goo_keeper = null
		if keeper != null and how == "到点" and n > 0:   # 只有写了 keep 的，减速结束时在施加的那一方放一团（统筹 12-27）
			note_water(x)
			_drop_goo(keeper, keeper.ref, n)
			return
	note_water(x)


func _drop_goo(at: T.Unit, src: String, n: int) -> void:
	var ps := parts(n, at.segs)
	for j in range(0, ps.size(), 2):
		if ps[j + 1]:
			var p := T.pile_id(at.side, ps[j], T.SF)
			board.add(p, ps[j + 1])
			if log_on:
				log_board("落", src, T.pile_ref(p), ps[j + 1], {"how": "糊掉下来"})


func begin_system() -> void:
	chain_id += 1
	chain = chain_id
	layer = 1
	cause = -1
	out = []


# ================= 挑物品 =================

static func _alive(u: T.Unit) -> bool:
	return u.c.cap > 0 and not u.done


## 马上要触发的：照现在的速度剩下时间最短的（第三轮审查 22）；平手取靠外。盖住、接不了雨的排最后，彼此比剩多少。
func _by_full(pool_in: Array) -> Array:
	var best: T.Unit = null
	for u in pool_in:
		if not _alive(u) or u.water >= u.c.cap:
			continue
		if best == null or _not_later(u, best):
			best = u
	return [] if best == null else [best]


## a 剩下的时间不比 b 长（交叉相乘，不用小数）。
func _not_later(a: T.Unit, b: T.Unit) -> bool:
	var ra: int = a.c.cells * a.rate(rate_cap)
	var rb: int = b.c.cells * b.rate(rate_cap)
	var la: int = a.c.cap - a.water
	var lb: int = b.c.cap - b.water
	if ra == 0 or rb == 0:
		return la <= lb if ra == rb else rb == 0
	return la * rb <= lb * ra


static func _by_secs(pool_in: Array, count: int, slow: bool) -> Array:
	var pool: Array = []
	for u in pool_in:
		if _alive(u):
			pool.append(u)
	pool.sort_custom(func(a: T.Unit, b: T.Unit) -> bool:
		var ka := -a.c.base_ticks if slow else a.c.base_ticks
		var kb := -b.c.base_ticks if slow else b.c.base_ticks
		if ka != kb:
			return ka < kb
		return a.cell > b.cell)
	return pool.slice(0, count)


static func _lured(list: Array, count: int) -> Array:
	var res: Array = []
	for k in range(list.size() - 1, -1, -1):
		var u: T.Unit = list[k]
		if T.has_tag(u.tags, "招") and _alive(u):
			res.append(u)
			if res.size() >= count:
				break
	return res


func items_of(u: T.Unit, name: String) -> Array:
	var mine: Array = units[u.side]
	var theirs: Array = units[1 - u.side]
	if name.begins_with("opp_"):                # 小声的：对面挑最快、最满、最靠外的时跳过
		theirs = theirs.filter(func(x: T.Unit) -> bool: return not x.quiet)
	match name:
		"self":
			return [u]
		"out":
			return ([u.nb_out] if u.nb_out else []) + u.nb_out_x
		"in":
			return ([u.nb_in] if u.nb_in else []) + u.nb_in_x
		"sides":
			var res: Array = []
			if u.nb_in:
				res.append(u.nb_in)
			if u.nb_out:
				res.append(u.nb_out)
			return res + u.nb_in_x + u.nb_out_x
		"outs", "ins", "outs3":
			var res: Array = []
			for x in mine:
				if name == "ins":
					if x.cell < u.cell:
						res.append(x)
				elif x.cell > u.cell and (name == "outs" or _alive(x)):
					res.append(x)
			return res.slice(0, 3) if name == "outs3" else res
		"fullest", "slowest":
			var others: Array = []
			for x in mine:
				if x != u:
					others.append(x)
			return _by_full(others) if name == "fullest" else _by_secs(others, 1, true)
		"front", "opp_full", "opp_outer":
			return _opp_one(u, name, theirs)
	if name.begins_with("opp_fast"):
		return _opp_fast(theirs, name.substr(8).to_int())
	if name == "actor":                         # 只有糊盖敞认得，别的动作挑不到
		return []
	push_error("不认识的物品目标：%s" % name)
	return []


## 对面的一件：带「招」的先挨（第 11 节）。
func _opp_one(u: T.Unit, name: String, theirs: Array) -> Array:
	var lure := _lured(theirs, 1)
	if lure:
		return lure
	match name:
		"front":
			return [u.front] if u.front else []
		"opp_full":
			return _by_full(theirs)
	return theirs.slice(theirs.size() - 1) if theirs else []


static func _opp_fast(theirs: Array, count: int) -> Array:
	var lure := _lured(theirs, count)
	var res: Array = lure.duplicate()
	for x in _by_secs(theirs, count + lure.size(), false):
		if not x in lure:
			res.append(x)
	return res.slice(0, count)


# ================= 挑块堆 =================

## 按描述挑一堆，返回块堆编号或 -1。spec 是 "ev" 或 {side, seg, shape, pick}。
func pick_pile(u: T.Unit, spec: Variant, ev: T.Ev, only_loose: bool) -> int:
	if spec is String:
		return ev.pile if ev else -1
	var own: bool = spec.get("side", "opp") == "own"
	var side := u.side if own else 1 - u.side
	var seg_name: String = spec.get("seg", "any")
	var segs: PackedInt32Array = u.segs if seg_name == "here" else PackedInt32Array(SEG_SETS[seg_name])
	var shape: String = spec.get("shape", "any")
	var shapes: Array[int] = T.SOLID
	if shape != "any":
		shapes = [T.SHAPE_NAMES.find(shape)] as Array[int]
	return board.heaviest(side, segs, shapes, spec.get("pick", "") == "light", only_loose)


# ================= 触发和条件 =================

func hits(test: int, u: T.Unit, e: T.Ev) -> bool:
	if e.kind == T.E_FALL and e.unit.mute and test >= T.T_NB_IN and test <= T.T_FRONT:
		return false                            # 不惊动邻居和正对面
	match test:
		T.T_ALL:
			return true
		T.T_SELF:
			return e.unit == u
		T.T_NB_IN:
			return u.is_in(e.unit)
		T.T_NB_OUT:
			return u.is_out(e.unit)
		T.T_NB_SIDE:
			return u.is_in(e.unit) or u.is_out(e.unit)
		T.T_FRONT:
			return e.unit != null and e.unit == u.front
		T.T_OWN:
			return e.side == u.side
		T.T_OPP:
			return e.side != u.side
		T.T_LOW:
			return e.n == (1 if u.side == 0 else -1)
		T.T_HIGH:
			return e.n == (-1 if u.side == 0 else 1)
		T.T_FLAT:
			return e.n == 0
		T.T_SEG:
			if e.side != u.side:
				return false
			for s in e.segs:
				if s in u.segs:
					return true
			return false
	return false


func cond_ok(code: int, u: T.Unit, e: T.Ev) -> bool:
	match code:
		0:
			return posture_of(u.side) > 0
		1:
			return posture_of(u.side) < 0
		2:
			return posture == 0
		3:
			return posture_of(u.side) <= 0
		4:
			return u.out_empty
		5:
			return u.inner == null and u.stash == 0
		6:
			return u.stash > 0
		7:
			return u.dumped > 0
		8:
			return rise * 2 >= rise_n
		9:
			return rise == 0
		10:
			return e != null and e.pile >= 0 and e.pile / 12 != u.side
		11:
			return e != null and e.pile >= 0 and e.pile / 12 == u.side
		12:
			return e != null and e.pile >= 0 and e.pile % 4 == T.RD
		13:
			return u.segs[u.segs.size() - 1] == 2
		14:
			return board.pressure(1 - u.side) > board.pressure(u.side)   # 看实时压力
		15:
			return u.front != null and (u.front.goo_until != 0 or u.front.lid_until != 0)
		16:
			var p := board.heaviest(u.side, PackedInt32Array([0, 1, 2]), T.SOLID, false, false)
			return p >= 0 and board.w[p] * 2 >= line
		17:
			return u.front != null and u.front.c.cap > 0 and u.front.water * 2 < u.front.c.cap
		18:
			return touching == u.side and called > 0
		19:
			return touching == 1 - u.side and called > 0
		20:
			return u.inner != null
		21:
			return u.c.cap > 0 and u.water >= u.c.cap
		22:
			return u.front == null
	return false
