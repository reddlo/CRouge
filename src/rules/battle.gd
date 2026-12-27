## 一场压板的唯一入口（契约三）。纯函数：阵容进、结果出，不碰节点、不用随机数、不改传进来的东西。
class_name Battle
extends RefCounted

const T := preload("res://src/rules/types.gd")
const Core := preload("res://src/rules/b_core.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const BoardT := preload("res://src/rules/board.gd")
const IO := preload("res://src/rules/data_io.gd")


## 模拟台试改法用的开关（2026-12-27 slow-items，只算不落库），默认空 = 全关。整场每一仗都吃它，模拟台的脚本自己设：
##   head_secs：间隔不少于这么多秒的物品，开场先有一半水（第一次快一倍，之后照旧）；0 或没写 = 关。
##   min_call：每装满一桶至少几拍；0 或没写 = 关。
##   ramp：「30/40/50」第 1、2、3 桶各要几拍（逐桶更慢，最后一个数管以后各桶）。
##   catch：每落后一桶，这一边要压过的重量少百分之几（离水线按落后的桶数打折）。
static var trial: Dictionary = {}


## opts：line 离水值，nails 钉子，call_ticks 一声几拍，log 要不要日志。
## 另外认得（给自测和模拟台用）：catalog 换一张物品表，end_tick 提前收场。
## 结果：{winner, reason, ticks, pressure, log}；阵容有错时多一个 error，winner 是 -1，不开打。
static func run(me: Dictionary, foe: Dictionary, opts: Dictionary) -> Dictionary:
	var cat: RefCounted = opts.get("catalog", null)
	if cat == null:
		cat = CatalogT.default_catalog()
	var b := Core.new()
	var err := setup(b, IO.norm(me), IO.norm(foe), opts, cat)
	if err != "":
		push_error(err)
		b.release()
		return {"winner": -1, "reason": "", "ticks": 0, "pressure": [0, 0], "log": [], "error": err}
	b.run_all()
	var result := {"winner": b.winner, "reason": b.reason, "ticks": b.t, "calls_need": [b.need[0], b.need[1]],
		"pressure": [b.board.pressure(0), b.board.pressure(1)], "log": b.events}
	b.release()
	return result


static func setup(b: Core, me: Dictionary, foe: Dictionary, opts: Dictionary, cat: RefCounted) -> String:
	var rules: Dictionary = cat.rules
	b.setup_rules(rules, cat.prices)
	b.catalog = cat
	b.log_on = bool(opts.get("log", false))
	b.line = int(opts.get("line", rules["water_line"][0]))
	b.water_line = b.line
	b.nails = int(opts.get("nails", 0))
	if int(opts.get("call_ticks", 0)) > 0:
		b.call_ticks = int(opts["call_ticks"])
	if opts.has("end_tick"):
		b.end_tick = int(opts["end_tick"])
	var sides := [me, foe]
	for side in 2:
		var data: Dictionary = sides[side]
		var err := _build_side(b, side, data, cat)
		if err != "":
			return err
		b.need[side] = int(data.get("calls_need", rules["calls_need"]))
		var used := 0
		for u in b.units[side]:
			used += u.c.cells
		b.gaps[side] = maxi(0, int(data.get("cells", 9)) - used)
		b.money[side] = int(data.get("money", 0))
	for side in 2:
		var own := int(sides[side].get("call_ticks", 0))
		b.side_ticks[side] = own if own > 0 else b.call_ticks
		if int(str(trial.get("min_call", 0))) > 0:
			b.side_ticks[side] = maxi(b.side_ticks[side], int(str(trial["min_call"])))
		if str(trial.get("ramp", "")) != "":
			b.side_ticks[side] = 600                   # 一桶按 600 份记，第 k 桶每拍加 600 ÷ 那一桶的拍数
			b.ramp_inc = PackedInt32Array(Array(str(trial["ramp"]).split("/")).map(func(x): return 600 / maxi(1, int(x))))
		b.catch_pct = int(str(trial.get("catch", 0)))
	b.board = BoardT.new(me.get("arms", rules["arms"]), foe.get("arms", rules["arms"]))
	_link_fronts(b.units[0], b.units[1])
	_link_fronts(b.units[1], b.units[0])
	var both: Array = b.units[0] + b.units[1] + b.planks[0] + b.planks[1]
	for f in 2:
		var ordered := both.duplicate()
		ordered.sort_custom(func(x: T.Unit, y: T.Unit) -> bool:
			return _order_key(x, f) < _order_key(y, f))
		b.order[f] = ordered
		var table: Array = []
		for k in T.E_COUNT:
			table.append([])
		for u in ordered:
			for ab in u.c.abils:
				if ab.on != "full":
					table[ab.kind].append(T.Listener.new(u, ab, ab.test))
		b.listen[f] = table
	var head := int(str(trial.get("head_secs", 0)))
	for u in b.units[0] + b.units[1]:
		if u.c.cap > 0:
			b.rainy.append(u)
			if head > 0 and u.c.secs >= head:
				u.wbase = maxi(u.wbase, u.c.cap / 2)   # 试改法甲：慢件开场先有一半
		u.rerate(b.rate_cap)                     # 开场的速率和哪一拍接满
	for side in 2:
		for u in b.planks[side]:
			u.rerate(b.rate_cap)
	return ""


## 排队次序：最里一格小的先；同格物品先于板材；再同格先手方先（第 2.2、19 节）。
static func _order_key(u: T.Unit, f: int) -> int:
	return (u.cell * 4 + (2 if u.is_plank else 0) + (1 if u.side != f else 0)) * 64 + u.pidx


static func _compiled(cat: RefCounted, placed: Dictionary) -> T.Compiled:
	var def: Variant = placed.get("def", null)
	var tier := int(placed.get("tier", 0))
	if def is Dictionary:
		return cat.get_def(def, tier)
	return cat.get_c(str(placed.get("id", "")), tier)


static func _build_side(b: Core, side: int, data: Dictionary, cat: RefCounted) -> String:
	var who := "我方" if side == 0 else "对方"
	var cells := int(data.get("cells", 9))
	if cells < 1 or cells > 9:
		return "%s：格数必须在 1 到 9 之间，现在是 %d" % [who, cells]
	var placed_list: Array = data.get("items", []).duplicate()
	placed_list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["cell"]) < int(y["cell"]))
	var seen := {}
	var ctx := {"money": int(data.get("money", 0))}
	ctx.merge(data.get("ctx", {}), true)
	var list: Array = []
	for placed in placed_list:
		var got: Variant = _place(b, side, placed, cells, seen, ctx, cat)
		if got is String:
			return got
		list.append(got)
	for k in range(list.size() - 1):
		var a: T.Unit = list[k]
		var nb: T.Unit = list[k + 1]
		if a.last_cell + 1 == nb.cell:
			a.nb_out = nb
			nb.nb_in = a
	for u in list:
		u.out_empty = not seen.has(u.last_cell + 1)    # 外侧没人：外侧那格空着，或它就在架子最外一格
	for u in list:                              # 不算挨着
		var uu: T.Unit = u
		if (uu.aloof == "out" or uu.aloof == "both") and uu.nb_out:
			uu.nb_out.nb_in = null
			uu.nb_out = null
		if uu.aloof == "both" and uu.nb_in:
			uu.nb_in.nb_out = null
			uu.nb_in = null
	for u in list:                              # 两边算挨着
		var uu: T.Unit = u
		if uu.bridge and uu.nb_in and uu.nb_out:
			uu.nb_in.nb_out_x.append(uu.nb_out)
			uu.nb_out.nb_in_x.append(uu.nb_in)
	for u in list:
		b.free_call[side] = maxi(b.free_call[side], u.free_call)
	b.units[side] = list
	var err := _build_planks(b, side, data, cat, ctx)
	if err != "":
		return err
	var guards: Array = list + b.planks[side]
	guards.sort_custom(func(x: T.Unit, y: T.Unit) -> bool: return _order_key(x, 0) < _order_key(y, 0))
	b.guards[side] = guards
	return ""


## 上架一件：查表或用 def，查越界、重叠、套不套得进。返回物品，出错返回说明。
static func _place(b: Core, side: int, placed: Dictionary, cells: int, seen: Dictionary, ctx: Dictionary,
		cat: RefCounted) -> Variant:
	var who := "我方" if side == 0 else "对方"
	if placed.has("def") and placed["def"] is Dictionary:
		var bad: String = cat.def_error(placed["def"], "%s 第 %s 格的 def" % [who, placed.get("cell")])
		if bad != "":
			return bad
	var c := _compiled(cat, placed)
	if c == null:
		return "%s：物品表里没有 %s" % [who, placed.get("id", "")]
	var first_cell := int(placed["cell"])
	var last_cell := first_cell + c.cells - 1
	if first_cell < 1 or last_cell > cells:
		return "%s：%s 占 %d–%d 格，超出了 %d 格的架子" % [who, c.name, first_cell, last_cell, cells]
	for k in range(first_cell, last_cell + 1):
		if seen.has(k):
			return "%s：第 %d 格同时放了 %s 和 %s" % [who, k, seen[k], c.name]
		seen[k] = c.name
	var u := _make_unit(b, side, c, placed, ctx, first_cell)
	if placed.get("inner", null) is Dictionary:
		var inner_placed: Dictionary = placed["inner"].duplicate()
		inner_placed["tier"] = mini(int(inner_placed.get("tier", 0)), int(placed.get("tier", 0)))   # 不高过宿主
		var inner := _compiled(cat, inner_placed)
		if inner == null:
			return "%s：里面装的 %s 物品表里没有" % [who, placed["inner"].get("id", "")]
		if inner.cells >= c.cells and not placed.get("inner_any", false):   # 弯里弯放行，力道另折
			return "%s：%s 不比 %s 小，套不进去" % [who, inner.name, c.name]
		u.inner = inner
	return u


## 板材：不占格、不接雨的物品。格号算它那段最里一格，只认 1–3 段（第 19 节末段）。
static func _build_planks(b: Core, side: int, data: Dictionary, cat: RefCounted, ctx: Dictionary) -> String:
	var who := "我方" if side == 0 else "对方"
	var list: Array = []
	var planks_in: Array = data.get("planks", [])
	for pk in planks_in.size():
		var pl: Dictionary = planks_in[pk]
		var seg := int(pl.get("seg", 0))
		if seg < 1 or seg > 3:
			return "%s：木板 %s 的 seg 必须是 1 到 3" % [who, pl.get("id", "")]
		if pl.has("def") and pl["def"] is Dictionary:
			var bad: String = cat.def_error(pl["def"], "%s 木板 %s 的 def" % [who, pl.get("id", "")])
			if bad != "":
				return bad
		var c := _compiled(cat, pl)
		if c == null:
			return "%s：木板 %s 物品表里没有" % [who, pl.get("id", "")]
		if c.cap > 0:
			return "%s：木板 %s 必须是不计时的（rain 写 none）" % [who, c.name]
		var placed := {"tier": pl.get("tier", 0), "empty_belly_pct": pl.get("empty_belly_pct", 0)}
		var u := _make_unit(b, side, c, placed, ctx, (seg - 1) * b.per_seg + 1)
		u.is_plank = true
		u.pidx = pk
		u.segs = PackedInt32Array([seg - 1])
		u.last_cell = u.cell
		u.ref = "%d:板%d" % [side, pk + 1]      # 第几块板材，段写在「开场」的 seg 里
		list.append(u)
	b.planks[side] = list
	return ""


static func _make_unit(b: Core, side: int, c: T.Compiled, placed: Dictionary, side_ctx: Dictionary, cell: int) -> T.Unit:
	var u := T.Unit.new()
	u.side = side
	u.c = c
	u.cell = cell
	u.last_cell = cell + c.cells - 1
	u.segs = opening_segs(cell, c.cells, b.per_seg)
	u.ref = "%d:%d" % [side, cell]
	u.starts = (cell - 1) * b.stagger
	u.tags = c.tags | T.tag_bits(str(placed.get("tags", "")))
	var start: Variant = placed.get("start_water", 0)
	var full: bool = start is String and start == "full"
	u.clock = b.clock
	u.wbase = c.cap if full else mini(c.cap, int(start))
	u.wsince = u.starts
	u.speed = int(placed.get("speed", 0))
	u.flat_all = int(placed.get("flat", 0))
	u.pct = int(placed.get("pct", 0))
	u.belly = mini(int(placed.get("belly", 100)), b.belly_cap)
	u.plank = mini(int(placed.get("plank", 100)), b.plank_cap)
	u.last_ring = T.NEVER if full else 0
	u.nailed = bool(placed.get("nailed", false))
	u.split = bool(placed.get("split", false))
	_switches(u, placed)
	var ctx := side_ctx.duplicate()
	ctx.merge(placed.get("ctx", {}), true)
	u.ctx = ctx
	return u


## 功能系统的开关（第 19 节）和水的性子。
static func _switches(u: T.Unit, placed: Dictionary) -> void:
	u.no_leak = bool(placed.get("no_leak", false))
	u.backflow = bool(placed.get("backflow", false))
	u.pass_water = bool(placed.get("pass_water", false))
	u.dry = int(placed.get("dry", u.c.dry))
	u.owe = int(placed.get("owe", 0))
	u.owe_out = str(placed.get("owe_until", "")) == "out"
	u.leak_in = int(placed.get("leak_in", 0))
	u.quiet = bool(placed.get("quiet", false))
	u.mute = bool(placed.get("mute", false))
	u.aloof = str(placed.get("aloof", ""))
	u.bridge = bool(placed.get("bridge", false))
	u.free_call = int(placed.get("free_call", 0))
	u.guard_seg = bool(placed.get("guard_seg", false))
	var g: Variant = placed.get("guard", 0)
	u.guard = 1000000 if str(g) == "always" else int(g)
	u.fixed = bool(placed.get("fixed_weight", false))
	u.shape_heavy = bool(placed.get("shape_heavy", false))
	u.fade = int(placed.get("fade", u.c.fade))
	u.split_out = bool(placed.get("split_out", false))
	u.owe_bonus = int(placed.get("owe_bonus", 0))
	u.inner_pct = int(placed.get("inner_pct", 0))
	u.empty_belly_pct = int(placed.get("empty_belly_pct", 0))
	u.quest = bool(placed.get("quest", false))


## 开口落在哪一段。一格、三格看正中那一格；二格的口在两格之间，跨段就两段都算（第 3 节）。
static func opening_segs(cell: int, cells: int, ps: int) -> PackedInt32Array:
	if cells == 2:
		var a := (cell - 1) / ps
		var c := cell / ps
		return PackedInt32Array([a]) if a == c else PackedInt32Array([a, c])
	return PackedInt32Array([(cell - 1 + cells / 2) / ps])


## 正对面：先看开口（二格取靠里那一格）正对的那格，空着再看二格的另一格（第 3 节）。
static func _link_fronts(mine: Array, theirs: Array) -> void:
	for u in mine:
		var uu: T.Unit = u
		if uu.c.cells == 2:
			uu.front = _at(theirs, uu.cell)
			if uu.front == null:
				uu.front = _at(theirs, uu.cell + 1)
		else:
			uu.front = _at(theirs, uu.cell + uu.c.cells / 2)


static func _at(list: Array, cell: int) -> T.Unit:
	for u in list:
		if u.cell <= cell and cell <= u.last_cell:
			return u
	return null
