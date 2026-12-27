## 卡上写的每一条，真打里都得发生过（审查二之后的总测试）。
## 每件每档：把它摆进随机阵容（左右邻居、对面全随机，钱、晚数、离水值也随机），打到它卡上每个口都真做过一次为止，
## 至多 TRIES 场。「做过」= 规则层给这个口记了一次（Unit.used），而且这一下引出了至少一件不是「没成」「到头」的事。
## 以口为单位：卡上一个口写一行，太长时拆成「随后」几行，算同一个口。肚里那件跟着的那行归套着的那件，不在这里查。
## 随机没碰上的，要在 tests/rules/fire_fixed.json 里给一场能打出来的固定阵容（物品 id → 第几个口 → 阵容），
## 拿这一档跑那场必须发生；没有、或固定阵容也打不出来的，不通过。
extends RefCounted

const T := preload("res://src/rules/types.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const Battle_ := preload("res://src/rules/battle.gd")
const Core := preload("res://src/rules/b_core.gd")
const IO := preload("res://src/rules/data_io.gd")

const TRIES := 150
const FIXED_PATH := "res://tests/rules/fire_fixed.json"
const QUIET := ["没成", "到头", "水", "应", "响", "压", "白流"]


static func run() -> bool:
	var cat: RefCounted = CatalogT.default_catalog()
	var fixed: Dictionary = {}
	if FileAccess.file_exists(FIXED_PATH):
		fixed = IO.load_json(FIXED_PATH)
	var pool: Array = cat.items.keys()
	pool.sort()
	var bad: Array = []
	var fights := 0
	var checked := 0
	var rescued := 0
	for id in pool:
		for tier in 4:
			var c: T.Compiled = cat.get_c(id, tier)
			if c == null or c.abils.is_empty():
				continue
			checked += 1
			var got := _try(cat, pool, id, tier, c)
			fights += int(got["fights"])
			for k in got["left"]:
				var plan: Variant = fixed.get(id, {}).get(str(k), null) if fixed.get(id) is Dictionary else null
				if plan is Dictionary and _fixed_fires(cat, plan, id, tier, k):
					rescued += 1
					continue
				bad.append("%s（%s）档%d 第 %d 个口一场也没发生：%s" % [c.name, id, tier, k, _ab_text(c.abils[k])])
	for id in fixed:                                    # 固定阵容本身四档都得打得出来
		if id.begins_with("_"):
			continue
		for key in fixed[id]:
			for tier in 4:
				var ct: T.Compiled = cat.get_c(id, tier)
				if ct == null or int(key) >= ct.abils.size():   # 这一档没有这个口（3 级才多出来的）不用打
					continue
				if not _fixed_fires(cat, fixed[id][key], id, tier, int(key)):
					bad.append("%s 档%d 第 %s 个口：固定阵容打不出来了，要重搜" % [id, tier, key])
	for line in bad.slice(0, 40):
		print("    " + line)
	print("  %d 件次、随机 %d 场：随机没碰上、靠固定阵容打出来的口 %d 个，一场也没发生的 %d 个（固定阵容在 %s）" % [
		checked, fights, rescued, bad.size(), FIXED_PATH])
	return bad.is_empty()


## 固定阵容（物品 id → 第几个口 → {me, foe, line, cell}）：me 里第 cell 格那件换成这一档，打一场看这个口发生没有。
static func _fixed_fires(cat: RefCounted, plan: Dictionary, id: String, tier: int, k: int) -> bool:
	var me: Dictionary = plan["me"].duplicate(true)
	for it in me["items"]:
		if it["id"] == id and int(it["cell"]) == int(plan["cell"]):
			it["tier"] = tier
	var b := Core.new()
	var err := Battle_.setup(b, IO.norm(me), IO.norm(plan["foe"]), {"line": int(plan.get("line", 100000)), "log": true}, cat)
	var ok := false
	if err == "":
		b.run_all()
		var u := _find(b, int(plan["cell"]))
		ok = u != null and u.c.id == id and k < u.c.abils.size() and _happened(b, u, k)
	b.release()
	return ok


## 打到这件这一档的口全发生过，返回 {fights, left: 还没发生的口号}。
static func _try(cat: RefCounted, pool: Array, id: String, tier: int, c: T.Compiled) -> Dictionary:
	var left := {}
	for k in c.abils.size():
		var ab: T.Ability = c.abils[k]
		if ab.on == "full" and c.mode == T.MODE_HOLD:    # 憋着不响：卡上不写这行
			continue
		left[k] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/%d" % [id, tier])
	var n := 0
	while not left.is_empty() and n < TRIES:
		n += 1
		var plan := _lineup(rng, cat, pool, id, tier, c.cells, n)
		var b := Core.new()
		var err := Battle_.setup(b, IO.norm(plan["me"]), IO.norm(plan["foe"]), {"line": plan["line"], "log": true}, cat)
		if err != "":
			b.release()
			continue
		b.run_all()
		var u := _find(b, int(plan["cell"]))
		if u != null:
			for k in left.keys():
				if _happened(b, u, k):
					left.erase(k)
		b.release()
	return {"fights": n, "left": left.keys()}


static func _find(b: Core, cell: int) -> T.Unit:
	for x in b.units[0]:
		var u: T.Unit = x
		if u.cell == cell:
			return u
	return null


## 第 k 个口做过，而且做出了点什么。
static func _happened(b: Core, u: T.Unit, k: int) -> bool:
	var ab: T.Ability = u.c.abils[k]
	if int(u.used.get(ab, 0)) <= 0:
		return false
	var heads := {}
	for ev in b.events:
		if ev["s"] != u.ref:
			continue
		if ab.on == "full" and ev["k"] == "响":
			heads[ev["i"]] = true
		elif ab.on != "full" and ev["k"] == "应" and ev.get("x", {}).get("on", "") == ab.on:
			heads[ev["i"]] = true
	for ev in b.events:
		if heads.has(ev["c"]) and not ev["k"] in QUIET:
			return true
	return false


## 随机阵容：我这边它摆在第 cell 格，前后塞满随机件；对面随机；第 n 场起有时让它在最外头、有时套一件小的。
static func _lineup(rng: RandomNumberGenerator, cat: RefCounted, pool: Array, id: String, tier: int, cells: int, n: int) -> Dictionary:
	var at := 1 + rng.randi_range(0, maxi(0, 9 - cells))
	if n % 4 == 3:
		at = 10 - cells                                 # 最外头：外侧没人
	var me_items: Array = _fill(rng, cat, pool, 9, at, cells, tier)
	var x := {"id": id, "tier": tier, "cell": at}
	if n % 2 == 1 and cells >= 2:
		var small := _pick(rng, cat, pool, cells - 1)
		if small != "":
			x["inner"] = {"id": small, "tier": tier}
	me_items.append(x)
	var foe_items: Array = _fill(rng, cat, pool, 9, 0, 0, rng.randi_range(0, 3))
	var ctx := {"nights": rng.randi_range(0, 6), "losses": rng.randi_range(0, 3), "delivered": rng.randi_range(0, 3),
		"spent": rng.randi_range(0, 12)}
	var lines: Array = cat.rules["water_line"]
	var line: int = 100000 if n % 2 == 0 else int(lines[rng.randi_range(0, lines.size() - 1)])
	return {"me": {"cells": 9, "money": rng.randi_range(0, 30), "ctx": ctx, "items": me_items},
		"foe": {"cells": 9, "money": rng.randi_range(0, 30), "ctx": ctx, "items": foe_items},
		"line": line, "cell": at}


## 9 格里除了 [skip, skip+len) 都尽量摆上随机件。
static func _fill(rng: RandomNumberGenerator, cat: RefCounted, pool: Array, size: int, skip: int, skip_len: int, tier: int) -> Array:
	var out: Array = []
	var cell := 1
	while cell <= size:
		if skip_len > 0 and cell == skip:
			cell += skip_len
			continue
		var room := size - cell + 1
		if skip_len > 0 and cell < skip:
			room = skip - cell
		if rng.randi_range(0, 5) == 0:                  # 偶尔空一格
			cell += 1
			continue
		var pick := _pick(rng, cat, pool, room)
		if pick == "":
			cell += 1
			continue
		var one := {"id": pick, "tier": tier, "cell": cell}
		var big := int(cat.items[pick]["cells"])
		if big >= 2 and rng.randi_range(0, 2) == 0:       # 邻居也常套着东西：抖、递这类才有对象
			var small := _pick(rng, cat, pool, big - 1)
			if small != "":
				one["inner"] = {"id": small, "tier": tier}
		out.append(one)
		cell += big
	return out


static func _pick(rng: RandomNumberGenerator, cat: RefCounted, pool: Array, room: int) -> String:
	for _k in 8:
		var id: String = pool[rng.randi_range(0, pool.size() - 1)]
		if int(cat.items[id]["cells"]) <= room:
			return id
	return ""


static func _ab_text(ab: T.Ability) -> String:
	var acts := PackedStringArray()
	for act in ab.acts:
		acts.append(str(act["a"]))
	var cond := PackedStringArray()
	for code in ab.cond:
		cond.append(str(T.CONDITIONS[code]))
	return "%s%s → %s" % [ab.on, "（%s）" % ",".join(cond) if not cond.is_empty() else "", ",".join(acts)]
