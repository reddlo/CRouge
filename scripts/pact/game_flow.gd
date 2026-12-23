extends RefCounted
## 一局的流程与状态：驿站 → 泥沟 → 余波 → 告示 → 篝火 → 清晨 → 石坡 → 余波 → 结尾清单。
## 画面版和文字版共用这一个类：都只调用 screen() 读当前画面、choose(i) 提交选项。
## 战斗由 PactBattle 按规则跑完，结果写回这里；画面版另建一份同样的战斗用于播放，确定性保证两者一致。

const GameData := preload("res://scripts/pact/game_data.gd")
const BottomLines := preload("res://scripts/pact/bottom_lines.gd")
const Report := preload("res://scripts/pact/battle_report.gd")
const Rules := preload("res://scripts/pact/pact_rules.gd")

const START_MONEY := 5
const MEDICINE_PRICE := 5
const DEBT_PAY := 5

var data
var seed := 0
var choices: Array = []  # 本局（重开后清零）的选项
var choices_all: Array = []  # 从新开起的全部选项（含重开），存档用

var stage := ""
var node_id := ""

# 本局状态
var money := START_MONEY
var debts: Array = []
var relations: Array = []
var held_pacts: Array = []  # 已立下的约定 id（按立约先后）
var spontaneous := {}  # 同伴 id → 自发约定 id
var wounds := {}  # 同伴 id → true：下一场带伤
var falls := {}  # 同伴 id → 本局倒下次数
var left_party: Array = []
var inn_choice := ""
var camp_target := ""
var camp_with: Array = []
var paid := false
var medicine := false
var tentative := {}  # {"pact": id, "pay_debt": bool}
var last_refusal := {}
var results := {}  # battle_id → {facts, report, log}

var _screen := {}


static func new_game(game_seed: int = 0, game_data = null):
	var f = load("res://scripts/pact/game_flow.gd").new()
	f.data = game_data if game_data != null else GameData.load_default()
	f.seed = game_seed
	f._reset()
	return f


func _reset() -> void:
	choices = []
	money = START_MONEY
	debts = []
	relations = []
	held_pacts = []
	spontaneous = {}
	wounds = {}
	falls = {}
	left_party = []
	inn_choice = ""
	camp_target = ""
	camp_with = []
	paid = false
	medicine = false
	tentative = {}
	last_refusal = {}
	results = {}
	_enter_node("inn", data.story["inn"]["start"])


## 对白里的数字用汉字写（0–99），读起来像人说的话。
static func cn_number(n: int) -> String:
	const D := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
	if n < 0 or n > 99:
		return str(n)
	if n < 10:
		return D[n]
	var tens := n / 10
	var ones := n % 10
	return ("" if tens == 1 else D[tens]) + "十" + ("" if ones == 0 else D[ones])


## 当前画面：{kind, title, lines:[{who,name,text}], options:[文字], card, refusal, log, report, battle}
func screen() -> Dictionary:
	return _screen


## 提交选项（从 0 开始）。成功返回空串；无效时返回提示，进度不变。
func choose(index: int) -> String:
	var opts: Array = _screen.get("_raw_options", [])
	if index < 0 or index >= opts.size():
		return "没有这个选项：请输入 1 到 %d 之间的编号。" % opts.size()
	choices.append(index)
	choices_all.append(index)
	_apply(opts[index])
	return ""


## 按选项序列从头重放（存档读取用）。返回第一个无效选项的提示，没有则空串。
func replay(seq: Array) -> String:
	choices_all = []
	_reset()
	for i in seq:
		var err := choose(int(i))
		if err != "":
			return err
	return ""


func current_battle_id() -> String:
	return str(_screen.get("battle", ""))


## 按当前状态新建一场战斗（画面版播放用，与 choose 时内部结算的那场完全相同）。
func make_battle(battle_id: String):
	var pact_ids := held_pacts.duplicate() if battle_id == "slope" else []
	return data.build_battle(battle_id, pact_ids, debts, wounds, left_party)


# ---------------------------------------------------------------- 内部：画面构造

func _line(entry: Array, facts: Dictionary = {}) -> Dictionary:
	var who: String = entry[0]
	var name := ""
	if who == "hero":
		name = "你"
	elif who != "":
		name = data.names.get(who, who)
	var text: String = entry[1]
	for k in facts:
		var v = facts[k]
		text = text.replace("{%s}" % k, cn_number(v) if typeof(v) == TYPE_INT else str(v))
	return {"who": who, "name": name, "text": text}


func _set_screen(kind: String, title: String, lines: Array, raw_options: Array, extra: Dictionary = {}) -> void:
	var s := {"kind": kind, "title": title, "lines": lines, "_raw_options": raw_options,
		"options": raw_options.map(func(o): return o["text"]), "card": null, "refusal": null}
	s.merge(extra, true)
	_screen = s


func _enter_node(where: String, nid: String) -> void:
	stage = where
	node_id = nid
	var node: Dictionary = _nodes(where)[nid]
	var lines := []
	for l in node.get("lines", []):
		lines.append(_line(l))
	var extra := {}
	if node.get("refusal", false) and not last_refusal.is_empty():
		extra["refusal"] = {"who": last_refusal["who"], "name": data.names[last_refusal["who"]],
			"text": _refusal_text(last_refusal)}
	if node.get("card", false):
		if node.has("pact"):
			tentative = {"pact": node["pact"], "pay_debt": false}
		extra["card"] = {"text": data.card_text(tentative["pact"]), "speaker": data.names[data.pacts[tentative["pact"]]["speaker"]],
			"line": data.pacts[tentative["pact"]]["line"]}
	var title: String = data.story["inn"]["title"] if where == "inn" else data.story["campfire"]["title"]
	_set_screen("story" if where == "inn" else "camp", title, lines, node["options"], extra)


func _refusal_text(r: Dictionary) -> String:
	if r["line"] == "full":
		return "%s：%s" % [data.names[r["who"]], data.story["campfire"]["refusal_full"]]
	return "触犯%s的底线：%s" % [data.names[r["who"]], data.bottom_line_text(r["who"], r["line"])]


func _nodes(where: String) -> Dictionary:
	return data.story["inn"]["nodes"] if where == "inn" else data.story["campfire"]["nodes"]


func _camp_start() -> String:
	for t in data.story["campfire"]["targets"]:
		if t["id"] == camp_target:
			return t["start"]
	return ""


func _beats_lines(section: String, facts: Dictionary, apply_effects: bool) -> Array:
	var lines := []
	for beat in data.story[section]["beats"]:
		for v in beat["variants"]:
			if _cond_ok(v.get("if", {}), facts):
				for l in v.get("lines", []):
					lines.append(_line(l, facts))
				if apply_effects and v.has("spontaneous"):
					_add_spontaneous(v["spontaneous"])
				break
	return lines


static func _cond_ok(cond: Dictionary, facts: Dictionary) -> bool:
	for k in cond:
		var key: String = k
		if key.ends_with(">"):
			if not (float(facts.get(key.trim_suffix(">"), 0)) > float(cond[k])):
				return false
		elif key.ends_with("<"):
			if not (float(facts.get(key.trim_suffix("<"), 0)) < float(cond[k])):
				return false
		else:
			var have = facts.get(key, null)
			if typeof(cond[k]) == TYPE_BOOL:
				if bool(have if have != null else false) != cond[k]:
					return false
			elif str(have) != str(cond[k]):
				return false
	return true


func run_facts() -> Dictionary:
	var f := {"pact": held_pacts[0] if not held_pacts.is_empty() else "none", "camp": camp_target, "paid": paid,
		"medicine": medicine, "inn": inn_choice, "vani_talked": camp_with.has("vani"), "money": money}
	for cid in ["vani", "monk", "xiaoke"]:
		f["wound_" + cid] = wounds.get(cid, false)
	return f


func _facts_with(battle_id: String) -> Dictionary:
	var f := run_facts()
	if results.has(battle_id):
		f.merge(results[battle_id]["facts"], true)
	f["monk_unanswered"] = int(f.get("hits_monk", 0)) - int(f.get("fired_kid_stab", 0))
	return f


# ---------------------------------------------------------------- 内部：推进

func _apply(opt: Dictionary) -> void:
	if opt.has("set"):
		inn_choice = str(opt["set"].get("inn", inn_choice))
	if opt.has("stage"):
		_goto_stage(opt["stage"])
		return
	if stage == "inn":
		if opt.get("next", false):
			debts = [{"debtor": "xiaoke", "creditor": "monk", "what": "一块面包"}]
			_goto_stage("ditch_battle")
		else:
			_enter_node("inn", opt["goto"])
		return
	if stage == "pick":
		var t: Dictionary = opt["target"]
		camp_target = t["id"]
		camp_with = t["with"]
		_enter_node("camp", t["start"])
		return
	if stage == "camp":
		_apply_camp(opt)


func _apply_camp(opt: Dictionary) -> void:
	if opt.get("end", false) and _nodes("camp")[node_id].get("end", false):
		_goto_stage("morning")
		return
	if opt.get("confirm", false):
		_confirm_tentative()
		_goto_stage("morning")
		return
	if opt.get("retract", false):
		tentative = {}
	if opt.has("propose"):
		var prop: Dictionary = opt["propose"]
		var res := _check(prop)
		if res.is_empty():
			last_refusal = {}
			if prop.has("pact"):
				tentative = {"pact": prop["pact"], "pay_debt": prop.get("pay_debt", false)}
			_enter_node("camp", opt["accepted"])
		else:
			last_refusal = res
			_enter_node("camp", opt["refused"])
		return
	_enter_node("camp", opt["goto"])


func _check(prop: Dictionary) -> Dictionary:
	var proposal := {}
	var test_debts := debts.duplicate(true)
	if prop.has("pact"):
		proposal["pact"] = data.make_pact(prop["pact"])
		if prop.get("pay_debt", false):
			test_debts = test_debts.filter(func(d): return not (d["debtor"] == "xiaoke" and d["creditor"] == "monk"))
	else:
		proposal = prop.duplicate()
	var counts := {}
	for pid in held_pacts:
		var sp: String = data.pacts[pid]["speaker"]
		counts[sp] = int(counts.get(sp, 0)) + 1
	return BottomLines.check(proposal, data.party["companions"], test_debts, counts)


func _confirm_tentative() -> void:
	if tentative.is_empty():
		return
	if tentative.get("pay_debt", false):
		money -= DEBT_PAY
		paid = true
		debts = debts.filter(func(d): return not (d["debtor"] == "xiaoke" and d["creditor"] == "monk"))
	held_pacts.append(tentative["pact"])
	tentative = {}


func _add_spontaneous(pact_id: String) -> void:
	var sp: String = data.pacts[pact_id]["speaker"]
	if spontaneous.has(sp) or left_party.has(sp):
		return
	spontaneous[sp] = pact_id
	held_pacts.append(pact_id)


func _goto_stage(next: String) -> void:
	stage = next
	var cont := [{"text": "继续"}]
	match next:
		"ditch_battle":
			var intro := []
			for l in data.story["ditch_intro"]["lines"]:
				intro.append(_line(l))
			_set_screen("battle", data.story["ditch_intro"]["title"], intro,
				[{"text": "观看战斗", "stage": "ditch_report"}], {"battle": "ditch"})
		"ditch_report", "slope_report":
			var bid := "ditch" if next == "ditch_report" else "slope"
			_resolve_battle(bid)
			var after := "ditch_after" if bid == "ditch" else "slope_after"
			_set_screen("report", "战后清单 · %s" % data.battles[bid]["name"], [],
				[{"text": "继续", "stage": after}], {"report": results[bid]["report"], "log": results[bid]["log"]})
		"ditch_after":
			_set_screen("story", data.story["ditch_aftermath"]["title"],
				_beats_lines("ditch_aftermath", _facts_with("ditch"), true), [{"text": "继续", "stage": "notice"}])
		"notice":
			_set_screen("story", data.story["notice"]["title"],
				_beats_lines("notice", _facts_with("ditch"), false), [{"text": "去篝火边", "stage": "pick"}])
		"pick":
			var lines := []
			for l in data.story["campfire"]["intro"]:
				lines.append(_line(l))
			var opts := []
			for t in data.story["campfire"]["targets"]:
				opts.append({"text": t["label"], "target": t})
			_set_screen("pick", data.story["campfire"]["title"], lines, opts)
		"morning":
			if money >= MEDICINE_PRICE and wounds.get("xiaoke", false):
				money -= MEDICINE_PRICE
				medicine = true
				wounds.erase("xiaoke")
			_set_screen("story", data.story["morning"]["title"],
				_beats_lines("morning", run_facts(), false), [{"text": "上坡", "stage": "slope_battle"}])
		"slope_battle":
			_set_screen("battle", "第 2 天 · 石坡", [_line(["", "【告示】坡上有四名弓手，专射场上生命最少的人。藏起来的人不算。"])],
				[{"text": "观看战斗", "stage": "slope_report"}], {"battle": "slope"})
		"slope_after":
			_set_screen("story", data.story["slope_aftermath"]["title"],
				_beats_lines("slope_aftermath", _facts_with("slope"), true), [{"text": "看结尾清单", "stage": "summary"}])
		"summary":
			var lines := _beats_lines("ending", _facts_with("slope"), false)
			_set_screen("summary", data.story["ending"]["title"], lines,
				[{"text": "重开一局", "stage": "restart"}], {"report": summary_lines()})
		"restart":
			_reset()
		_:
			push_error("未知的流程阶段：%s" % next)


func _resolve_battle(bid: String) -> void:
	var b = make_battle(bid)
	b.run_to_end()
	var log_lines: Array[String] = []
	for ev in b.events:
		var s := Report.format_event(ev, b, data.names)
		if s != "":
			log_lines.append(s)
	results[bid] = {"facts": Report.facts(b), "report": Report.report_lines(b, data), "log": log_lines}
	_apply_battle_aftermath(b)


## 战后按 3.5 规则结算伤势与附言。
func _apply_battle_aftermath(b) -> void:
	for ev in b.events:
		if ev["type"] == "rider" and ev["rider"] == "debt_life":
			relations.append({"type": "debt_life", "debtor": ev["debtor"], "creditor": ev["creditor"]})
	wounds = next_wounds(b, debts)
	for u in b.allies():
		if u.down:
			falls[u.id] = int(falls.get(u.id, 0)) + 1
			if falls[u.id] >= 2 and not left_party.has(u.id):
				left_party.append(u.id)
				wounds.erase(u.id)


## 伤势规则（3.5）：倒下或濒死过 → 次日带伤；挂彩过 → 有治疗者且不欠他账就包好，否则带伤。
static func next_wounds(b, debt_list: Array) -> Dictionary:
	var w := {}
	var healer = null
	for u in b.allies():
		if u.kind == "healer" and not u.down:
			healer = u
	for u in b.allies():
		if u.down or u.near_death_seen:
			w[u.id] = true
		elif u.hurt_seen:
			var owes := false
			if healer != null:
				for d in debt_list:
					if d["debtor"] == u.id and d["creditor"] == healer.id:
						owes = true
			if healer == null or owes:
				w[u.id] = true
	return w


## 结尾清单（只列玩家此刻能知道的事）。
func summary_lines() -> Array[String]:
	var out: Array[String] = []
	if results.has("slope"):
		out.append("石坡：%s，用时 %.1f 秒" % [results["slope"]["facts"]["outcome"], results["slope"]["facts"]["duration"]])
	for cid in ["vani", "monk", "xiaoke"]:
		var st := "无恙"
		if left_party.has(cid):
			st = "永久离队"
		elif results.has("slope") and results["slope"]["facts"].get("down_" + cid, false):
			st = "重伤（明日带伤）"
		elif wounds.get(cid, false):
			st = "明日带伤"
		out.append("%s：%s" % [data.names[cid], st])
	for pid in held_pacts:
		var tag := "（自发）" if spontaneous.values().has(pid) else ""
		out.append("约定%s：%s「%s」" % [tag, data.names[data.pacts[pid]["speaker"]], data.pacts[pid]["line"]])
	for r in relations:
		out.append("欠命：%s欠%s一条命" % [data.names[r["debtor"]], data.names[r["creditor"]]])
	if debts.is_empty():
		out.append("账：小柯和修士的面包账已清")
	else:
		for d in debts:
			out.append("账：%s欠%s%s" % [data.names[d["debtor"]], data.names[d["creditor"]], d["what"]])
	out.append("钱袋：%d 个铜子%s" % [money, "（买了金疮药）" if medicine else ("（还了面包钱）" if paid else "")])
	return out


## 画面侧栏与文字版都能看到的公开信息：同伴职能与底线、已立约定、钱、账与欠命。
func public_status() -> Array[String]:
	var out: Array[String] = []
	for c in data.party["companions"]:
		var bl: Array = c["bottom_lines"].map(func(b): return b["text"])
		out.append("%s（%s）底线：%s" % [c["name"], c["role"], "；".join(bl)])
	for pid in held_pacts:
		out.append("约定：" + data.card_text(pid))
	out.append("钱袋：%d 个铜子" % money)
	for d in debts:
		out.append("账：%s欠%s%s" % [data.names[d["debtor"]], data.names[d["creditor"]], d["what"]])
	for r in relations:
		out.append("欠命：%s欠%s一条命" % [data.names[r["debtor"]], data.names[r["creditor"]]])
	for cid in wounds:
		if wounds[cid]:
			out.append("%s带伤" % data.names[cid])
	return out
