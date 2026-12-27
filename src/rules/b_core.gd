## 逐拍主循环、连锁、数数、水面、收场（细则第 2、7、12–16 节）。
## 一拍九步：1 状态到点 2 水面 3 漏气 4 圆块滚 5 接雨 6 接满的响 7 看歪没歪 8 数数 9 收场
extends "res://src/rules/b_parts.gd"

var _none: Array = []          # 这一拍没人响时返回它，省得每拍新建数组


## 两边压力一样大时谁先手：比两边架子（名字、等级、格号）排成的字，小的先。只看架子不看哪一边，左右对调结果一样。
var _tie := -1


func _tie_first() -> int:
	if _tie < 0:
		var keys: Array = []
		for side in 2:
			var parts := PackedStringArray()
			for u in units[side]:
				var uu: T.Unit = u
				parts.append("%s/%d/%d" % [uu.c.name, uu.c.tier, uu.cell])
			keys.append(",".join(parts))
		_tie = 1 if str(keys[1]) < str(keys[0]) else 0
	return _tie


func run_all() -> void:
	opening()
	while winner == NO_WIN:
		t += 1
		counted = false
		var d0 := board.diff()
		first = 1 if d0 > 0 else (0 if d0 < 0 else _tie_first())
		if t > next_due:                           # 有状态到点才走第 1 步
			step_expire()
		if t + shift >= rise_start or rise != 0:
			step_water_surface()
		if t % tps == 0:
			step_gas_leak()
		if posture and tilt_run >= roll_ticks:
			step_roll()
		var full := step_rain()
		for u in full:
			var uu: T.Unit = u
			if uu.lid_until or not uu.full or uu.done:   # 轮到它之前被盖住、被抽水了
				continue
			ring(uu)
		step_posture()
		step_count()
		if log_on or t >= end_tick or nails:
			step_close()


## 第 0 拍：没花的钱压板，然后做「开场」的动作，看一次板。
func opening() -> void:
	if log_on:
		for u in order[0]:
			var uu: T.Unit = u
			var x := {"cells": 0 if uu.is_plank else uu.c.cells}
			if uu.is_plank:
				x["seg"] = uu.segs[0] + 1
				x["name"] = uu.c.name                 # 板材不在物品表里，名字跟着日志走
			add_ev("开场", uu.ref, -1, uu.c.id, uu.c.tier, 0, 0, null, x)
			note_water(uu)
	for side in 2:
		var coins := mini(money[side], money_max)
		if coins > 0:
			var p := T.pile_id(side, 0, T.SQ)
			board.add(p, coins * money_w)
			log_board("落", "钱", T.pile_ref(p), coins * money_w)
	system_chain([T.Ev.new(T.E_START, -1)])
	step_posture()


## 第 9 节：状态到点。先揭盖，再掉糊，再合上敞口；按排队次序一件一件来。
func step_expire() -> void:
	for u in order[first]:
		var uu: T.Unit = u
		if uu.lid_until and t > uu.lid_until:
			unmouth(uu, "盖", "到点")
		if uu.goo_until and t > uu.goo_until:
			unmouth(uu, "糊", "到点")
		if uu.open_until and t > uu.open_until:
			unmouth(uu, "敞", "到点")
	for side in 2:
		for seg in 3:
			var k := side * 3 + seg
			if board.plus_n[k] and t > board.plus_until[k]:
				board.set_lever(true, side, seg, 0, 0)
				log_board("臂", "板", "%d/%d" % [side, seg + 1], 0, {"up": 1, "until": 0})
			if board.minus_n[k] and t > board.minus_until[k]:
				board.set_lever(false, side, seg, 0, 0)
				log_board("臂", "板", "%d/%d" % [side, seg + 1], 0, {"up": 0, "until": 0})
	flush()
	next_due = LONG
	for u in order[0]:
		var uu: T.Unit = u
		if uu.lid_until:
			next_due = mini(next_due, uu.lid_until)
		if uu.goo_until:
			next_due = mini(next_due, uu.goo_until)
		if uu.open_until:
			next_due = mini(next_due, uu.open_until)
	for k in 6:
		if board.plus_n[k]:
			next_due = mini(next_due, board.plus_until[k])
		if board.minus_n[k]:
			next_due = mini(next_due, board.minus_until[k])


## 第 14 节：水面一截一截涨。退潮时水面会落回去。一拍最多动一截。
func step_water_surface() -> void:
	var wt := t + shift
	if wt < rise_start and rise == 0:
		return
	var want := 0 if wt < rise_start else mini(rise_n, (wt - rise_start) / rise_step + 1)
	if want == rise:
		return
	var up := want > rise
	rise += 1 if up else -1
	water_line = maxi(1, line * (rise_n - rise) / rise_n)
	var i := add_ev("涨", "水面", -1, "", rise, 0, 0, null, {"line": water_line})
	if up:
		system_chain([T.Ev.new(T.E_RISE, -1, rise, null, -1, i)])


## 第 10 节：每满一秒，每堆气漏 5%，向下取整，至少 1。顺带发「每两秒」。
func step_gas_leak() -> void:
	for k in 2:
		var side := first if k == 0 else 1 - first
		if gas_keep[1 - side]:                 # 顶过去的那边定了「气不漏」
			continue
		for seg in 3:
			var p := T.pile_id(side, seg, T.GS)
			var have := board.w[p]
			if have:
				var n := maxi(1, have * gas_leak_pct / 100)
				board.remove(p, n)
				if log_on:
					log_board("减", "板", T.pile_ref(p), n, {"how": "漏"})
	if t % (2 * tps) == 0 and not listen[0][T.E_TICK2].is_empty():
		system_chain([T.Ev.new(T.E_TICK2, -1)])


## 第 8 节：板子朝同一边歪满 2 秒，圆块滚一段，然后重新计时。
func step_roll() -> void:
	if posture and tilt_run >= roll_ticks:
		tilt_run = 0
		var low := 0 if posture > 0 else 1
		begin_system()
		roll(PackedInt32Array([low, 1 - low]), null)
		flush()


## 第 6 节：每件接一拍的雨。返回这一拍该响的物品，次序在这里定死。
## 水位按需算（Unit.water），这里只收这一拍刚接满的，有满着的才排队。
func step_rain() -> Array:
	rained = t
	clock.rained = t
	var bucket: Variant = clock.due.get(t)
	if bucket != null:
		clock.due.erase(t)
		for u in bucket:
			var uu: T.Unit = u
			if uu.due_tick == t and not uu.full:
				uu.wbase = uu.c.cap
				uu.wsince = t
				uu.full = true
				uu.due_tick = -1
				clock.n_full += 1
	if clock.n_full == 0:
		return _none
	var ready: Array = []
	for u in order[first]:
		var uu: T.Unit = u
		if not uu.full or uu.done or uu.lid_until:
			continue
		var gap := (uu.c.base_ticks * 100 + rate_cap - 1) / rate_cap
		if t - uu.last_ring >= gap:
			ready.append(uu)
		elif not uu.warned:
			uu.warned = true
			add_ev("到头", uu.ref, -1, "", 0, 0, 0, null, {"why": "太快"})
	return ready


## 第 7 节：看板子歪没歪。只在这一步更新姿态，一拍一次。
func step_posture() -> void:
	var d := board.diff()
	if nails:
		_check_nails(d)
		return
	var lean := maxi(1, mini(line / tilt_div, water_line))
	var now := 1 if d >= lean else (-1 if d <= -lean else 0)
	if now == posture:
		tilt_run = tilt_run + 1 if now else 0
		return
	posture = now
	tilt_run = 1 if now else 0
	if t > 0:
		flips += 1                          # 这一场姿态变过几回，开场那次不算
	var i := add_ev("姿态", "板", -1, "", now, 0, 0, null,
		{"me": ["高", "平", "低"][now + 1], "diff": d} if log_on else {})
	system_chain([T.Ev.new(T.E_TILT, -1, now, null, -1, i)])


## 第 15 节：第八晚的钉子。每一拍最多崩一根，崩了不会钉回去。
func _check_nails(d: int) -> void:
	if d * nail_div >= line * (popped + 1):
		popped += 1
		nails -= 1
		add_ev("崩", "板", -1, "", nails, 0, 0, null, {"diff": d})


## 第 13 节：看谁沾水，数一声。
## 被数着的一边断了（换人或没人沾，之前喊过声），开一条链放出「断了」；没人听就不开，链号不动。
func step_count() -> void:
	counted = true
	var was := touching
	var before := called
	_count()
	if before and was >= 0 and touching != was and winner == NO_WIN and not listen[0][T.E_BREAK].is_empty():
		system_chain([T.Ev.new(T.E_BREAK, was, before)])


func _count() -> void:
	var d := board.diff()
	var side := -1
	if nails:
		side = -1
	elif d >= water_line * (100 + lift[0] - _behind(0)) / 100:
		side = 0
	elif -d >= water_line * (100 + lift[1] - _behind(1)) / 100:
		side = 1
	if side != touching:
		if touching >= 0:
			add_ev("离", "板", -1, str(touching), called, 0, 0, null,
				{"diff": d, "w": banked[touching] * side_ticks[touching], "done": 1,
				"w0": banked[0] * side_ticks[0], "w1": banked[1] * side_ticks[1]})
		if side >= 0:
			add_ev("沾", "板", -1, str(side), 0, 0, 0, null, {"diff": d, "line": water_line * (100 + lift[side]) / 100,
				"w": banked[side] * side_ticks[side], "done": 1, "w0": banked[0] * side_ticks[0], "w1": banked[1] * side_ticks[1]})
		touching = side
		called = announced[side] if side >= 0 else 0   # 从锁住的桶数接着装，没满的那一截丢了；喊过几声照记
		streak = banked[side] * side_ticks[side] if side >= 0 else 0
	if side < 0 or t <= count_from:
		return
	if t < dry_until[side]:                          # 装不进水：沾着也不涨
		return
	if streak == 0 and not free_used[side] and free_call[side]:
		streak = free_call[side]               # 头一回计数免掉几拍
		free_used[side] = true
	streak += 1 if ramp_inc.is_empty() else ramp_inc[mini(called, ramp_inc.size() - 1)]
	if streak / side_ticks[side] > called:
		called += 1                         # 一拍最多喊一声
		banked[side] = maxi(banked[side], called)   # 装满就锁住
		announced[side] = called
		var i := add_ev("声", "垫子", -1, str(side), called, 0, 0, null, water_x({"w": streak, "done": 1}))
		if called >= need[side]:
			winner = side
			reason = "数满"
			return
		system_chain([T.Ev.new(T.E_CALL, side, called, null, -1, i)])


## 试改法戊：这一边比对面少锁住几桶，要压过的重量就少几个 catch_pct（关着是 0）。
func _behind(side: int) -> int:
	if catch_pct <= 0:
		return 0
	return catch_pct * maxi(0, banked[1 - side] - banked[side])


## 第 16 节：封口钉子的期限，以及雨停。
func step_close() -> void:
	if log_on:
		var p0 := board.pressure(0)
		var p1 := board.pressure(1)
		if p0 != last_p0 or p1 != last_p1:
			last_p0 = p0
			last_p1 = p1
			add_ev("压", "板", -1, "", 0, 0, 0, null, {"me": p0, "foe": p1, "line": water_line})
	if winner != NO_WIN:
		add_ev("完", "板", -1, "", winner, 0, 0, null, {"why": reason})
		return
	_close_check()


## 钉子到期、雨停。
func _close_check() -> void:
	var x := {}
	if nails and t >= nail_deadline:
		winner = 1
		reason = "钉子没崩完"
	elif t >= end_tick:                              # 雨停：水多的一方赢，一样多看板子
		var w0 := water_of(0) * side_ticks[1]
		var w1 := water_of(1) * side_ticks[0]
		var d := board.diff()
		winner = 0 if w0 > w1 else (1 if w1 > w0 else (0 if d > 0 else (1 if d < 0 else -1)))
		reason = "雨停"
		water_x(x)
		if w0 == w1 and winner != -1:
			x["by"] = "重"                               # 水一样多，看谁更重（横幅要写）
	if winner != NO_WIN:
		x["why"] = reason
		add_ev("完", "板", -1, "", winner, 0, 0, null, x)





# ================= 连锁 =================

## 接满响一次。这是一条新连锁的第一层。
func ring(u: T.Unit) -> void:
	u.water = 0
	u.last_ring = t
	u.rings += 1
	u.warned = false
	u.fresh = true
	chain_id += 1
	chain = chain_id
	layer = 1
	cause = add_ev("响", u.ref, -1, u.c.id, u.rings, chain, 1, null, {})
	note_water(u)
	out = [T.Ev.new(T.E_RING, u.side, u.rings, u, -1, -1, u.side)]   # 「里侧邻居响了」在它动手之前
	ringing = u                                 # 空响、赊着只管这一段
	var did := do_full_of(u, u.c, 100, false)
	ringing = null
	if u.inner:
		borrowed = true
		do_full_of(u, u.inner, inner_power(u), false)
		borrowed = false
	if not did:
		miss(u, "没有能做的事")
	_retire(u)
	mark_token += 1
	u.mark = mark_token
	expand(1)


## 接满时能做的事全用完了，就不再接雨，水从它旁边流过去。
func _retire(u: T.Unit) -> void:
	if u.inner:
		return
	var any := false
	for ab in u.c.abils:
		var a: T.Ability = ab
		if a.on != "full":
			continue
		any = true
		if not a.max_uses or int(u.used.get(a, 0)) < a.max_uses:
			return
	if any:
		u.done = true
		u.rerate(rate_cap)
		add_ev("到头", u.ref, -1, "", 0, chain, layer, null, {"why": "用完了"})
		note_water(u)                           # 水位从此不涨（rate 0），画面照这条画


## 由 u 来做 c 接满时的那些事。照做的时候跳过「照做」本身。
func do_full_of(u: T.Unit, c: T.Compiled, pct: int, copied: bool) -> bool:
	var did := false
	for ab in c.abils:
		var a: T.Ability = ab
		if a.on != "full":
			continue
		if copied and a.has_copy:
			miss(u, "不能复制复制效果")
			continue
		if _can_do(u, a, null) and _my_turn(u, a):
			_perform(u, a, null, pct)
			did = true
	return did


func _can_do(u: T.Unit, a: T.Ability, ev: T.Ev) -> bool:
	if a.max_uses and int(u.used.get(a, 0)) >= a.max_uses:
		return false
	for code in a.cond:
		if not cond_ok(code, u, ev):
			return false
	return true


## 「每三次一回」：条件过了才计一次数，数到了才做。
func _my_turn(u: T.Unit, a: T.Ability) -> bool:
	if not a.mod_a:
		return true
	var count: int = int(u.counts.get(a, 0)) + 1
	u.counts[a] = count
	return count % a.mod_a == a.mod_b % a.mod_a        # [3,3] 和 [3,0] 一样：第三次


func _perform(u: T.Unit, a: T.Ability, ev: T.Ev, pct: int) -> void:
	u.used[a] = int(u.used.get(a, 0)) + 1
	for act in a.acts:
		if not shields.is_empty():
			_shield(1 - u.side)
		run_act(u, act, ev, pct)
	board.prot_side = -1
	if a.water_full:                            # 憋满了才出手的：做完水清零，算响过一次
		u.water = 0
		u.last_ring = t
		u.rings += 1
		note_water(u)


## 对面动手之前：这一边还护着多少（当钉住的看，敲也敲不掉）。
func _shield(side: int) -> void:
	board.prot.fill(0)
	for sh in shields:
		var p: int = sh[0]
		if p / 12 == side and sh[2] >= t:
			board.prot[p % 12] += sh[1]
	for k in 12:
		var p := side * 12 + k
		board.prot[k] = mini(board.prot[k], maxi(0, board.w[p] - board.nail[p]))
	board.prot_side = side


func system_chain(evs: Array) -> void:
	begin_system()
	out = evs
	mark_token += 1
	expand(1)


## 把一步里攒下的事放出去让大家响应。
func flush() -> void:
	if not out.is_empty():
		mark_token += 1
		expand(1)
	chain = 0
	layer = 0
	cause = -1


## 第 12.1 节：先发生的先响应。一条连锁三层，一件物品只响应一次；
## 同一件对同一件事挂着几条口，算这一次应，按次序都做，同链和两秒只在头一条查。
func expand(lv0: int) -> void:
	var queue: Array = []
	var head := 0
	var took: Dictionary = {}                   # 件 → 它这回应的那件事；同一件事的几条口算一次应
	_enqueue(queue, lv0 + 1)
	while head < queue.size():
		var item: Array = queue[head]
		head += 1
		var li: T.Listener = item[0]
		var ev: T.Ev = item[1]
		var lv: int = item[2]
		var u := li.u
		if not _can_do(u, li.ab, ev):
			continue
		var again: bool = took.get(u) == ev
		var stop := ("被封住了" if u.lid_until and ev.kind != T.E_START else "") if again else _stopped(u, ev, lv)
		if stop != "":
			add_ev("没成" if stop == "被封住了" else "到头", u.ref, ev.id, "", 0, chain, lv, null, {"why": stop})
			continue
		if not _my_turn(u, li.ab):
			continue
		u.mark = mark_token
		took[u] = ev
		if ev.kind != T.E_START:
			u.last_react = t
		layer = lv
		u.fresh = true
		cause = add_ev("应", u.ref, ev.id, u.c.id, 0, chain, lv, null, {"on": li.ab.on} if log_on else {})
		_perform(u, li.ab, ev, 100)
		_enqueue(queue, lv + 1)
	chain = 0
	layer = 0
	cause = -1


## 本来该响应，却被哪条上限拦住了。空串表示没拦。
## 开场那一下不看封住：两边的开场口同一拍做，不能因为哪边先算就被对面封掉（左右对调要一样）。
func _stopped(u: T.Unit, ev: T.Ev, lv: int) -> String:
	if u.lid_until and ev.kind != T.E_START:
		return "被封住了"
	if lv > chain_max:
		return "三层"
	if ev.kind == T.E_START:                    # 开场不查同链：一件可以有几条开场口
		return ""
	if u.mark == mark_token:
		return "同链"
	var wait := react_cd * (2 if u.goo_until else 1)
	return "两秒" if t - u.last_react < wait else ""


func _enqueue(queue: Array, lv: int) -> void:
	var evs := out
	out = []
	var table: Array = listen[first]
	for e in evs:
		var ev: T.Ev = e
		for l in table[ev.kind]:
			var li: T.Listener = l
			if hits(li.test, li.u, ev) and (not li.ab.nth or li.ab.nth == ev.n):
				queue.append([li, ev, lv])
