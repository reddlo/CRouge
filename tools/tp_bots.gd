extends SceneTree
## 自动玩家对照（headless）：
##   godot --headless --no-header --path . -s res://tools/tp_bots.gd -- <结果.json> [每种分法的局数]
## 四种玩家：
##   right  推断对：心里的分法就是这一局的分法，照它行动；
##   wrong  推断错：心里的分法是另外两种之一，照它行动（同一套行动，只是信错了）；
##   random 乱选：每一步在可选项里均匀挑；
##   copy   照抄：把 right 在一种分法下的走法（按选项文字）照抄到另外两种分法。
## 另算两项：只按单条表现字面猜的命中率、对照两条线索的命中率。

const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const Clues := preload("res://scripts/tp/tp_clues.gd")

const SPLITS := {1: {"monk": "债", "vani": "留", "kid": "别"}, 2: {"monk": "债", "vani": "别", "kid": "留"},
	4: {"monk": "别", "vani": "债", "kid": "留"}}
const SEG_KEY := {"债": "debt", "留": "stay", "别": "go"}
const ITEM_SEG := {"wall": "债", "slope": "留", "soup": "别"}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[1]) if a.size() > 1 else 300
	var res := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var stats := {"right": [0, 0, 0], "wrong": [0, 0, 0], "random": [0, 0, 0], "copy": [0, 0, 0]}
	var copies: Array = []
	var seed := 1000
	var per_split := {}
	for split in [1, 2, 4]:
		per_split[split] = 0
	while per_split[1] < n or per_split[2] < n or per_split[4] < n:
		seed += 1
		var prof := P.from_seed(seed)
		var sp := int(prof["split"])
		if int(per_split[sp]) >= n:
			continue
		per_split[sp] = int(per_split[sp]) + 1
		var r := _play(seed, sp, rng, "bot")
		_count(stats["right"], r["g"])
		copies.append({"split": sp, "labels": r["labels"]})
		var others: Array = [1, 2, 4].filter(func(x): return x != sp)
		var wrong: int = others[rng.randi_range(0, 1)]
		_count(stats["wrong"], _play(seed, wrong, rng, "bot")["g"])
		_count(stats["random"], _play(seed, 0, rng, "random")["g"])
	# 照抄：同一个种子换成另一种分法（保持线索安排之外的一切），按选项文字走。
	for c in copies:
		for other in [1, 2, 4]:
			if other == int(c["split"]):
				continue
			var prof2 := _profile_for(other, rng)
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
		var s: Array = stats[k]
		out[k] = {"runs": s[0], "full": s[1], "full_rate": float(s[1]) / maxi(1, s[0]),
			"full_nobody_lost": s[2], "full_nobody_lost_rate": float(s[2]) / maxi(1, s[0])}
	out["guess"] = _guess_rates()
	var f := FileAccess.open(a[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  "))
	quit(0)


func _profile_for(split: int, rng: RandomNumberGenerator) -> Dictionary:
	return {"split": split, "clues": Clues.schedule(split, rng), "glance": rng.randi_range(0, 99)}


func _count(s: Array, g) -> void:
	s[0] += 1
	var full: bool = int(g.st["ferry"].get("segs", 0)) >= 4
	if full:
		s[1] += 1
		if g.st["gone"].is_empty() and str(g.st["outcome"]) != "dead":
			s[2] += 1


## belief：心里认定的分法；0 表示乱选。
func _play(seed: int, belief: int, rng: RandomNumberGenerator, mode: String) -> Dictionary:
	var g = G.create(seed, {})
	g.st["nolog"] = true
	var labels: Array = []
	var guard := 0
	while not bool(g.st["over"]) and guard < 400:
		var opts: Array = g.current()["options"]
		var pick := 1
		if mode == "random":
			pick = rng.randi_range(1, opts.size())
			if str(g.st["step"]) in ["n2_open2", "n2_bed", "debt"] and str(opts[0]["id"]).begins_with("g"):
				pick = opts.size()
		else:
			var want := _decide(g, belief if belief > 0 else int(g.st["profile"]["split"]))
			pick = _index(opts, want)
		labels.append(str(opts[pick - 1]["label"]))
		g.choose(pick)
		guard += 1
	return {"g": g, "labels": labels}


func _index(opts: Array, want: Array) -> int:
	for w in want:
		for i in opts.size():
			if str(opts[i]["id"]) == str(w):
				return i + 1
	# 兜底：「继续」、「就这样吧」、跳过……都在最后一项。
	return opts.size()


func _holder(belief: int, seg: String) -> String:
	for p in SPLITS[belief]:
		if SPLITS[belief][p] == seg:
			return p
	return ""


## 照心里的分法做一件事（返回想选的选项 id，按先后）。
func _decide(g, b: int) -> Array:
	var st: Dictionary = g.st
	var step := str(st["step"])
	var night := int(st["night"])
	match step:
		"inn":
			return ["wall"]
		"road":
			return ["1"]
		"n1_past":
			return ["true"]
		"n1_fire", "fire_menu", "n2_fire":
			if _pending_item(g, b) != "":
				return ["tell"]
			if night == 1:
				return ["p:vani"]
			var need := _needs_persuade(g, b)
			if need != "":
				return ["p:" + need]
			if bool(st["debt"]) and int(st["money"]) >= 3 and int(st["wound"]["kid"]) == 1:
				return ["p:monk"]
			return ["none"]
		"tell":
			var ctx: Dictionary = st["tell_ctx"]
			if str(ctx["item"]) == "":
				return ["i:" + _pending_item(g, b), "back"]
			return ["p:" + _holder(b, ITEM_SEG[ctx["item"]]), "back"]
		"m1", "m_menu", "m2_res":
			if _pending_item(g, b) != "":
				return ["tell", "next"]
			return ["next"]
		"m2":
			return ["soup"]
		"talk":
			return _talk(g, b)
		"talk_owe":
			return ["owe_you"]
		"n2_open":
			return ["yes", "next"]
		"n2_open2":
			if str(st["debt_pending"]) != "":
				if _needs_persuade(g, b) != "" or (bool(st["debt"]) and int(st["wound"]["kid"]) == 1):
					return ["debt:me"]
				return ["debt:talk"]
			return ["gskip"]
		"debt", "n2_bed":
			return ["gskip"]
		"ferry_gate":
			return _speaker(g)
	return ["next"]


## 手里有一件还没说的事，而且心里知道该说给谁（那人还在、还没想通）。
func _pending_item(g, b: int) -> String:
	for it in g.st["items"]:
		var who := _holder(b, ITEM_SEG[it])
		if who in Clues.targets(g):
			return it
	return ""


## 心里认为还要劝的人：他那件事没拿到、或已经用掉了，他也还没想通。
func _needs_persuade(g, b: int) -> String:
	var st: Dictionary = g.st
	for p in ["vani", "monk", "kid"]:
		if not g.present(p) or bool(st["resolved"][p]) or bool(st["deepened"].get(p, false)):
			continue
		var item: String = {"债": "wall", "留": "slope", "别": "soup"}[SPLITS[b][p]]
		if item == "soup":
			continue
		if not item in st["items"]:
			return p
	return ""


func _talk(g, b: int) -> Array:
	var st: Dictionary = g.st
	var talk: Dictionary = st["talk"]
	var who := str(talk.get("who", ""))
	var mode := str(talk.get("mode", "top"))
	var night := int(st["night"])
	if who == "":
		return ["end"]
	if night == 1:
		match mode:
			"top":
				return ["m:pact", "end"]
			"pact":
				return ["pact:vani_block_kid", "back"]
		return ["back", "end"]
	if who == "monk" and _needs_persuade(g, b) != "monk":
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
	var key: String = SEG_KEY[SPLITS[b][who]]
	match mode:
		"top":
			return ["m:persuade", "end"]
		"persuade":
			return ["topic:" + key, "back"]
		"persuade_how":
			return ["say:%s.good" % key, "back"]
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


## 只按单条表现的字面猜，对照两条线索猜：在所有设定上平均。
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
