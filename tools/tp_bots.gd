extends SceneTree
## 自动玩家对照（headless，按组合分段并行）：
##   godot --headless --no-header --path . -s res://tools/tp_bots.gd -- <输出.json> <起> <止> [每组合局数] [memory]
## 组合序号 0..47 = 处境 A..H × 分法 ①..⑥。每个组合、每一局（线索安排随种子变）走这几种玩家：
##   adapt   会应变：分法推断对；每一夜、每个清晨、渡口每一关，先在副本上把几种做法各推一遍，挑结果最好的。
##           第一夜还没听到渡口的口信，渡口按八种处境的敌情平均着推（只用玩家看得见的信息）。
##   fixed   只会一套：分法推断对，约定、花钱、讨债、开口次序每局都一样（tools/tp_fixed_best.json，
##           由 tools/tp_big.sh 穷举得出；没有这个文件就用 tp_strat.gd 的 BASE）。
##   wrong   推断错：心里认定另一种分法，照它说、照它劝，其余同 fixed。
##   random  乱选：每一步在可选项里均匀挑。
##   copy    照抄上一局：把 adapt 在一个组合里的走法（按选项 id）照抄到另一个组合（处境、分法都换）。
## 带满记忆时只走「会应变」那一局（证明带着记忆也有走法）。
## 结果：每局 full 说齐、both 说齐且没人离队、nofall 说齐、没人离队、也没人倒下过。

const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const S := preload("res://tools/tp_strat.gd")
const T := preload("res://scripts/tp/tp_text.gd")

const FULL_MEMORY := {"facts": ["V2", "V3", "E2", "E3", "K1", "K3"],
	"misreadings": ["monk:债", "monk:别", "monk:留", "vani:债", "vani:留", "vani:别", "kid:债", "kid:留", "kid:别"]}


static func combo(i: int) -> Array:
	return [P.SITS[i / 6], P.SPLITS[i % 6]]


static func fixed_pol() -> Dictionary:
	var f := FileAccess.open("res://tools/tp_fixed_best.json", FileAccess.READ)
	var pol: Dictionary = S.BASE.duplicate()
	if f == null:
		return pol
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	for k in d["best"]:
		pol[k] = d["best"][k]
	return pol


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var lo := int(a[1])
	var hi := int(a[2])
	var reps := int(a[3]) if a.size() > 3 else 1
	var mem: Dictionary = FULL_MEMORY if a.size() > 4 and a[4] == "memory" else {}
	var fixed := fixed_pol()
	var only_adapt := not mem.is_empty()
	# 日常检查不走「换着走」那一局（找少见台词那一路已经换着走了），省一半时间。
	var no_vary := OS.get_environment("TP_NO_VARY") != ""
	var rng := RandomNumberGenerator.new()
	var rows: Array = []
	for i in range(lo, mini(hi, 48)):
		var c := combo(i)
		for r in reps:
			rng.seed = i * 1009 + r * 7 + 1
			var prof := P.make(c[0], c[1], rng.randi())
			var base := {"sit": c[0], "split": c[1], "rep": r, "memory": not mem.is_empty()}
			var ad := _play(prof, mem, int(c[1]), true, fixed)
			rows.append(_row(base, "adapt", ad["g"]))
			if only_adapt:
				continue
			# 换着走驿站、面包、旧事这几处（会应变照样挑约定），只为多走到几种台词，不算进对照表。
			var vary := {"inn": ["wall", "room", "porter"][(i + r) % 3], "road": ["1", "2", "3"][(i / 3 + r) % 3],
				"past": ["true", "half", "lie"][(i / 9 + r) % 3]}
			if not no_vary:
				rows.append(_row(base, "vary", _play(prof, mem, int(c[1]), true, fixed, vary)["g"]))
			rows.append(_row(base, "fixed", _play(prof, mem, int(c[1]), false, fixed)["g"]))
			var others: Array = P.SPLITS.filter(func(x): return x != c[1])
			rows.append(_row(base, "wrong", _play(prof, mem, others[rng.randi_range(0, others.size() - 1)], false, fixed)["g"]))
			rows.append(_row(base, "random", _random(prof, mem, rng)))
			# 照抄：换到处境、分法都不同的另一个组合。
			var j := posmod(i + 7 + r * 13, 48)
			while combo(j)[0] == c[0] or combo(j)[1] == c[1]:
				j = posmod(j + 7, 48)
			var c2 := combo(j)
			var cp = _copy(P.make(c2[0], c2[1], rng.randi()), mem, ad["ids"])
			rows.append(_row({"sit": c2[0], "split": c2[1], "rep": r, "memory": not mem.is_empty(),
				"from": "%s%d" % [c[0], c[1]]}, "copy", cp))
	FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify({"rows": rows, "used": T.used.keys()}))
	quit(0)


func _row(base: Dictionary, kind: String, g) -> Dictionary:
	var r := base.duplicate()
	r["kind"] = kind
	var res := S.result(g)
	for k in res:
		r[k] = res[k]
	return r


func _play(prof: Dictionary, mem: Dictionary, belief: int, adapt: bool, fixed: Dictionary, vary: Dictionary = {}) -> Dictionary:
	var g = G.create(1, mem, prof)
	g.st["nolog"] = true
	var b = S.new()
	b.belief = belief
	b.adapt = adapt
	b.pol = (S.BASE if adapt else fixed).duplicate()
	for k in vary:
		b.pol[k] = vary[k]
	var ids: Array = []
	var guard := 0
	while not bool(g.st["over"]) and guard < 400:
		if adapt:
			b._maybe_rethink(g)
		var opts: Array = g.current()["options"]
		var pick := S._index(opts, b.decide(g))
		ids.append(str(opts[pick - 1]["id"]))
		g.choose_at(pick)
		guard += 1
	return {"g": g, "ids": ids}


func _random(prof: Dictionary, mem: Dictionary, rng: RandomNumberGenerator):
	var g = G.create(1, mem, prof)
	g.st["nolog"] = true
	var guard := 0
	while not bool(g.st["over"]) and guard < 400:
		g.choose_at(rng.randi_range(1, g.current()["options"].size()))
		guard += 1
	return g


## 照抄：每一屏照上一局的那一步选同一个 id；这一屏没有，就选最后一项（多半是「继续」「算了」）。
func _copy(prof: Dictionary, mem: Dictionary, ids: Array):
	var g = G.create(1, mem, prof)
	g.st["nolog"] = true
	var k := 0
	var guard := 0
	while not bool(g.st["over"]) and guard < 400:
		var opts: Array = g.current()["options"]
		var pick: int = opts.size()
		if k < ids.size():
			for i in opts.size():
				if str(opts[i]["id"]) == str(ids[k]):
					pick = i + 1
					break
		k += 1
		g.choose_at(pick)
		guard += 1
	return g
