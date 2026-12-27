## 动作：一件物品的「底」能做的事（细则第 12.2 节）。由通用解释器执行，不为任何物品写专门代码。
## 每个动作的参数一样：u 做动作的物品，act 编好的动作，ev 引起它的事（没有是 null），pct 力道。
extends "res://src/rules/b_water.gd"

const SEG_MODE := {"near": [0], "mid": [1], "tip": [2], "spread": [0, 1, 2]}
var ALL_SEGS := PackedInt32Array([0, 1, 2])


## 照做要用到，主循环里实现。
func do_full_of(_u: T.Unit, _c: T.Compiled, _pct: int, _copied: bool) -> bool:
	return false


## 物品二、三的动作在 b_parts.gd 里实现。
func run_part(_u: T.Unit, _act: Dictionary, _ev: T.Ev, _pct: int, _op: int) -> void:
	pass


## 板材「包袱皮」：开口在它那段、肚里空着（没套、没托付、没攒）的，落块百分比多这么多。
func empty_bonus(u: T.Unit) -> int:
	if u.inner != null or u.stash or u.quest:
		return 0
	var n := 0
	for p in planks[u.side]:
		if p.empty_belly_pct and p.segs[0] in u.segs:
			n += p.empty_belly_pct
	return n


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
		20: run_part(u, act, ev, pct, 20)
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
		_: run_part(u, act, ev, pct, int(act["_op"]))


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
	if mode == "inward":                                # 开口那段往里一段（近段就是近段）
		return PackedInt32Array([maxi(0, u.segs[0] - 1)])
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
	var own := not borrowed
	var n := amount(u, act, ev, pct)
	var weight := 0
	if own and u.fixed and u.fixed_w:           # 照旧：头一块多重以后都这么重
		weight = u.fixed_w
	else:
		if own and u.fresh:                     # 加值一下只吃一回，给第一个落块动作（第 4 节）
			n += u.flat_all + u.flat_next
			u.flat_next = 0
			u.fresh = false
		var pct_sum := maxi(-60, u.pct - u.fade * u.falls) if own and u.fade else u.pct
		pct_sum += empty_bonus(u)              # 包袱皮：那一段肚子空着的多几成
		weight = T.fdiv(n * (100 + pct_sum) * u.belly * u.plank, 1000000)
		if own and u.fixed and weight > 0:
			u.fixed_w = weight
	if own:
		u.falls += 1
	var shape: int = act.get("shape", T.SQ)
	if own and ringing == u:                    # 只管接满时自己的主效果
		if u.dry and u.rings <= u.dry:
			miss(u, "第一次不生效")
			return
		if u.owe_out or (u.owe and u.rings <= u.owe):
			u.owed += weight
			u.owe_shape = shape
			miss(u, "先记着，下次补上")
			return
		if u.owe and u.owed:
			weight += u.owed * (100 + u.owe_bonus) / 100
			u.owed = 0
	var segs := land_segs(u, act)
	if own and u.shape_heavy:                   # 并进落点那段最重的一堆
		var hp := board.heaviest(u.side, PackedInt32Array([segs[0]]), T.SOLID, false, false)
		if hp >= 0:
			shape = hp % 4
	land(u, shape, weight, segs)
	if own and weight > 0:
		u.has_fall = true
		u.fall_shape = shape
		u.fall_w = weight


## 往引起这件事的那一堆上再加一层，形状跟着那一堆。
func act_grow(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	if ev == null or ev.pile < 0 or board.w[ev.pile] <= 0:
		miss(u, "那一堆已经没了")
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
			miss(u, "那边没有块")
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
		miss(u, "没有能削的块")
		return
	sink(p, amount(u, act, ev, pct), "敲", u)


func act_push(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0:
		miss(u, "没有能推的块")
		return
	var side := p / 12
	var seg := (p % 12) / 4
	var n := mini(amount(u, act, ev, pct), board.loose(p))
	if n <= 0:
		miss(u, "块被固定，推不动")
		return
	if act.get("dir", "in") == "in":
		if seg > 0:
			move(p, p - 4, n, "推", u)
		elif act.get("over", 0):
			move(p, T.pile_id(1 - side, 0, p % 4), n, "推", u)
		else:
			miss(u, "推到中心，推不动了")
	elif seg < 2:
		move(p, p + 4, n, "推", u)
	else:
		sink(p, n, "推", u)


func act_turn(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0 or p % 4 == int(act["to"]):
		if not act.get("quiet", 0):                  # 顺带的小动作没成，不上屏
			miss(u, "没有能变的块")
		return
	turn_pile(p, act["to"], mini(amount(u, act, ev, pct), board.loose(p)), u)


func act_nail(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0:
		miss(u, "没有能固定的块")
		return
	nail_pile(p, mini(amount(u, act, ev, pct), board.loose(p)), u)


## 裂开：一半往里、一半往外，单数那一份往里。
func act_crack(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0:
		miss(u, "没有能拆的块")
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
		miss(u, "没有能合并的块")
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
		miss(u, "别处没有同样的块")


## 两家同一段最重的各一堆，各搬至多 n 到对面。对面那段空着就扑空。
func act_swap(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var top := amount(u, act, ev, pct)
	for k in range(u.segs.size() - 1, -1, -1):
		var segs := PackedInt32Array([u.segs[k]])
		var theirs := board.heaviest(1 - u.side, segs, T.SOLID, false, true)
		if theirs < 0:
			continue
		if pins[(1 - u.side) * 3 + segs[0]] >= t:     # 对面那段按着：两边都不动
			miss(u, "被按住，动不了")
			return
		var ours := board.heaviest(u.side, segs, T.SOLID, false, true)
		var n_theirs := mini(top, board.loose(theirs))
		var n_ours := mini(top, board.loose(ours)) if ours >= 0 and pins[u.side * 3 + segs[0]] < t else 0   # 我这段按着：只拿不给
		var shift_to := 12 if u.side == 1 else -12
		move(theirs, theirs + shift_to, n_theirs, "换", u)
		if n_ours:
			move(ours, ours - shift_to, n_ours, "换", u)
		return
	miss(u, "没有能交换的块")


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
		miss(u, "没有气泡")


## 震一下：指定那一边的圆块马上往低处滚一段。板子平着就没用。
func act_rollall(u: T.Unit, act: Dictionary) -> void:
	var side := u.side if act.get("side", "opp") == "own" else 1 - u.side
	if not posture:
		miss(u, "跷跷板是平的")
		return
	roll(PackedInt32Array([side]), u)


# ---------- 肚子 ----------

func act_stash(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	if u.inner:
		miss(u, "装着物品，存不了")
		return
	var n := amount(u, act, ev, pct)
	u.stash += n
	if log_on:
		note("攒", u, u.ref, n, {"total": u.stash})
	stashed(u, n, u)


## 吞进肚子：从板上拿走，暂时不算分量。肚里最多装 times 口。
func act_swallow(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	if u.inner:
		miss(u, "装着物品，存不了")
		return
	var p := pick_pile(u, act["pile"], ev, true)
	if p < 0:
		miss(u, "没有能吃的块")
		return
	var bite := amount(u, act, ev, pct)
	var n := mini(mini(bite, board.loose(p)), bite * int(act.get("times", 1)) - u.stash)
	if n <= 0:
		miss(u, "已经吃饱了")
		return
	swallow_pile(p, n, u)


func act_dump(u: T.Unit, act: Dictionary) -> void:
	var who := items_of(u, act.get("who", "self"))
	if who.is_empty():
		miss(u, "没有可选的物品")
		return
	for x in who:
		var xu: T.Unit = x
		if xu.stash <= 0:
			miss(xu, "没有存的东西")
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
		miss(u, "没有可选的物品")
		return
	var top := amount(u, act, ev, pct)
	for x in who:
		var xu: T.Unit = x
		if not xu.has_fall:
			miss(u, "它还没放过块")
			continue
		var seat := take_seat(xu)
		land(xu, xu.fall_shape, mini(top, xu.fall_w), xu.segs if seat.is_empty() else seat)


## field：0 下一块，1 每一块，2 加快（按格分，第 9 节）
func act_boost(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int, field: int) -> void:
	var who := items_of(u, act.get("who", "self"))
	if who.is_empty():
		miss(u, "没有可选的物品")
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
			xu.rerate(rate_cap)
			note("加", u, xu.ref, n, {"how": "加快"})
			note_water(xu)


func act_tag(u: T.Unit, act: Dictionary) -> void:
	var who := items_of(u, act.get("who", "sides"))
	if who.is_empty():
		miss(u, "没有可选的物品")
		return
	for x in who:
		var xu: T.Unit = x
		xu.tags |= T.tag_bits(act["tag"])
		note("加", u, xu.ref, 0, {"how": "标签", "tag": act["tag"]})


## 照做：把那件接满时做的事，由自己在自己的位置做一遍。用自己的料：按自己的档次重算，按肚量比打折。
func act_copy(u: T.Unit, act: Dictionary, pct: int) -> void:
	var who := items_of(u, act.get("who", "in"))
	if who.is_empty():
		miss(u, "没有可选的物品")
		return
	for x in who:
		var xu: T.Unit = x
		if not xu.c.cap:
			miss(u, "它不能被复制")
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
		miss(u, "没有可选的物品")
		return
	var n := 0
	if act.get("use", "") == "own":            # 把自己攒的雨全倒出去
		n = u.water
		u.water = 0
		note_water(u)
		if n <= 0:
			miss(u, "自己的计时是空的")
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
		miss(u, "对方计时是空的")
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
			miss(u, "找不到动手的物品")
			return
		who = [ev.unit]
	else:
		who = items_of(u, act.get("who", "out"))
	if who.is_empty():
		var wname: String = act.get("who", "")
		miss(u, "正对面没有物品" if wname.begins_with("front") else ("对方没有物品" if wname.begins_with("opp") else "没有可选的物品"))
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
		miss(u, "没有被减速")


func act_arm(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int, up: bool) -> void:
	var side := u.side if up else 1 - u.side
	var name: String = act.get("seg", "tip")
	var segs := PackedInt32Array()
	if name == "here":
		segs = u.segs
	elif name == "heavy":                              # 整段总重最重的那一段（第三轮审查 23）；平手取靠里
		var best := -1
		var top := 0
		for seg in 3:
			var sum := 0
			for sh in T.SOLID:
				sum += board.w[T.pile_id(side, seg, sh)]
			if sum > top:
				top = sum
				best = seg
		if best >= 0:
			segs = PackedInt32Array([best])
	else:
		segs = PackedInt32Array(SEG_MODE[name])
	if segs.is_empty():
		miss(u, "那边没有块")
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
		miss(u, "没有圆球")


## 拨圆块的滚动计时：reset 清零，ripe 到点（下一拍就滚）。
func act_roll_clock(u: T.Unit, act: Dictionary) -> void:
	if not posture:
		miss(u, "跷跷板是平的")
		return
	tilt_run = roll_ticks if act.get("set", "") == "ripe" else 0
	note("加", u, "板", tilt_run, {"how": "滚的计时"})


## 给物品记一笔：stack_on 以后落块摞到最重那堆；mortar 以后落的块全钉住。
func act_mark(u: T.Unit, act: Dictionary, kind: String, default_who: String, how: String) -> void:
	var who := items_of(u, act.get("who", default_who))
	if who.is_empty():
		miss(u, "没有可选的物品")
		return
	for x in who:
		var xu: T.Unit = x
		if kind == "stack_on":
			xu.tower = true
		else:
			xu.nailed = true
		note("加", u, xu.ref, 0, {"how": how})


# ---------- 数数和水面 ----------

## 让那一边 N 拍装不进水（一桶的拍数 = 那边装一桶要几拍，第四轮试玩：不再倒扣）。沾着也不涨。
func cut(side: int, ticks: int, u: T.Unit) -> void:
	var n := T.fdiv(ticks * bucket_ticks(side), 10)            # ticks 按一桶 10 份记，折成这一边眼下装一桶的拍数
	dry_until[side] = maxi(dry_until[side], t + n)
	note("断", u, str(side), n, water_x({"until": dry_until[side], "w": water_of(side), "done": 1 if counted else 0}))


const RUSH_MAX := 10                # 抢声每边每场合计至多几拍（第二轮）


## 抢声：每边每场合计至多 10 拍；最后一格不许靠抢声补满（至多抢到差一拍）。
func rush(side: int, ticks: int, u: T.Unit) -> void:
	if touching != side or streak <= 0:
		miss(u, "那边没在装水")
		return
	if t < dry_until[side]:                          # 装不进水的时候多装也不算（第四轮审查 8）
		miss(u, "装不进水，没装上")
		return
	var per := bucket_inc(side)                     # 一拍折几份（逐桶最短时间时不止 1）
	var room := (need[side] * side_ticks[side] - 1 - streak) / per
	var n := mini(mini(ticks, RUSH_MAX - rushed[side]), room)
	if n <= 0:
		miss(u, "多装已到上限")
		return
	rushed[side] += n
	streak += n * per
	banked[side] = maxi(banked[side], streak / side_ticks[side])   # 补满的那桶当拍锁住，喊声照旧等下一拍（第四轮审查 7）
	note("抢", u, str(side), n, water_x({"left": streak, "w": streak, "done": 1 if counted else 0}))


## 拨水面的钟（第 14 节）。全场合计有上下限。
func tide(ticks: int, u: T.Unit) -> void:
	var want := shift + ticks
	var old := shift
	shift = maxi(-ebb_max, mini(flow_max, want))
	note("潮", u, "水面", shift - old, {"shift": shift})
	if shift != want and log_on:
		add_ev("到头", u.ref, cause, "", 0, chain, layer, null, {"why": "拨到头"})
