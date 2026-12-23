extends SceneTree
## 自动玩家对照（headless）：
##   godot --headless --no-header --path . -s res://tools/tp_bots.gd -- <结果.json> [每种分法的局数]
## 五种玩家（驿站三项都随机选，好按有没有看墙分开统计）：
##   right   推断对：心里的分法就是这一局的分法，照它行动；
##   wrong   推断错：心里的分法是另外两种之一，照它行动，看到听岔也不改；
##   adapt   会改主意：先信错；说给谁听以后，对方没答应到渡口开口，就改信另一种对得上的分法，再去补救
##           （夜里用劝，清晨用改口）；
##   random  乱选：每一步在可选项里均匀挑；
##   copy    照抄：把 right 在一种分法下的走法（按选项文字）照抄到另外两种分法。
## 另有 witness 模式，给检查脚本用：
##   godot ... -s res://tools/tp_bots.gd -- witness <输出.json> <起> <止> [memory]
## 对每个设定（有无满记忆）、驿站三项，各让「推断对」的玩家实走一局，走通的就是一条说齐且不死人的走法。
## 另算两项：只按单条表现字面猜的命中率、对照两条线索的命中率。

const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const Clues := preload("res://scripts/tp/tp_clues.gd")

const SPLITS := {1: {"monk": "债", "vani": "留", "kid": "别"}, 2: {"monk": "债", "vani": "别", "kid": "留"},
	4: {"monk": "别", "vani": "债", "kid": "留"}}
const SEG_KEY := {"债": "debt", "留": "stay", "别": "go"}
const ITEM_SEG := {"wall": "债", "slope": "留", "soup": "别"}
const SEG_ITEM := {"债": "wall", "留": "slope", "别": "soup"}

var belief := 0
var adaptive := false
var inn_pick := "wall"
var rng := RandomNumberGenerator.new()
var disproved: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0 and a[0] == "witness":
		_witness(a)
		quit(0)
		return
	var n := int(a[1]) if a.size() > 1 else 300
	rng.seed = 2024
	var kinds := ["right", "wrong", "adapt", "random", "copy"]
	var stats := {}
	for k in kinds:
		stats[k] = {"all": [0, 0, 0], "wall": [0, 0, 0], "nowall": [0, 0, 0]}
	var copies: Array = []
	var seed := 1000
	var per_split := {1: 0, 2: 0, 4: 0}
	while per_split[1] < n or per_split[2] < n or per_split[4] < n:
		seed += 1
		var sp := int(P.from_seed(seed)["split"])
		if int(per_split[sp]) >= n:
			continue
		per_split[sp] = int(per_split[sp]) + 1
		var inn: String = ["wall", "room", "porter"][rng.randi_range(0, 2)]
		var others: Array = [1, 2, 4].filter(func(x): return x != sp)
		var r := _play(seed, sp, false, inn)
		_count(stats["right"], r["g"])
		copies.append({"split": sp, "labels": r["labels"]})
		_count(stats["wrong"], _play(seed, others[rng.randi_range(0, 1)], false, inn)["g"])
		_count(stats["adapt"], _play(seed, others[rng.randi_range(0, 1)], true, inn)["g"])
		_count(stats["random"], _play(seed, 0, false, inn)["g"])
	for c in copies:
		for other in [1, 2, 4]:
			if other == int(c["split"]):
				continue
			var prof2 := {"split": other, "clues": Clues.schedule(other, rng), "glance": rng.randi_range(0, 99)}
			var g = G.create(1, {}, prof2)
			g.st["nolog"] = true
			for l in c["labels"]:
				if bool(g.st["over"]):
					break
				var opts: Array = g.current()["options"]
				var pick := 1
				for i in opts.size():
					if str(opts[i]["label"]) == str(l):
						pick = i + 1
						break
				g.choose(pick)
			var guard := 0
			while not bool(g.st["over"]) and guard < 200:
				g.choose(g.current()["options"].size())
				guard += 1
			_count(stats["copy"], g)
	var out := {}
	for k in stats:
		out[k] = {}
		for part in stats[k]:
			var s: Array = stats[k][part]
			out[k][part] = {"runs": s[0], "full": s[1], "full_rate": float(s[1]) / maxi(1, s[0]),
				"full_nobody_lost_rate": float(s[2]) / maxi(1, s[0])}
	out["guess"] = _guess_rates()
	var f := FileAccess.open(a[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  "))
	quit(0)


func _count(s: Dictionary, g) -> void:
	var part := "wall" if str(g.st["inn"]) == "wall" else "nowall"
	for key in ["all", part]:
		var c: Array = s[key]
		c[0] += 1
		if int(g.st["ferry"].get("segs", 0)) >= 4:
			c[1] += 1
			if g.st["gone"].is_empty() and str(g.st["outcome"]) != "dead":
				c[2] += 1


## b：心里认定的分法；0 表示乱选。
func _play(seed: int, b: int, adapt: bool, inn: String) -> Dictionary:
	var g = G.create(seed, {})
	g.st["nolog"] = true
	belief = b
	adaptive = adapt
	inn_pick = inn
	disproved = []
	var labels: Array = []
	var guard := 0
	while not bool(g.st["over"]) and guard < 400:
		var opts: Array = g.current()["options"]
		var pick := 1
		if b == 0:
			pick = rng.randi_range(1, opts.size())
			if str(g.st["step"]) == "inn":
				pick = _index(opts, [inn])
		else:
			pick = _index(opts, _decide(g))
		var before_tell := str(g.st["step"]) == "tell" and str(opts[pick - 1]["id"]).begins_with("p:")
		var told_to := str(opts[pick - 1]["id"]).substr(2) if before_tell else ""
		labels.append(str(opts[pick - 1]["label"]))
		g.choose(pick)
		if before_tell and adaptive and not bool(g.st["resolved"][told_to]):
			_rethink(g, told_to)
		guard += 1
	return {"g": g, "labels": labels}


## 说给 who 的那件事，他没答应开口：改信另一种对得上的分法。
func _rethink(g, who: String) -> void:
	disproved.append(belief)
	var item: String = g.st["wrong_told"].get(who, "")
	var seg_wrong: String = ITEM_SEG.get(item, "")
	var opts: Array = [1, 2, 4].filter(func(x): return not x in disproved and SPLITS[x][who] != seg_wrong)
	if not opts.is_empty():
		belief = opts[rng.randi_range(0, opts.size() - 1)]


func _index(opts: Array, want: Array) -> int:
	for w in want:
		for i in opts.size():
			if str(opts[i]["id"]) == str(w):
				return i + 1
	return opts.size()


func _holder(seg: String) -> String:
	for p in SPLITS[belief]:
		if SPLITS[belief][p] == seg:
			return p
	return ""


func _decide(g) -> Array:
	var st: Dictionary = g.st
	var step := str(st["step"])
	var night := int(st["night"])
	match step:
		"inn":
			return [inn_pick]
		"road":
			return ["1"]
		"ditch_after":
			# 没看墙：花一个铜子跟货郎打听。
			return ["peddler", "next"]
		"n1_past":
			return ["true"]
		"n1_fire", "fire_menu", "n2_fire":
			if _pending_item(g) != "":
				return ["tell"]
			if night == 1:
				var need1 := _needs_persuade(g)
				if need1 != "":
					return ["p:" + need1]
				return ["p:vani"]
			var need := _needs_persuade(g)
			if need != "":
				return ["p:" + need]
			if bool(st["debt"]) and int(st["money"]) >= 2 + (0 if "soup" in st["items"] or "soup" in st["items_used"] else 1) \
					and int(st["wound"]["kid"]) == 1:
				return ["p:monk"]
			return ["none"]
		"tell":
			var ctx: Dictionary = st["tell_ctx"]
			if str(ctx["item"]) == "":
				return ["i:" + _pending_item(g), "back"]
			return ["p:" + _holder(ITEM_SEG[ctx["item"]]), "back"]
		"m1", "m_menu", "m2_res":
			var w: String = Clues.recant_target(g)
			if w != "" and adaptive and st["wrong_told"].has(w):
				return ["recant"]
			if _pending_item(g) != "":
				return ["tell", "next"]
			return ["next"]
		"m2":
			if "soup" in st["items"] or "soup" in st["items_used"]:
				return ["nosoup"]
			return ["soup"]
		"talk":
			return _talk(g)
		"talk_owe":
			return ["owe_you"]
		"n2_open":
			return ["yes", "next"]
		"n2_open2":
			if str(st["debt_pending"]) != "":
				if _needs_persuade(g) != "" or (bool(st["debt"]) and int(st["wound"]["kid"]) == 1):
					return ["debt:me"]
				return ["debt:talk"]
			return ["next"]
		"ferry_gate":
			return _speaker(g)
	return ["next"]


func _pending_item(g) -> String:
	for it in g.st["items"]:
		var who := _holder(ITEM_SEG[it])
		if who in Clues.targets(g):
			return it
	return ""


## 心里认为还得劝的人：他那件事已经不在手里（用掉了、没拿到），他也还没想通、没听岔。
func _needs_persuade(g) -> String:
	var st: Dictionary = g.st
	for p in ["vani", "monk", "kid"]:
		if not g.present(p) or bool(st["resolved"][p]) or bool(st["deepened"].get(p, false)):
			continue
		var item: String = SEG_ITEM[SPLITS[belief][p]]
		if item == "soup" and not "soup" in st["items_used"]:
			continue
		if item == "slope" and int(st["night"]) == 1:
			continue
		if not item in st["items"]:
			return p
	return ""


func _talk(g) -> Array:
	var st: Dictionary = g.st
	var talk: Dictionary = st["talk"]
	var who := str(talk.get("who", ""))
	var mode := str(talk.get("mode", "top"))
	var night := int(st["night"])
	if who == "":
		return ["end"]
	if _needs_persuade(g) == who:
		var key: String = SEG_KEY[SPLITS[belief][who]]
		match mode:
			"top":
				return ["m:persuade", "end"]
			"persuade":
				return ["topic:" + key, "back"]
			"persuade_how":
				return ["say:%s.good" % key, "back"]
		return ["back", "end"]
	if night == 1:
		match mode:
			"top":
				return ["m:pact", "end"]
			"pact":
				return ["pact:vani_block_kid", "back"]
		return ["back", "end"]
	if who == "monk":
		match mode:
			"top":
				if bool(st["debt"]):
					return ["m:other", "end"]
				return ["m:pact", "end"]
			"other":
				return ["pay", "back"]
			"pact":
				return ["pact:monk_heal_kid", "back"]
	return ["back", "end"]


## 渡口：没伤的先说，带伤的留到最后。
func _speaker(g) -> Array:
	var b: Dictionary = g.st["ferry"]["battle"]
	var opts: Array = g.current()["options"]
	var fine: Array = []
	var hurt: Array = []
	for o in opts:
		var id := str(o["id"])
		if not id.begins_with("s:"):
			continue
		var p := id.substr(2)
		if int(b["wound"][p]) == 0:
			fine.append(id)
		else:
			hurt.append(id)
	return fine + hurt + ["none"]


func _guess_rates() -> Dictionary:
	var lit := 0.0
	var lit_n := 0
	var two := 0.0
	var two_n := 0
	for prof in P.all_profiles():
		var sp := int(prof["split"])
		var sch: Dictionary = prof["clues"]
		var cands := [1, 2, 4]
		for key in ["first", "second"]:
			var id: String = sch[key]
			var l: Array = Clues.LITERAL[id]
			var lit_splits: Array = [1, 2, 4].filter(func(x): return SPLITS[x][l[0]] == l[1])
			lit += (1.0 / lit_splits.size()) if sp in lit_splits else 0.0
			lit_n += 1
			cands = cands.filter(func(x): return x in Clues.CATALOG[id][1])
		two += (1.0 / cands.size()) if sp in cands else 0.0
		two_n += 1
	return {"single_literal_hit": lit / lit_n, "two_clues_hit": two / two_n}


const FULL_MEMORY := {"facts": ["V2", "V3", "E2", "E3", "K1", "K3"],
	"misreadings": ["monk:债", "monk:别", "vani:债", "vani:留", "vani:别", "kid:留", "kid:别"]}


func _witness(a: PackedStringArray) -> void:
	var out := a[1]
	var lo := int(a[2])
	var hi := int(a[3])
	var mem: Dictionary = FULL_MEMORY if a.size() > 4 and a[4] == "memory" else {}
	var profs := P.all_profiles()
	var per: Array = []
	for i in range(lo, mini(hi, profs.size())):
		var prof: Dictionary = profs[i]
		var res := {"profile": prof, "memory": not mem.is_empty(), "nodes": 0, "ends": 0, "outcomes": {},
			"full": false, "nobody_lost": false, "best": false, "both": false, "pre_n1_bad": 0, "pre_n2_bad": 0}
		for inn in ["wall", "room", "porter"]:
			var g = G.create(1, mem, prof)
			g.st["nolog"] = true
			belief = int(prof["split"])
			adaptive = false
			inn_pick = inn
			disproved = []
			var guard := 0
			while not bool(g.st["over"]) and guard < 400:
				g.choose(_index(g.current()["options"], _decide(g)))
				guard += 1
			res["ends"] = int(res["ends"]) + 1
			var full: bool = int(g.st["ferry"].get("segs", 0)) >= 4
			var nobody: bool = g.st["gone"].is_empty() and str(g.st["outcome"]) != "dead"
			res["full"] = bool(res["full"]) or full
			res["both"] = bool(res["both"]) or (full and nobody)
			res["nobody_lost"] = bool(res["nobody_lost"]) or nobody
		per.append(res)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"per": per, "fails": [], "used": []}))
