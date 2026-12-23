extends SceneTree
## 文字版原型的遍历检查（headless）：
##   godot --headless --no-header --path . -s res://tools/tp_explore.gd -- <输出.json> <起> <止> [memory]
## 对 tp_profile.check_profiles() 里第 起..止-1 个设定（TP_PROFILES=all 时是全部 672 个），走遍所有可达选择（相同状态合并；猜分法只走「跳过」）。
## 输出：每个设定的结果计数、检查失败、用到的台词键。tools/tp_check.sh 并行跑几段再合并。

const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const T := preload("res://scripts/tp/tp_text.gd")

const FULL_MEMORY := {"facts": ["V2", "V3", "E2", "E3", "K1", "K3"],
	"misreadings": ["monk:债", "monk:别", "vani:债", "vani:留", "vani:别", "kid:留", "kid:别"]}

## 玩家还不知道时不该出现的词：词 → 需要的条件。
const GATED := {
	"季三": "hook", "济贫箱": "E2", "船位": "K1|named", "胡家": "past_public", "田家": "tian",
	"疤脸那会儿": "scar_a", "捡来的孩子": "scar_b",
}

var visited := {}
var res := {}
var fails: Array = []
var node_budget := 600000
## 取样模式下记下的说齐走法（选项文字），给「照抄」检查用。
var full_routes: Array = []
## 找路模式：只要找到「说齐」和「说齐、没人离队、疤脸活着」各一条就停。
var find_mode := false
## 找「靠劝瓦妮或小柯才说齐」的走法（每个设定最多 8 条），给照抄检查用。
var find_persuade := false
var path: Array = []
var found_p := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	var lo := int(a[1])
	var hi := int(a[2])
	var mem: Dictionary = FULL_MEMORY if a.size() > 3 and a[3] == "memory" else {}
	# short：带满记忆，而且什么场面都读过（第三回起的更短写法也读过），全用短写法走，查推断还推得出来。
	if a.size() > 3 and a[3] == "short":
		mem = FULL_MEMORY.duplicate(true)
		var read: Array = []
		for k in T.data():
			read.append(str(k))
		mem["read"] = read
		mem["runs"] = 20
		mem["endings"] = ["stop_return", "stop_stay", "stop_leave", "held_many", "dead", "retreat"]
	var sample := int(a[4]) if a.size() > 4 else 0
	find_mode = a.size() > 5 and a[5] in ["find", "findp"]
	find_persuade = a.size() > 5 and a[5] == "findp"
	if find_mode:
		node_budget = int(a[4])
		sample = 0
	var profs := P.check_profiles()
	var per: Array = []
	for i in range(lo, mini(hi, profs.size())):
		visited = {}
		found_p = 0
		res = {"profile": profs[i], "memory": not mem.is_empty(), "short": mem.has("read"), "nodes": 0, "ends": 0,
			"outcomes": {}, "full": false, "nobody_lost": false, "best": false, "both": false,
			"pre_n1_bad": 0, "pre_n2_bad": 0, "routes_full": 0, "truncated": false}
		var g = G.create(1, mem, profs[i])
		g.st["nolog"] = true
		if sample > 0:
			_sample(g, sample, i)
		else:
			_dfs(g)
		per.append(res)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"per": per, "fails": fails.slice(0, 200), "used": T.used.keys(), "full_routes": full_routes}))
	quit(0)


## 只留影响后面走向的字段；只影响文字的（劝错的原因、记忆、日志）去掉。
const DROP := ["journal", "guess", "pact_text", "learned", "misread_seen", "how", "tried", "seen", "place", "memory", "profile", "seed"]


func _key(g) -> String:
	var s := {}
	for k in g.st:
		if not k in DROP:
			s[k] = g.st[k]
	var scr: Dictionary = g.st["screen"]
	var ids: Array = []
	for o in scr["options"]:
		ids.append(o["id"])
	s["screen"] = ids
	s["cand"] = g.candidates().size()
	return JSON.stringify(s)


func _clone(g):
	var c = load("res://scripts/tp/tp_game.gd").new()
	c.st = g.st.duplicate(true)
	return c


func _dfs(g) -> void:
	if int(res["nodes"]) >= node_budget:
		res["truncated"] = true
		return
	if find_mode and not find_persuade and bool(res["full"]) and bool(res["both"]):
		return
	if find_persuade and found_p >= 8:
		return
	var k := _key(g)
	if visited.has(k):
		return
	visited[k] = true
	res["nodes"] = int(res["nodes"]) + 1
	_check_screen(g)
	if bool(g.st["over"]):
		_on_end(g)
		return
	var opts: Array = g.current()["options"]
	if opts.is_empty():
		_fail(g, "没有选项")
		return
	for i in opts.size():
		var id := str(opts[i]["id"])
		if id.begins_with("g") and id != "gskip" and str(opts[-1]["id"]) == "gskip":
			continue
		var c = _clone(g)
		var err: String = c.choose_at(i + 1)
		if err != "":
			_fail(g, err)
			continue
		path.append(str(opts[i]["label"]))
		_dfs(c)
		path.pop_back()


func _check_screen(g) -> void:
	var st: Dictionary = g.st
	var text := ""
	for b in st["screen"]["blocks"]:
		text += "\n".join(b) + "\n"
	for o in st["screen"]["options"]:
		text += str(o["label"]) + "\n"
	text += str(st["screen"].get("prompt", ""))
	if text.contains("【缺台词") or text.contains("{"):
		_fail(g, "台词残留：" + text.substr(0, 120))
	if g.st["memory"].get("facts", []).is_empty() and int(g.st["memory"].get("runs", 0)) == 0 and g.st["memory"].get("read", []).is_empty():
		if not g.st.get("echoed", []).is_empty():
			_fail(g, "没有记忆的一局里出现了跨局对白")
		for k in g.st.get("read_now", []):
			if str(k).ends_with(".short") or str(k).ends_with(".short2"):
				_fail(g, "没有记忆的一局里用了短写法：" + str(k))
	for term in GATED:
		if text.contains(term) and not _cond(g, GATED[term]):
			_fail(g, "提前出现「%s」" % term)
	for p in ["vani", "monk", "kid"]:
		if p in st["gone"] and str(st["step"]) in ["n2_fire", "talk"] and text.contains(T.name_of(p) + "："):
			_fail(g, "离队的%s还在说话" % T.name_of(p))
	# 推断节奏：第一夜开谈之前至少 2 种；第二夜一开场，已见的两处线索合起来只剩 1 种。
	if st["step"] == "n1_past" and g.candidates().size() < 2:
		res["pre_n1_bad"] = int(res["pre_n1_bad"]) + 1
	if st["step"] == "n2_open" and g.candidates().size() != 1:
		res["pre_n2_bad"] = int(res["pre_n2_bad"]) + 1


func _cond(g, c: String) -> bool:
	for part in c.split("|"):
		match part:
			"named":
				if bool(g.st.get("ferry", {}).get("named_seen", false)):
					return true
			"tian":
				if g.st["step"] in ["slope_foot", "slope", "slope_after", "ferry", "ferry_gate", "ferry_res", "ending", "summary"] or int(g.st["night"]) >= 2:
					return true
			_:
				if g.knows(part) or part in g.st["memory"]["facts"]:
					return true
	return false


func _on_end(g) -> void:
	var st: Dictionary = g.st
	if find_persuade and int(st["ferry"].get("segs", 0)) >= 4:
		for p in ["vani", "kid"]:
			if str(st["how"].get(p, "")) in ["persuade", "pair"] and found_p < 8:
				found_p += 1
				full_routes.append({"profile": st["profile"], "labels": path.duplicate()})
				break
	res["ends"] = int(res["ends"]) + 1
	var o := str(st["outcome"])
	res["outcomes"][o] = int(res["outcomes"].get(o, 0)) + 1
	if not bool(st["slope_won"]):
		res["outcomes"]["slope_retreat"] = int(res["outcomes"].get("slope_retreat", 0)) + 1
	var sd: int = st["slope_battle"]["down"].size()
	res["outcomes"]["slope_down_%d" % sd] = int(res["outcomes"].get("slope_down_%d" % sd, 0)) + 1
	var full: bool = int(st["ferry"].get("segs", 0)) >= 4
	var nobody: bool = st["gone"].is_empty() and o != "dead" and o != "retreat"
	if full:
		res["full"] = true
		res["routes_full"] = int(res["routes_full"]) + 1
	if nobody:
		res["nobody_lost"] = true
	if full and nobody:
		res["both"] = true
	if full and nobody and st["ferry"]["battle"]["down_this_battle"].is_empty() and st["falls"].values().max() == 0:
		res["best"] = true


func _fail(g, msg: String) -> void:
	if fails.size() < 400:
		fails.append({"profile": g.st["profile"], "step": g.st["step"], "msg": msg})


## 取样：从开局随机走 n 局（每步在可选项里均匀挑；猜分法只挑跳过）。
func _sample(g0, n: int, salt: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (salt + 1)
	for w in n:
		var g = _clone(g0)
		var labels: Array = []
		var steps := 0
		while not bool(g.st["over"]) and steps < 300:
			res["nodes"] = int(res["nodes"]) + 1
			_check_screen(g)
			var opts: Array = g.current()["options"]
			if opts.is_empty():
				_fail(g, "没有选项")
				break
			var pick := rng.randi_range(1, opts.size())
			if str(opts[0]["id"]).begins_with("g") and str(opts[-1]["id"]) == "gskip":
				pick = opts.size()
			labels.append(str(opts[pick - 1]["label"]))
			var err: String = g.choose_at(pick)
			if err != "":
				_fail(g, err)
				break
			steps += 1
		if bool(g.st["over"]):
			_check_screen(g)
			_on_end(g)
			if int(g.st["ferry"].get("segs", 0)) >= 4 and full_routes.size() < 300:
				full_routes.append({"profile": g.st["profile"], "labels": labels})
