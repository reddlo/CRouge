## 物品二、物品三收进来的动作（细则第 12.2 节表尾）。
extends "res://src/rules/b_acts.gd"


func run_part(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int, op: int) -> void:
	match op:
		20, 39, 50: nested(u, act, ev, pct)
		51: act_glue_fall(u, act, ev, pct)
		36: act_fish(u, act, ev, pct)
		37: act_trait(u, act)
		38: act_gas_drift(u, act, ev, pct)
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
	var p := 0
	if u.inner_pct:                            # 弯里弯：力道直接给定
		p = mini(nested_max, u.inner_pct)
	else:
		var base := nested_room_pct if T.has_tag(u.tags, "容") else nested_pct
		p = mini(nested_max, base * u.c.secs / u.inner.secs)
	if u.inner.cells > u.c.cells:              # 内件比宿主大（弯里弯放行的）：按格数比折
		p = p * u.c.cells / u.inner.cells
	return p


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
		miss(u, "里面没有物品")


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
		miss(u, "没有能搬的块")
		return
	var n := mini(amount(u, act, ev, pct), board.loose(p))
	if n <= 0:
		miss(u, "没有能搬的块")
		return
	move(p, T.pile_id(u.side, dst, p % 4), n, "推", u)


## 递：肚里攒的至多 N 递进别人肚里；写 pull 就从别人肚里收过来。肚里套着东西的一方收不了。
func act_hand(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var who := items_of(u, act.get("who", "out"))
	if who.is_empty():
		miss(u, "没有可选的物品")
		return
	var top := amount(u, act, ev, pct)
	var moved := 0
	var pull: bool = act.get("pull", 0)
	for x in who:
		var src: T.Unit = x if pull else u
		var dst: T.Unit = u if pull else x
		if dst.inner != null:
			miss(u, "装着物品，存不了")
			continue
		var n := mini(src.stash, top)
		if n <= 0:
			continue
		src.stash -= n
		dst.stash += n
		moved += n
		note("攒", u, dst.ref, n, {"total": dst.stash, "how": "递", "left": src.stash, "from": src.ref})
		stashed(dst, n, u)
	if not moved:
		miss(u, "没有存的东西")


## 吐气：肚里攒的全吐成气，顶在对面那段板底。算倒过。
func act_puff(u: T.Unit, act: Dictionary) -> void:
	if u.stash <= 0:
		miss(u, "没有存的东西")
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
		miss(u, "装着物品，存不了")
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
		miss(u, "水里没有块")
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
		"lid_rain":                                # 只管自己（第三轮审查 19）
			u.lid_rain = true
			u.rerate(rate_cap)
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
		miss(u, "没有气泡")


## 催：它现在就响，肚里几成水出几成力（满的按 99），水清零，算响过一次。在当前链里做。
func act_hurry(u: T.Unit, act: Dictionary) -> void:
	var who := items_of(u, act.get("who", "out"))
	if who.is_empty():
		miss(u, "没有可选的物品")
		return
	for x in who:
		var xu: T.Unit = x
		var gap := (xu.c.base_ticks * 100 + rate_cap - 1) / rate_cap
		if not xu.c.cap or xu.lid_until or xu.done or xu.water <= 0 or xu.c.mode != T.MODE_RING:
			miss(u, "它现在触发不了")
			continue
		if t - xu.last_ring < gap:
			miss(u, "它刚触发过")
			continue
		var power := mini(99, 100 * xu.water / xu.c.cap)
		xu.water = 0
		xu.last_ring = t
		xu.rings += 1
		note_water(xu)
		xu.fresh = true                         # 催出来的是它自己的一下：吃加值
		var was := borrowed
		borrowed = false
		do_full_of(xu, xu.c, power, false)
		borrowed = was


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
	note("加", u, "垫子", n, {"how": "加深", "need0": need[0], "need1": need[1]})
	if capped:
		add_ev("到头", u.ref, cause, "", 0, chain, layer, null, {"why": "加到头"})


func act_prop(u: T.Unit, act: Dictionary) -> void:
	lift[1 - u.side] = maxi(lift[1 - u.side], int(act["n"]))
	note("加", u, "垫子", act["n"], {"how": "撑着"})


func act_seat(u: T.Unit, act: Dictionary) -> void:
	var who := items_of(u, act.get("who", "in"))
	if who.is_empty():
		miss(u, "没有可选的物品")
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
		miss(u, "正对面没有物品")
		return
	for x in who:
		var xu: T.Unit = x
		var n := mini(int(act["n"]), 50 + xu.pct)
		if n <= 0:
			miss(u, "已经轻到底了")
			continue
		xu.pct -= n
		note("加", u, xu.ref, -n, {"how": "百分比"})


## 粘落（物品一）：和 fall 一样，对面此刻每有一件口上糊着或盖着，先加 k10 ÷ 10（两样都有算一件）。
func act_glue_fall(u: T.Unit, act: Dictionary, ev: T.Ev, pct: int) -> void:
	var copy := act.duplicate()
	copy["n"] = int(act["n"]) + int(act.get("k10", 0)) * stuck_count(1 - u.side) / 10
	act_fall(u, copy, ev, pct)


func stuck_count(side: int) -> int:
	var n := 0
	for x in units[side]:
		if x.goo_until or x.lid_until:
			n += 1
	return n
