extends SceneTree
## 合并遍历/取样的输出，打印检查结果。退出码：有检查失败为 1。
##   godot --headless --no-header --path . -s res://tools/tp_merge.gd -- <输出.json…>

func _initialize() -> void:
	var files := OS.get_cmdline_user_args()
	var per: Array = []
	var fails: Array = []
	var used := {}
	for path in files:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var d = JSON.parse_string(f.get_as_text())
		# 自动玩家（tp_bots.gd）的结果：「会应变」那一局算作这个组合的一条走法。
		if d.has("rows"):
			for row in d["rows"]:
				if row["kind"] in ["adapt", "vary"]:
					per.append({"profile": {"sit": row["sit"], "split": row["split"]}, "memory": row["memory"],
						"full": row["full"], "both": row["both"], "nodes": 0, "ends": 0, "outcomes": {},
						"pre_n1_bad": 0, "pre_n2_bad": 0, "witness": true})
			for k in d.get("used", []):
				used[k] = true
			continue
		per.append_array(d["per"])
		fails.append_array(d["fails"])
		for k in d["used"]:
			used[k] = true
	var lines = JSON.parse_string(FileAccess.open("res://data/tp/lines.json", FileAccess.READ).get_as_text())
	var unused: Array = []
	for k in lines:
		if not str(k).begins_with("_") and not str(k).begins_with("ending.title.") and not used.has(k):
			unused.append(k)
	var bad := 0
	var nodes := 0
	var ends := 0
	var outcomes := {}
	var no_full: Array = []
	var no_both: Array = []
	var pre1 := 0
	var pre2 := 0
	var reach := {}
	for r in per:
		var key := "%s%d%s" % [r["profile"]["sit"], int(r["profile"]["split"]), ("（全短写法）" if bool(r.get("short", false)) else "（带记忆）") if bool(r["memory"]) else ""]
		if not reach.has(key):
			reach[key] = {"full": false, "both": false, "witness": false}
		reach[key]["witness"] = reach[key]["witness"] or bool(r.get("witness", false))
		reach[key]["full"] = reach[key]["full"] or bool(r["full"])
		reach[key]["both"] = reach[key]["both"] or bool(r["both"])
	# 只查有自动玩家走过的组（日常检查只给无记忆的组配了自动玩家；大取样两种都配）。
	for key in reach:
		if not reach[key]["witness"]:
			continue
		if not reach[key]["full"]:
			no_full.append(key)
		if not reach[key]["both"]:
			no_both.append(key)
	for r in per:
		nodes += int(r["nodes"])
		ends += int(r["ends"])
		for o in r["outcomes"]:
			outcomes[o] = int(outcomes.get(o, 0)) + int(r["outcomes"][o])
		pre1 += int(r["pre_n1_bad"])
		pre2 += int(r["pre_n2_bad"])
	print("组合×记忆：%d 组（%d 份结果）；走过的画面 %d 个；走到结尾 %d 次" % [reach.size(), per.size(), nodes, ends])
	print("结局分布：%s" % JSON.stringify(outcomes))
	print("说不齐也走不到说齐的组：%d %s" % [no_full.size(), str(no_full.slice(0, 5))])
	print("走不到「说齐且没人离队」的组：%d %s" % [no_both.size(), str(no_both.slice(0, 5))])
	print("第一夜前就能确定的画面：%d；第二夜开场还没分开的画面：%d" % [pre1, pre2])
	print("检查失败：%d" % fails.size())
	for x in fails.slice(0, 15):
		print("  ", JSON.stringify(x))
	print("没用到的台词键：%d %s" % [unused.size(), str(unused)])
	bad = fails.size() + pre1 + pre2 + no_full.size() + no_both.size()
	quit(1 if bad > 0 else 0)
