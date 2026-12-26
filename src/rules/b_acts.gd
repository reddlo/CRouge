## 动作：一件物品的「底」能做的事（细则第 12.2 节）。由通用解释器执行，不为任何物品写专门代码。
## 每个动作的参数一样：u 做动作的物品，act 编好的动作，ev 引起它的事（没有是 null），pct 力道。
extends "res://src/rules/b_water.gd"

const SEG_MODE := {"near": [0], "mid": [1], "tip": [2], "spread": [0, 1, 2]}
var ALL_SEGS := PackedInt32Array([0, 1, 2])


## 照做要用到，主循环里实现。
func do_full_of(_u: T.Unit, _c: T.Compiled, _pct: int, _copied: bool) -> bool:
	return false


func per_value(u: T.Unit, act: Dictionary, ev: T.Ev) -> int:
	var name: String = act["per"]
	var value := 0
	match name:
		"event":
			value = ev.n if ev else 0
		"cups":
			value = T.fdiv(ev.n, 10) if ev else 0
		"pile_here":
			value = -LONG
			for seg in u.segs:
				value = maxi(value, board.w[T.pile_id(u.side, seg, T.SQ)])
		"stash":
			value = u.stash
		"gaps":                                        # 己方架上空着几格
			value = gaps[u.side]
		"inners":                                      # 己方几件肚里套着物品
			for x in units[u.side]:
				if x.inner != null:
					value += 1
		"flips":                                       # 这一场姿态变过几回（开场那次不算）
			value = flips
		"rings":                                       # 自己响过几次，这一次也算
			value = u.rings
		"tower":                                       # 己方最重一堆有多重
			var p := board.heaviest(u.side, ALL_SEGS, T.SOLID, false, false)
			value = board.w[p] if p >= 0 else 0
		_:
			value = int(u.ctx.get(name, 0))
	if act.has("per_max"):
		value = mini(value, int(act["per_max"]))
	return value


func amount(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> int:
	var n: int = act["n"]
	if act.has("per"):
		var value := per_value(u, act, ev)
		if act.has("k10"):
			n += T.fdiv(int(act["k10"]) * value, 10)
		elif act.has("top"):
			n += mini(int(act["top"]), T.fdiv(value * int(act["take_pct"]), 100))
		else:
			n = mini(n, T.fdiv(value * int(act["take_pct"]), 100))
	return n if pct == 100 else T.fdiv(n * pct, 100)


func run_act(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	match int(act["_op"]):
		0: act_fall(u, act, ev, pct)
		1: act_grow(u, act, ev, pct)
		2: act_gas(u, act, ev, pct)
		3: act_knock(u, act, ev, pct)
		4: act_push(u, act, ev, pct)
		5: act_turn(u, act, ev, pct)
		6: act_nail(u, act, ev, pct)
		7: act_crack(u, act, ev, pct)
		8: act_gather(u, act, ev, pct)
		9: act_swap(u, act, ev, pct)
		10: act_prick(u, act, ev, pct)
		11: act_rollall(u, act)
		12: act_stash(u, act, ev, pct)
		13: act_swallow(u, act, ev, pct)
		14: act_dump(u, act)
		15: act_again(u, act, ev, pct)
		16: act_boost(u, act, ev, pct, 0)
		17: act_boost(u, act, ev, pct, 1)
		18: act_boost(u, act, ev, pct, 2)
		19: act_tag(u, act)
		20: nested(u, act, ev, pct)
		21: act_pour(u, act, ev, pct)
		22: act_drain(u, act, ev, pct)
		23: act_mouth(u, act, ev, pct, "糊")
		24: act_mouth(u, act, ev, pct, "盖")
		25: act_mouth(u, act, ev, pct, "敞")
		26: act_wipe(u, act)
		27: cut(1 - u.side, int(act["n"]), u)
		28: rush(1 - u.side if act.get("side", "") == "opp" else u.side, int(act["n"]), u)
		29: act_arm(u, act, ev, pct, true)
		30: act_arm(u, act, ev, pct, false)
		31: tide(int(act["n"]), u)
		32: act_roll_out(u, act, ev, pct)
		33: act_roll_clock(u, act)
		34: act_mark(u, act, "stack_on", "sides", "往高处摞")
		35: act_mark(u, act, "mortar", "out", "抹灰")
		36: act_fish(u, act, ev, pct)
		37: act_trait(u, act)
		38: act_gas_drift(u, act, ev, pct)
		39: nested(u, act, ev, pct)
		40: act_deepen(u, act)
		41: act_prop(u, act)
		42: act_seat(u, act)
		43: act_pin(u, act)
		44: act_fall_as(u, act, ev, pct)
		45: act_weaken(u, act)
		46: act_carry(u, act, ev, pct)
		47: act_hand(u, act, ev, pct)
		48: act_puff(u, act)
		49: act_lend(u, act, ev, pct)
		50: nested(u, act, ev, pct)


# ---------- 落块 ----------

## 己方方圆软里最重一堆所在的段（平手靠外）；板上空着返回 -1。
func tower_seg(side: int) -> int:
	var p := board.heaviest(side, ALL_SEGS, T.SOLID, false, false)
	return -1 if p < 0 else (p % 12) / 4


## 借座：下一块从别人的开口落，用一次就没。没借过返回空的。
static func take_seat(u: T.Unit) -> PackedInt32Array:
	var seat := u.seat
	u.seat = PackedInt32Array()
	return seat


func land_segs(u: T.Unit, act: Dictionary) -> PackedInt32Array:
	var seat := take_seat(u)
	if not seat.is_empty():
		return seat
	var mode: String = act.get("seg", "")
	if mode == "ends":                                  # 两头各一半，余数给近段
		return PackedInt32Array([0, 2])
	if mode == "tower" or (u.tower and (mode == "" or mode == "here")):
		var top := tower_seg(u.side)
		return PackedInt32Array([top]) if top >= 0 else u.segs
	if mode == "":
		mode = "here"
	var segs: PackedInt32Array = PackedInt32Array(SEG_MODE[mode]) if SEG_MODE.has(mode) else u.segs
	if act.get("slip", 0) and posture_of(u.side) > 0:      # 低着时落在外一段
		var moved := PackedInt32Array()
		for s in segs:
			moved.append(mini(2, s + 1))
		segs = moved
	return segs


func act_fall(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var n := amount(u, act, ev, pct)
	if not borrowed and u.fresh:                # 加值一下只吃一回，给第一个落块动作（第 4 节）
		n += u.flat_all + u.flat_next
		u.flat_next = 0
		u.fresh = false
	var weight := T.fdiv(n * (100 + u.pct) * u.belly * u.plank, 1000000)
	var shape: int = act.get("shape", T.SQ)
	land(u, shape, weight, land_segs(u, act))
	if not borrowed and weight > 0:
		u.has_fall = true
		u.fall_shape = shape
		u.fall_w = weight


## 往引起这件事的那一堆上再加一层，形状跟着那一堆。
func act_grow(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	if ev == null or ev.pile < 0 or board.w[ev.pile] <= 0:
		miss(u, "扑空")
		return
	put(u, ev.pile / 12, (ev.pile % 12) / 4, ev.pile % 4, amount(u, act, ev, pct))


func act_gas(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var n := amount(u, act, ev, pct)
	var side := u.side if act.get("side", "") == "own" else 1 - u.side
	var seg: String = act.get("seg", "heavy")
	var segs: PackedInt32Array
	if seg == "heavy":
		var p := pick_pile(u, {"side": act.get("side", "opp")}, null, false)
		if p < 0:
			miss(u, "扑空")
			return
		segs = PackedInt32Array([(p % 12) / 4])
	else:
		segs = PackedInt32Array(SEG_MODE[seg]) if SEG_MODE.has(seg) else u.segs
	var ps := parts(n, segs)
	for j in range(0, ps.size(), 2):
		put(u, side, ps[j], T.GS, ps[j + 1])


# ---------- 动已经落下的块 ----------

func act_knock(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := pick_pile(u, act["pile"], ev, false)
	if p < 0:
		miss(u, "扑空")
		return
	sink(p, amount(u, act, ev, pct), "敲", u)


func act_push(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0:
		miss(u, "扑空")
		return
	var side := p / 12
	var seg := (p % 12) / 4
	var n := mini(amount(u, act, ev, pct), board.loose(p))
	if n <= 0:
		miss(u, "推不动")
		return
	if act.get("dir", "in") == "in":
		if seg > 0:
			move(p, p - 4, n, "推", u)
		elif act.get("over", 0):
			move(p, T.pile_id(1 - side, 0, p % 4), n, "推", u)
		else:
			miss(u, "顶着垫子")
	elif seg < 2:
		move(p, p + 4, n, "推", u)
	else:
		sink(p, n, "推", u)


func act_turn(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0 or p % 4 == int(act["to"]):
		if not act.get("quiet", 0):                  # 顺带的小动作没成，不上屏
			miss(u, "扑空")
		return
	turn_pile(p, act["to"], mini(amount(u, act, ev, pct), board.loose(p)), u)


func act_nail(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0:
		miss(u, "扑空")
		return
	nail_pile(p, mini(amount(u, act, ev, pct), board.loose(p)), u)


## 裂开：一半往里、一半往外，单数那一份往里。
func act_crack(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0:
		miss(u, "扑空")
		return
	var side := p / 12
	var seg := (p % 12) / 4
	var n := mini(amount(u, act, ev, pct), board.loose(p))
	var inner_n := (n + 1) / 2
	var outer_n := n / 2
	move(p, p - 4 if seg else T.pile_id(1 - side, 0, p % 4), inner_n, "裂", u)
	if not outer_n:
		return
	if seg < 2:
		move(p, p + 4, outer_n, "裂", u)
	else:
		sink(p, outer_n, "裂", u)


## 把同一形状、散在别段的块归到最重的那一堆，先搬靠里的。
func act_gather(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var spec := {"side": "own"}
	spec.merge(act.get("pile", {}), true)
	var p := pick_pile(u, spec, ev, false)
	if p < 0:
		miss(u, "扑空")
		return
	var side := p / 12
	var seg := (p % 12) / 4
	var left := amount(u, act, ev, pct)
	var moved := false
	for other in 3:
		var q := T.pile_id(side, other, p % 4)
		var n := mini(left, board.loose(q)) if other != seg else 0
		if n > 0:
			move(q, p, n, "并", u)
			left -= n
			moved = true
	if not moved:
		miss(u, "没得并")


## 两家同一段最重的各一堆，各搬至多 n 到对面。对面那段空着就扑空。
func act_swap(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var top := amount(u, act, ev, pct)
	for k in range(u.segs.size() - 1, -1, -1):
		var segs := PackedInt32Array([u.segs[k]])
		var theirs := board.heaviest(1 - u.side, segs, T.SOLID, false, true)
		if theirs < 0:
			continue
		var ours := board.heaviest(u.side, segs, T.SOLID, false, true)
		var n_theirs := mini(top, board.loose(theirs))
		var n_ours := mini(top, board.loose(ours)) if ours >= 0 else 0
		var shift_to := 12 if u.side == 1 else -12
		move(theirs, theirs + shift_to, n_theirs, "换", u)
		if n_ours:
			move(ours, ours - shift_to, n_ours, "换", u)
		return
	miss(u, "扑空")


## 戳气：把指定那一边的气全戳破，或至多 n。
func act_prick(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var side := u.side if act.get("side", "own") == "own" else 1 - u.side
	var all_gas: bool = act["n"] == 0
	var left := 0 if all_gas else amount(u, act, ev, pct)
	var total := 0
	for seg in 3:
		var have := board.w[T.pile_id(side, seg, T.GS)]
		var n := have if all_gas else mini(have, left - total)
		if n > 0:
			total += prick(side, seg, n, u)
	if not total:
		miss(u, "没气")


## 震一下：指定那一边的圆块马上往低处滚一段。板子平着就没用。
func act_rollall(u: T.Unit, act: Dictionary) -> void:
	var side := u.side if act.get("side", "opp") == "own" else 1 - u.side
	if not posture:
		miss(u, "板平着")
		return
	roll(PackedInt32Array([side]), u)


# ---------- 肚子 ----------

func act_stash(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	if u.inner:
		miss(u, "肚里占着")
		return
	var n := amount(u, act, ev, pct)
	u.stash += n
	if log_on:
		note("攒", u, u.ref, n, {"total": u.stash})
	stashed(u, n, u)


## 吞进肚子：从板上拿走，暂时不算分量。肚里最多装 times 口。
func act_swallow(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	if u.inner:
		miss(u, "肚里占着")
		return
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0:
		miss(u, "扑空")
		return
	var bite := amount(u, act, ev, pct)
	var n := mini(mini(bite, board.loose(p)), bite * int(act.get("times", 1)) - u.stash)
	if n <= 0:
		miss(u, "装不下")
		return
	swallow_pile(p, n, u)


func act_dump(u: T.Unit, act: Dictionary) -> void:
	var who := items_of(u, act.get("who", "self"))
	if who.is_empty():
		miss(u, "扑空")
		return
	for x in who:
		var xu: T.Unit = x
		if xu.stash <= 0:
			miss(xu, "肚里空的")
			continue
		var n := xu.stash
		xu.stash = 0
		xu.dumped += 1
		note("倒", xu, xu.ref, n)
		var shape: int = act.get("shape", T.SQ)
		var segs := land_segs(xu, act)
		land(xu, shape, n, segs)
		out.append(T.Ev.new(T.E_DUMP, xu.side, n, xu, T.pile_id(xu.side, segs[0], shape), -1, u.side))


# ---------- 动别的物品 ----------

func act_again(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var who := items_of(u, act.get("who", "out"))
	if who.is_empty():
		miss(u, "扑空")
		return
	var top := amount(u, act, ev, pct)
	for x in who:
		var xu: T.Unit = x
		if not xu.has_fall:
			miss(u, "它还没落过")
			continue
		var seat := take_seat(xu)
		land(xu, xu.fall_shape, mini(top, xu.fall_w), xu.segs if seat.is_empty() else seat)


## field：0 下一块，1 每一块，2 加快（按格分，第 9 节）
func act_boost(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int, field: int) -> void:
	var who := items_of(u, act.get("who", "self"))
	if who.is_empty():
		miss(u, "扑空")
		return
	var full := amount(u, act, ev, pct)
	for x in who:
		var xu: T.Unit = x
		var n := maxi(1, T.fdiv(full, xu.c.cells)) if field == 2 else full
		if field == 0:
			xu.flat_next += n
			note("加", u, xu.ref, n, {"how": "下一块"})
		elif field == 1:
			xu.flat_all += n
			note("加", u, xu.ref, n, {"how": "每一块"})
		else:
			xu.speed += n
			note("加", u, xu.ref, n, {"how": "加快"})
			note_water(xu)


func act_tag(u: T.Unit, act: Dictionary) -> void:
	var who := items_of(u, act.get("who", "sides"))
	if who.is_empty():
		miss(u, "扑空")
		return
	for x in who:
		var xu: T.Unit = x
		xu.tags |= T.tag_bits(act["tag"])
		note("加", u, xu.ref, 0, {"how": "标签", "tag": act["tag"]})


## 照做：把那件接满时做的事，由自己在自己的位置做一遍。用自己的料：按自己的档次重算，按肚量比打折。
func act_copy(u: T.Unit, act: Dictionary, pct: int) -> void:
	var who := items_of(u, act.get("who", "in"))
	if who.is_empty():
		miss(u, "扑空")
		return
	for x in who:
		var xu: T.Unit = x
		if not xu.c.cap:
			miss(u, "照做不了")
			continue
		var power := mini(int(act["n"]), 100 * u.c.cap / xu.c.cap)
		var was := borrowed
		borrowed = true
		do_full_of(u, catalog.recompile(xu.c, u.c.tier), T.fdiv(power * pct, 100), true)
		borrowed = was


# ---------- 动水 ----------

func act_pour(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var who := items_of(u, act.get("who", "out"))
	if who.is_empty():
		miss(u, "没人接")
		return
	var n := 0
	if act.get("use", "") == "own":            # 把自己攒的雨全倒出去
		n = u.water
		u.water = 0
		note_water(u)
		if n <= 0:
			miss(u, "肚里空的")
			return
	else:
		n = amount(u, act, ev, pct)
	for x in who:
		pour(u, x, n)


## 从对面一件里抽水，再灌给自己这边的某一件。
func act_drain(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var src: T.Unit = null
	for x in items_of(u, act.get("from", "front")):
		if x.water > 0:
			src = x
			break
	if src == null:
		miss(u, "抽不着")
		return
	var n := mini(amount(u, act, ev, pct), src.water)
	src.water -= n
	note("抽", u, src.ref, n)
	note_water(src)
	var dst := items_of(u, act.get("who", "out"))
	if not dst.is_empty():
		pour(u, dst[0], n)


func act_mouth(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int, kind: String) -> void:
	var who: Array
	if act.get("who", "") == "actor":                  # 动了我的块的那件（hit_own 引出来的）
		if ev == null or ev.unit == null or ev.unit.side == u.side:
			miss(u, "扑空")
			return
		who = [ev.unit]
	else:
		who = items_of(u, act.get("who", "out"))
	if who.is_empty():
		var wname: String = act.get("who", "")
		miss(u, "对面空着" if wname.begins_with("front") or wname.begins_with("opp") else "扑空")
		return
	var n := amount(u, act, ev, pct)
	for x in who:
		var xu: T.Unit = x
		mouth(xu, kind, maxi(1, T.fdiv(n, xu.c.cells)) if kind == "敞" else n, u, bool(act.get("keep", 0)))   # 敞开按格分（第 9 节）


func act_wipe(u: T.Unit, act: Dictionary) -> void:
	var any := false
	for x in items_of(u, act.get("who", "sides")):
		if x.goo_until:
			unmouth(x, "糊", "抹", u)
			any = true
	if not any and not act.get("quiet", 0):
		miss(u, "没糊着")


func act_arm(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int, up: bool) -> void:
	var side := u.side if up else 1 - u.side
	var name: String = act.get("seg", "tip")
	var segs := PackedInt32Array()
	if name == "here":
		segs = u.segs
	elif name == "heavy":
		var p := pick_pile(u, {"side": "own" if side == u.side else "opp"}, null, false)
		if p >= 0:
			segs = PackedInt32Array([(p % 12) / 4])
	else:
		segs = PackedInt32Array(SEG_MODE[name])
	if segs.is_empty():
		miss(u, "扑空")
		return
	for seg in segs:
		lever(side, seg, amount(u, act, ev, pct), int(act["ticks"]), up, u)


# ---------- 板和标记（物品一） ----------

## 己方圆块往外挪一段（梢段不动）；side=opp 时对面的往里挪一段（近段不动，不过垫子）。合计至多 N。
func act_roll_out(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var left := amount(u, act, ev, pct)
	var opp: bool = act.get("side", "") == "opp"
	var side := 1 - u.side if opp else u.side
	var steps: Array = [[1, 0], [2, 1]] if opp else [[1, 2], [0, 1]]
	var moved := false
	for st in steps:
		var src := T.pile_id(side, st[0], T.RD)
		var n := mini(left, board.loose(src))
		if n > 0:
			move(src, T.pile_id(side, st[1], T.RD), n, "推", u)
			left -= n
			moved = true
	if not moved:
		miss(u, "没球")


## 拨圆块的滚动计时：reset 清零，ripe 到点（下一拍就滚）。
func act_roll_clock(u: T.Unit, act: Dictionary) -> void:
	if not posture:
		miss(u, "板平着")
		return
	tilt_run = roll_ticks if act.get("set", "") == "ripe" else 0
	note("加", u, "板", tilt_run, {"how": "滚的计时"})


## 给物品记一笔：stack_on 以后落块摞到最重那堆；mortar 以后落的块全钉住。
func act_mark(u: T.Unit, act: Dictionary, kind: String, default_who: String, how: String) -> void:
	var who := items_of(u, act.get("who", default_who))
	if who.is_empty():
		miss(u, "扑空")
		return
	for x in who:
		var xu: T.Unit = x
		if kind == "stack_on":
			xu.tower = true
		else:
			xu.nailed = true
		note("加", u, xu.ref, 0, {"how": how})


# ---------- 物品二 ----------

## 照做、抖、催引出来的动作里，再遇到这三样一律不做，写「到头：套娃」。
func nested(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	if nest:
		add_ev("到头", u.ref, cause, "", 0, chain, layer, null, {"why": "套娃"})
		return
	nest += 1
	match str(act["a"]):
		"copy":
			act_copy(u, act, pct)
		"hurry":
			act_hurry(u, act)
		"shake":
			act_shake(u, act, ev, pct)
	nest -= 1


## 套着的那件出多少力（第 17 节）。
func inner_power(u: T.Unit) -> int:
	var base := 100 if T.has_tag(u.tags, "容") else nested_pct
	return mini(nested_max, base * u.c.secs / u.inner.secs)


## 抖：肚里套着东西的，让套着的那件现在做一遍接满时的动作，力道取写明的和平时套娃力道的小的。
func act_shake(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var did := false
	for x in items_of(u, act.get("who", "self")):
		var xu: T.Unit = x
		if xu.inner != null:
			var power := mini(amount(u, act, ev, 100), inner_power(xu))
			var was := borrowed
			borrowed = true
			did = do_full_of(xu, xu.inner, T.fdiv(power * pct, 100), false) or did
			borrowed = was
	if not did:
		miss(u, "肚里没东西")


# ---------- 物品三 ----------

## 捎：己方某堆没钉的至多 N，原形状直接搬到自己开口最外那段，隔几段都一下到。不算落块。
func act_carry(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var spec: Variant = act.get("pile", {})
	if spec is Dictionary:
		spec = spec.duplicate()
		spec["side"] = "own"
	var p := pick_pile(u, spec, ev, true)
	var dst := u.segs[u.segs.size() - 1]
	if p < 0 or p / 12 != u.side or (p % 12) / 4 == dst:
		miss(u, "扑空")
		return
	var n := mini(amount(u, act, ev, pct), board.loose(p))
	if n <= 0:
		miss(u, "扑空")
		return
	move(p, T.pile_id(u.side, dst, p % 4), n, "推", u)


## 递：肚里攒的至多 N 递进别人肚里；写 pull 就从别人肚里收过来。肚里套着东西的一方收不了。
func act_hand(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var who := items_of(u, act.get("who", "out"))
	if who.is_empty():
		miss(u, "没人接")
		return
	var top := amount(u, act, ev, pct)
	var moved := 0
	var pull: bool = act.get("pull", 0)
	for x in who:
		var src: T.Unit = x if pull else u
		var dst: T.Unit = u if pull else x
		if dst.inner != null:
			miss(u, "肚里占着")
			continue
		var n := mini(src.stash, top)
		if n <= 0:
			continue
		src.stash -= n
		dst.stash += n
		moved += n
		note("攒", u, dst.ref, n, {"total": dst.stash, "how": "递", "left": src.stash})
		stashed(dst, n, u)
	if not moved:
		miss(u, "肚里空的")


## 吐气：肚里攒的全吐成气，顶在对面那段板底。算倒过。
func act_puff(u: T.Unit, act: Dictionary) -> void:
	if u.stash <= 0:
		miss(u, "肚里空的")
		return
	var n := u.stash
	u.stash = 0
	note("倒", u, u.ref, n, {"how": "吐气"})
	var mode: String = act.get("seg", "heavy")
	var segs: PackedInt32Array = u.segs
	if mode == "heavy":
		var p := pick_pile(u, {"side": "opp"}, null, false)
		if p >= 0:
			segs = PackedInt32Array([(p % 12) / 4])
	elif SEG_MODE.has(mode):
		segs = PackedInt32Array(SEG_MODE[mode])
	var ps := parts(n, segs)
	for j in range(0, ps.size(), 2):
		put(u, 1 - u.side, ps[j], T.GS, ps[j + 1])
	u.dumped += 1
	out.append(T.Ev.new(T.E_DUMP, u.side, n, u, -1, -1, u.side))


## 放债：先往对面近段落一块方（不算落块），再往自己肚里攒 N。
func act_lend(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	if u.inner != null:
		miss(u, "肚里占着")
		return
	var n := amount(u, act, ev, pct)
	var give := T.fdiv(n * int(act.get("give", 50)), 100)
	if give > 0:
		put(u, 1 - u.side, 0, T.SQ, give)
	u.stash += n
	note("攒", u, u.ref, n, {"total": u.stash, "how": "放债"})
	stashed(u, n, u)


## 捞：从己方这一场掉进水里的总数里捞回至多 N，原数落在开口；定了 fish_any 的不够再捞对面的。
func act_fish(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var want := amount(u, act, ev, pct)
	var own := mini(want, drowned[u.side])
	drowned[u.side] -= own
	var other := 0
	if fish_any[u.side] and own < want:
		other = mini(want - own, drowned[1 - u.side])
		drowned[1 - u.side] -= other
	if own + other <= 0:
		miss(u, "水里没有")
		return
	note("加", u, u.ref, own + other, {"how": "捞"})
	land(u, act.get("shape", T.SQ), own + other, land_segs(u, act))


func act_trait(u: T.Unit, act: Dictionary) -> void:
	var k: String = act["k"]
	match k:
		"gas_keep":
			gas_keep[u.side] = true
		"fish_any":
			fish_any[u.side] = true
		"lid_rain":
			for x in units[u.side]:
				x.lid_rain = true
		"no_leak":
			u.no_leak = true
		"backflow":
			u.backflow = true
		"sieve":
			u.sieve = true
	note("加", u, u.ref, 0, {"how": "性子", "tag": k})


## 吹：板底的气往外挪一段，先中段再近段，合计至多 N。
func act_gas_drift(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var side := 1 - u.side if act.get("side", "opp") == "opp" else u.side
	var left := amount(u, act, ev, pct)
	var moved := false
	for seg in [1, 0]:
		var p := T.pile_id(side, seg, T.GS)
		var n := mini(left, board.w[p])
		if n > 0:
			move(p, p + 4, n, "吹", u)
			left -= n
			moved = true
	if not moved:
		miss(u, "没气")


## 催：它现在就响，肚里几成水出几成力（满的按 99），水清零，算响过一次。在当前链里做。
func act_hurry(u: T.Unit, act: Dictionary) -> void:
	var who := items_of(u, act.get("who", "out"))
	if who.is_empty():
		miss(u, "扑空")
		return
	for x in who:
		var xu: T.Unit = x
		var gap := (xu.c.base_ticks * 100 + rate_cap - 1) / rate_cap
		if not xu.c.cap or xu.lid_until or xu.done or xu.water <= 0 or xu.c.mode != T.MODE_RING:
			miss(u, "催不动")
			continue
		if t - xu.last_ring < gap:
			miss(u, "太快")
			continue
		var power := mini(99, 100 * xu.water / xu.c.cap)
		xu.water = 0
		xu.last_ring = t
		xu.rings += 1
		note_water(xu)
		do_full_of(xu, xu.c, power, false)


const DEEPEN_TOP := 5               # 数满几声，加深最多加到这么多


func act_deepen(u: T.Unit, act: Dictionary) -> void:
	var n: int = act["n"]
	var capped := false
	var sides: Array = [1 - u.side] if act.get("side", "") == "opp" else [0, 1]
	for s in sides:
		var want := need[s] + n
		if want > need[s]:
			need[s] = mini(DEEPEN_TOP, want)
		capped = capped or want > DEEPEN_TOP
	note("加", u, "垫子", n, {"how": "加深"})
	if capped:
		add_ev("到头", u.ref, cause, "", 0, chain, layer, null, {"why": "加到头"})


func act_prop(u: T.Unit, act: Dictionary) -> void:
	lift[1 - u.side] = maxi(lift[1 - u.side], int(act["n"]))
	note("加", u, "垫子", act["n"], {"how": "撑着"})


func act_seat(u: T.Unit, act: Dictionary) -> void:
	var who := items_of(u, act.get("who", "in"))
	if who.is_empty():
		miss(u, "扑空")
		return
	for x in who:
		x.seat = u.segs.duplicate()
		note("加", u, x.ref, 0, {"how": "借座"})


func act_pin(u: T.Unit, act: Dictionary) -> void:
	var side := u.side if act.get("side", "own") == "own" else 1 - u.side
	var mode: String = act.get("seg", "here")
	var segs: PackedInt32Array = PackedInt32Array(SEG_MODE[mode]) if SEG_MODE.has(mode) else u.segs
	for seg in segs:
		var k := side * 3 + seg
		pins[k] = maxi(pins[k], t + int(act["ticks"]))
		note("加", u, "%d/%d" % [side, seg + 1], act["ticks"], {"how": "按住"})


## 跟形落：自己开口那段己方最重一堆是什么形状就落什么，空着落方。
func act_fall_as(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := board.heaviest(u.side, u.segs, T.SOLID, false, false)
	var copy := act.duplicate()
	copy["shape"] = p % 4 if p >= 0 else T.SQ
	act_fall(u, copy, ev, pct)


func act_weaken(u: T.Unit, act: Dictionary) -> void:
	var who := items_of(u, act.get("who", "front"))
	if who.is_empty():
		miss(u, "对面空着")
		return
	for x in who:
		var xu: T.Unit = x
		var n := mini(int(act["n"]), 50 + xu.pct)
		if n <= 0:
			miss(u, "轻到头了")
			continue
		xu.pct -= n
		note("加", u, xu.ref, -n, {"how": "百分比"})


# ---------- 数数和水面 ----------

## 断声：把那一边正在数的往回拨。没在数就扑空。
func cut(side: int, ticks: int, u: T.Unit) -> void:
	if touching != side or streak <= 0:
		miss(u, "没在数")
		return
	streak = maxi(0, streak - ticks)
	called = mini(called, streak / side_ticks[side])
	note("断", u, str(side), ticks, {"left": streak})


func rush(side: int, ticks: int, u: T.Unit) -> void:
	if touching != side or streak <= 0:
		miss(u, "没在数")
		return
	streak += ticks
	note("抢", u, str(side), ticks, {"left": streak})


## 拨水面的钟（第 14 节）。全场合计有上下限。
func tide(ticks: int, u: T.Unit) -> void:
	var want := shift + ticks
	var old := shift
	shift = maxi(-ebb_max, mini(flow_max, want))
	note("潮", u, "水面", shift - old, {"shift": shift})
	if shift != want and log_on:
		add_ev("到头", u.ref, cause, "", 0, chain, layer, null, {"why": "拨到头"})
