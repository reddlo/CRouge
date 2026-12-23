extends RefCounted
## 遍历与检查：走遍一局里所有可达的选择组合，逐个画面检查，并汇总每条路的结果。
## tools/explore_all.gd 与测试共用。

const COMPANIONS := ["vani", "monk", "xiaoke"]
const BAD_TEXT := ["{", "}", "主角", "<null>", "Nil"]
const METRICS := ["slope_won", "ferry_won", "no_falls", "kept", "money", "bread_clear", "no_life_debt", "unwounded"]
const METRIC_NAMES := {"slope_won": "石坡打下", "ferry_won": "渡口打下", "no_falls": "少倒下", "kept": "没人离队",
	"money": "剩钱", "bread_clear": "面包账清", "no_life_debt": "不欠命", "unwounded": "收尾时少带伤"}


static func explore(flow, max_states: int = 200000) -> Dictionary:
	var out := {"visited": 0, "screens": 0, "leaves": {}, "problems": [], "skip_ok": false}
	var seen := {}
	_dfs(flow, seen, out, max_states)
	# 跳过第一天：走到第一夜选人时，应与正常走法到达的某个状态完全相同（只差「跳过」这个标记）。
	var GF = load("res://scripts/pact/game_flow.gd")
	var skip = GF.new_game(flow.seed, flow.data)
	skip._reset(true)
	var normal_pick_keys := {}
	for k in seen:
		normal_pick_keys[k] = true
	var hits := 0
	for i in skip.screen()["options"].size():
		var s2 = GF.new_game(flow.seed, flow.data)
		s2._reset(true)
		s2.choose(i)  # 面包怎么回应
		s2.choose(0)  # 回顾里的「继续」→ 告示
		s2.choose(0)  # 告示 →「去篝火边」
		check_screen(s2, out["problems"])
		if s2.stage == "pick":
			s2.skipped_day1 = false
			if seen.has(s2.state_key()):
				hits += 1
	out["skip_ok"] = hits == skip.screen()["options"].size()
	# 第一夜的每一种结果（面包回应、第一夜的约定、清晨买药），第二夜都至少要有一条不让人永久离队的走法。
	var best := {}
	for k in out["leaves"]:
		var l: Dictionary = out["leaves"][k]
		var k1 := "%s|%s|%s" % [l["inn"], l["act1"], l["med1"]]
		best[k1] = mini(int(best.get(k1, 99)), l["left"].size())
	out["night1_min_left"] = best
	for k1 in best:
		if best[k1] > 0:
			out["problems"].append("第一夜「%s」之后，第二夜怎么选都会有人永久离队" % k1)
	if not out["skip_ok"]:
		out["problems"].append("跳过第一天后到达的状态，与正常走法不一致（%d/%d 一致）" % [hits, skip.screen()["options"].size()])
	return out


static func _dfs(flow, seen: Dictionary, out: Dictionary, max_states: int) -> void:
	out["screens"] += 1
	check_screen(flow, out["problems"])
	if flow.stage == "summary":
		_record_leaf(flow, out)
		return
	var key: String = flow.state_key()
	if seen.has(key):
		return
	if seen.size() >= max_states:
		if not out.has("truncated"):
			out["truncated"] = true
			out["problems"].append("状态数超过上限 %d，遍历被截断" % max_states)
		return
	seen[key] = true
	out["visited"] += 1
	var snap: Dictionary = flow.snapshot()
	var n: int = flow.screen()["options"].size()
	for i in n:
		flow.restore(snap)
		var err: String = flow.choose(i)
		if err != "":
			out["problems"].append("%s/%s 第 %d 项无法选择：%s" % [flow.stage, flow.node_id, i + 1, err])
			continue
		_dfs(flow, seen, out, max_states)
	flow.restore(snap)


## 检查一个画面：有选项、没有模板残留、说话的人都还在队里、状态不自相矛盾、文字与记录一致。
static func check_screen(flow, problems: Array) -> void:
	var s: Dictionary = flow.screen()
	var where := "%s/%s" % [flow.stage, flow.node_id]
	if s["options"].is_empty():
		problems.append("%s：没有可选项" % where)
	var texts: Array = []
	for l in s["lines"]:
		texts.append(l["text"])
		if COMPANIONS.has(l["who"]) and flow.left_party.has(l["who"]):
			problems.append("%s：已离队的%s还在说话" % [where, l["name"]])
	texts.append_array(s["options"])
	for k in ["report", "log"]:
		if s.get(k) != null:
			texts.append_array(s[k])
	if s.get("card") != null:
		texts.append(s["card"]["text"])
	if s.get("refusal") != null:
		if str(s["refusal"]["text"]) == "":
			problems.append("%s：拒绝没有理由" % where)
		texts.append(s["refusal"]["text"])
	for t in texts:
		for bad in BAD_TEXT:
			if str(t).contains(bad):
				problems.append("%s：文字里有「%s」：%s" % [where, bad, t])
	if flow.money < 0:
		problems.append("%s：钱是负的" % where)
	var counts := {}
	for pid in flow.held_pacts:
		var sp: String = flow.data.pacts[pid]["speaker"]
		counts[sp] = int(counts.get(sp, 0)) + 1
		if flow.left_party.has(sp):
			problems.append("%s：离队的人还记着约定 %s" % [where, pid])
	for sp in counts:
		if counts[sp] > 2:
			problems.append("%s：%s记着 %d 句话，超过上限" % [where, sp, counts[sp]])
	_check_story_facts(flow, s, where, problems)


## 余波与旁白里提到「给某人包扎、拔箭」，那个人这一仗必须真的挨过打。
static func _check_story_facts(flow, s: Dictionary, where: String, problems: Array) -> void:
	var bid := ""
	if flow.stage.ends_with("_after"):
		bid = flow.stage.trim_suffix("_after")
	if bid != "" and flow.results.has(bid):
		var f: Dictionary = flow.results[bid]["facts"]
		# 刚倒下的人不能在这一仗的余波里站着说话、做事（旁白里写他躺着是可以的）。
		for l in s["lines"]:
			if COMPANIONS.has(l["who"]) and f.get("down_" + l["who"], false):
				problems.append("%s：%s这一仗倒下了，却在余波里说：%s" % [where, l["name"], l["text"]])
		for l in s["lines"]:
			for cid in ["hero"] + COMPANIONS:
				var nm: String = flow.data.names[cid]
				for verb in ["包扎", "拔箭", "缠绷带"]:
					if str(l["text"]).contains("给%s%s" % [nm, verb]) and int(f.get("hits_" + cid, 0)) == 0:
						problems.append("%s：%s一下没挨，却写着给%s%s" % [where, nm, nm, verb])
	# 告示必须如实提醒：倒下过一次的人再倒就离队；带伤名单与实际一致。
	if flow.stage == "notice2":
		var all_text := str(s["lines"])
		for cid in COMPANIONS:
			if int(flow.falls.get(cid, 0)) == 1 and not flow.left_party.has(cid):
				if not all_text.contains("%s已经倒下过一次" % flow.data.names[cid]):
					problems.append("%s：%s倒下过一次，告示没提醒" % [where, cid])
			if flow.wounds.get(cid, false) and not all_text.contains(flow.data.names[cid]):
				problems.append("%s：%s带伤，告示没写" % [where, cid])
	# 第二夜开场讨债：说出口的那句话，要与记下的约定一字不差。
	if flow.stage == "pick" and flow.night == 2:
		for pid in ["kid_shield_vani", "monk_pay_vani"]:
			if flow.spontaneous.values().has(pid) and not str(s["lines"]).contains(flow.data.pacts[pid]["line"]):
				problems.append("%s：自发约定 %s 的原话没在开场说出来" % [where, pid])
	# 第二夜开场：还过账的人要被提起。
	if flow.stage == "pick" and flow.night == 2 and flow.paid_night == 1 and not flow.left_party.has("monk"):
		if not str(s["lines"]).contains("这一行，划了"):
			problems.append("%s：第一夜还了账，第二夜没人提起" % where)
	if flow.stage == "summary":
		var rep: Array = s.get("report", [])
		var money_ok := false
		for r in rep:
			if str(r).begins_with("钱袋：剩 %d 个铜子" % flow.money):
				money_ok = true
		if not money_ok:
			problems.append("%s：结尾清单里的钱与实际 %d 不符" % [where, flow.money])
		# 渡口挂了彩的人，结尾不能写「无恙」。
		var ferry: Dictionary = flow.results.get("ferry", {}).get("facts", {})
		for cid in COMPANIONS:
			if ferry.get("hurt_" + cid, false) and rep.has("%s：无恙" % flow.data.names[cid]):
				problems.append("%s：%s渡口挂了彩，结尾却写无恙" % [where, cid])
		for cid in flow.left_party:
			var found := false
			for r in rep:
				if str(r).begins_with(flow.data.names[cid] + "：永久离队"):
					found = true
			if not found:
				problems.append("%s：%s已离队，结尾清单没写" % [where, cid])


static func _record_leaf(flow, out: Dictionary) -> void:
	var c1: Dictionary = flow.camps.get("1", {})
	var c2: Dictionary = flow.camps.get("2", {})
	var med := {}
	for m in flow.meds:
		med[m["morning"]] = m["who"]
	var sig := "%s|%s|%s|%s|%s|%s|%s" % [flow.inn_choice, c1.get("target", ""), c1.get("act", "none"), med.get(1, ""),
		c2.get("target", ""), c2.get("act", "none"), med.get(2, "")]
	var falls := 0
	for k in flow.falls:
		falls += int(flow.falls[k])
	var wounded := 0
	for k in flow.wounds:
		if flow.wounds[k]:
			wounded += 1
	var life: int = flow.relations.size()
	var leaf := {
		"inn": flow.inn_choice, "camp1": c1.get("target", ""), "act1": c1.get("act", "none"), "med1": med.get(1, ""),
		"camp2": c2.get("target", ""), "act2": c2.get("act", "none"), "med2": med.get(2, ""),
		"slope": flow.results["slope"]["facts"]["outcome"], "ferry": flow.results["ferry"]["facts"]["outcome"],
		"slope_s": flow.results["slope"]["facts"]["duration"], "ferry_s": flow.results["ferry"]["facts"]["duration"],
		"falls": flow.falls.duplicate(), "left": flow.left_party.duplicate(), "money": flow.money,
		"spont": flow.spontaneous.duplicate(),
		"m": {"slope_won": 1 if flow.results["slope"]["facts"]["won"] else 0,
			"ferry_won": 1 if flow.results["ferry"]["facts"]["won"] else 0,
			"no_falls": -falls, "kept": -flow.left_party.size(), "money": flow.money,
			"bread_clear": 0 if flow._has_bread_debt() else 1, "no_life_debt": -life, "unwounded": -wounded},
	}
	out["leaves"][sig] = leaf


## 结果的「战斗相关」签名：同样的约定、买药与撤约，打出来的仗一样，只是对白不同。
static func battle_sig(leaf: Dictionary) -> String:
	return "%s|%s|%s|%s" % [leaf["act1"], leaf["med1"], leaf["act2"], leaf["med2"]]


## 找出「各方面都不输给其他所有路」的路线（应当没有）。
static func dominant_leaves(leaves: Dictionary) -> Array:
	var out := []
	var keys := leaves.keys()
	for a in keys:
		var ma: Dictionary = leaves[a]["m"]
		var beaten := false
		for b in keys:
			if a == b:
				continue
			var mb: Dictionary = leaves[b]["m"]
			for m in METRICS:
				if mb[m] > ma[m]:
					beaten = true
					break
			if beaten:
				break
		if not beaten:
			out.append(a)
	return out


static func format_result(res: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var leaves: Dictionary = res["leaves"]
	lines.append("# 全路径遍历结果")
	lines.append("")
	lines.append("- 访问的不同状态：%d；检查的画面：%d；走到结尾的不同路线：%d" % [res["visited"], res["screens"], leaves.size()])
	lines.append("- 跳过第一天与正常走法到达同一状态：%s" % ("是" if res["skip_ok"] else "否"))
	lines.append("- 发现的问题：%d" % res["problems"].size())
	var uniq := {}
	for p in res["problems"]:
		uniq[str(p)] = int(uniq.get(str(p), 0)) + 1
	for p in uniq.keys().slice(0, 60):
		lines.append("  - %s（%d 处）" % [p, uniq[p]])
	var dom := dominant_leaves(leaves)
	lines.append("- 各方面都不输给其他所有路的路线：%d 条%s" % [dom.size(), "" if dom.is_empty() else "：" + str(dom)])
	lines.append("")
	lines.append("## 按约定与买药合并后的对照表（对白不同、战斗相同的路线合为一行）")
	lines.append("")
	lines.append("| 第一夜 | 清晨一买药 | 第二夜 | 清晨二买药 | 石坡 | 渡口 | 倒下次数 | 永久离队 | 剩钱 | 面包账 | 欠命 | 收尾带伤 | 路线数 |")
	lines.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	var groups := {}
	for k in leaves:
		var sig := battle_sig(leaves[k])
		if not groups.has(sig):
			groups[sig] = {"leaf": leaves[k], "n": 0}
		groups[sig]["n"] += 1
	var sigs := groups.keys()
	sigs.sort()
	for sig in sigs:
		var l: Dictionary = groups[sig]["leaf"]
		var m: Dictionary = l["m"]
		lines.append("| %s | %s | %s | %s | %s %.0f秒 | %s %.0f秒 | %s | %s | %d | %s | %d | %d | %d |" % [
			l["act1"].trim_prefix("pact:"), l["med1"], l["act2"], l["med2"], l["slope"], l["slope_s"], l["ferry"], l["ferry_s"],
			_falls_text(l["falls"]), ",".join(l["left"]), l["money"], "清" if m["bread_clear"] == 1 else "欠",
			-m["no_life_debt"], -m["unwounded"], groups[sig]["n"]])
	return lines


static func _falls_text(falls: Dictionary) -> String:
	var parts := []
	for k in falls:
		parts.append("%s%d" % [k, falls[k]])
	return ",".join(parts) if not parts.is_empty() else "0"
