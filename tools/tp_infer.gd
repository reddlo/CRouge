extends SceneTree
## 推断检查（headless）：
##   godot --headless --no-header --path . -s res://tools/tp_infer.gd -- <取样输出.json…> <结果.json>
## 1. 只按表现字面猜：第一夜前，看见路上那一处就照字面猜分法，没看见就瞎猜。算一万个种子的命中率。
## 2. 照抄：把一种分法下说齐的走法（按选项文字）照抄到另一种分法，看还能不能说齐。

const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")

const PERSUADE_WORDS := ["老秤要留下的孩子", "到了渡口，你真会丢下他", "这回过河，我走你后面", "你是不是一个人跑过",
	"阿满只听话", "你是不是拿了老秤", "你跟我们过河", "老秤那句，不一定说你", "阿满只替送到话的人作证",
	"老秤不止替你", "免了就免了"]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[-1]
	var routes: Array = []
	for i in a.size() - 1:
		var f := FileAccess.open(a[i], FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text())
		routes.append_array(d.get("full_routes", []))
	var res := {"literal": _literal(), "copy": _copy(routes)}
	var fo := FileAccess.open(out, FileAccess.WRITE)
	fo.store_string(JSON.stringify(res, "  "))
	quit(0)


func _literal() -> Dictionary:
	var hit := 0.0
	var n := 10000
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for s in n:
		var p := P.from_seed(s)
		var guess := 0
		match str(p["yi"]):
			"vani_road", "kid_cross":
				guess = 1
			"kid_wait":
				guess = 2
			_:
				guess = 1 + rng.randi_range(0, 1)
		if guess == int(p["split"]):
			hit += 1
	return {"seeds": n, "hit_rate": hit / n}


func _copy(routes: Array) -> Dictionary:
	var tried := 0
	var full := 0
	var tried_talk := 0
	var full_talk := 0
	var need_infer := 0
	for r in routes:
		var src: Dictionary = r["profile"]
		var how := _how(src, r["labels"])
		var persuaded_pair := false
		for p in ["vani", "kid"]:
			if str(how.get(p, "")) in ["persuade", "pair"]:
				persuaded_pair = true
		if persuaded_pair:
			need_infer += 1
		var dst := {"split": 3 - int(src["split"]), "yi": src["yi"], "plan": "late", "glance": 0}
		var g = G.create(1, {}, dst)
		g.st["nolog"] = true
		for l in r["labels"]:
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
		while not bool(g.st["over"]) and guard < 100:
			g.choose(1)
			guard += 1
		var ok: bool = int(g.st["ferry"].get("segs", 0)) >= 4
		var used_talk := false
		for p in how:
			if str(how[p]) in ["persuade", "pair", "listen"]:
				used_talk = true
		tried += 1
		if ok:
			full += 1
		if used_talk:
			tried_talk += 1
			if ok:
				full_talk += 1
	return {"routes": tried, "needed_right_split": need_infer, "still_full": full, "rate": (float(full) / tried) if tried > 0 else 0.0,
		"with_persuasion": tried_talk, "with_persuasion_still_full": full_talk,
		"rate_with_persuasion": (float(full_talk) / tried_talk) if tried_talk > 0 else 0.0}


## 在原来的分法上重放，看这条路是怎么让每个人开口的（契机、劝、劝一对……）。
func _how(profile: Dictionary, labels: Array) -> Dictionary:
	var g = G.create(1, {}, profile)
	g.st["nolog"] = true
	for l in labels:
		if bool(g.st["over"]):
			break
		var opts: Array = g.current()["options"]
		for i in opts.size():
			if str(opts[i]["label"]) == str(l):
				g.choose(i + 1)
				break
	return g.st["how"]
