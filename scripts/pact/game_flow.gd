extends RefCounted
## 一局的流程与状态（v0.2）：
## 驿站 → 泥沟 → 余波 → 告示 → 第一夜 → 清晨 → 石坡 → 余波 → 告示 → 第二夜 → 清晨 → 渡口 → 余波 → 结尾。
## 画面版和文字版共用这一个类：都只调用 screen() 读当前画面、choose(i) 提交选项。
## 战斗由 PactBattle 按规则跑完，结果写回这里；画面版另建一份同样的战斗用于播放，确定性保证两者一致。
## 对白里凡是伤势、人数、次数、钱、在场的人，都由这里给出的 facts 决定。

const GameData := preload("res://scripts/pact/game_data.gd")
const BottomLines := preload("res://scripts/pact/bottom_lines.gd")
const Report := preload("res://scripts/pact/battle_report.gd")
const Rules := preload("res://scripts/pact/pact_rules.gd")

const START_MONEY := 5
## 金疮药一贴 4 个铜子；修士四个铜子买两块面包，所以一块面包的账是 2 个铜子。
const MEDICINE_PRICE := 4
const DEBT_PRICE := 2
const COMPANIONS := ["vani", "monk", "xiaoke"]
const BATTLE_ORDER := ["ditch", "slope", "ferry"]
const BREAD_DEBT := {"debtor": "xiaoke", "creditor": "monk", "what": "一块面包（2 个铜子）"}

var data
var seed := 0
var choices: Array = []  # 本局（重开后清零）的选项
var choices_all: Array = []  # 从新开起的全部选项（含重开），存档用

var stage := ""
var node_id := ""
var night := 0

# 本局状态
var money := START_MONEY
var debts: Array = []
var relations: Array = []  # [{type:"debt_life", debtor, creditor}]
var held_pacts: Array = []  # 已立下、仍有效的约定 id（按立约先后）
var spontaneous := {}  # 同伴 id → 自发约定 id（每人每局一次）
var wounds := {}  # 同伴 id → true：下一场带伤
## 只因欠治疗者的账才没被包扎的带伤者（挂彩，未濒死、未倒下）。账一清，治疗者当晚就给包好。
var debt_wounds: Array = []
var falls := {}  # 同伴 id → 本局倒下次数
var left_party: Array = []
var inn_choice := ""
var skipped_day1 := false
var camps := {}  # "1"/"2" → {target, with, act, pact}
var paid_night := 0
var meds: Array = []  # [{morning, who}]
var tentative := {}  # {"pact": id, "pay_debt": bool} 或 {"revoke": id}
var last_refusal := {}
var results := {}  # battle_id → {facts, report, log}

var _screen := {}


static func new_game(game_seed: int = 0, game_data = null):
	var f = load("res://scripts/pact/game_flow.gd").new()
	f.data = game_data if game_data != null else GameData.load_default()
	f.seed = game_seed
	f._reset(false)
	return f


func _reset(skip_day1: bool) -> void:
	choices = []
	night = 0
	money = START_MONEY
	debts = []
	relations = []
	held_pacts = []
	spontaneous = {}
	wounds = {}
	debt_wounds = []
	falls = {}
	left_party = []
	inn_choice = ""
	skipped_day1 = skip_day1
	camps = {}
	paid_night = 0
	meds = []
	tentative = {}
	last_refusal = {}
	results = {}
	if skip_day1:
		_goto_stage("skip_inn")
	else:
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
	_reset(false)
	for i in seq:
		var err := choose(int(i))
		if err != "":
			return err
	return ""


func current_battle_id() -> String:
	return str(_screen.get("battle", ""))


func present(cid: String) -> bool:
	return not left_party.has(cid)


## 按当前状态新建一场战斗（画面版播放用，与 choose 时内部结算的那场完全相同）。
func make_battle(battle_id: String):
	var pact_ids := [] if battle_id == "ditch" else held_pacts.duplicate()
	return data.build_battle(battle_id, pact_ids, debts, wounds, left_party, relations)


# ---------------------------------------------------------------- facts：对白条件与模板只从这里取数

func all_facts(current_battle := "") -> Dictionary:
	var f := {"inn": inn_choice, "skipped": skipped_day1, "money": money, "night": night,
		"paid": paid_night > 0, "paid_night": paid_night, "debt_bread": _has_bread_debt(),
		"pact1": "none", "pact2": "none", "act2": "none", "camp1": "", "camp2": ""}
	for k in camps:
		var c: Dictionary = camps[k]
		f["camp" + k] = c.get("target", "")
		f["pact" + k] = c.get("pact", "none")
		if k == "2":
			f["act2"] = c.get("act", "none")
		for cid in c.get("with", []):
			f["with%s_%s" % [k, cid]] = true
	f["pact"] = f["pact1"]
	f["vani_talked"] = f.get("with1_vani", false)
	for pid in held_pacts:
		f["held_" + pid] = true
	for cid in spontaneous:
		f["spont_" + cid] = spontaneous[cid]
	for cid in COMPANIONS + ["hero"]:
		f["wound_" + cid] = wounds.get(cid, false)
		f["falls_" + cid] = int(falls.get(cid, 0))
		f["left_" + cid] = left_party.has(cid)
		f["present_" + cid] = not left_party.has(cid)
		f["name_" + cid] = data.names[cid]
	for m in meds:
		f["med%d" % m["morning"]] = m["who"]
		f["med_" + m["who"]] = true
		f["med_name%d" % m["morning"]] = data.names[m["who"]]
	for r in relations:
		f["life_%s_%s" % [r["debtor"], r["creditor"]]] = true
	f["wounded_list"] = _names_where(func(cid): return wounds.get(cid, false) and present(cid))
	for bid in results:
		var bf: Dictionary = results[bid]["facts"]
		for k in bf:
			f["%s_%s" % [bid, k]] = bf[k]
	if current_battle != "" and results.has(current_battle):
		var cur: Dictionary = results[current_battle]["facts"]
		f.merge(cur, true)
		f["injured_list"] = _names_where(func(cid): return cur.get("hurt_" + cid, false) and not cur.get("down_" + cid, false))
		# 「挂彩」是这一仗里跌破过一半；「带伤」是战后仍有伤。挂了彩、战后又包好的，列在这里。
		f["treated_list"] = _names_where(func(cid): return cur.get("hurt_" + cid, false) and not cur.get("down_" + cid, false) and not wounds.get(cid, false))
		f["down_list"] = _names_where(func(cid): return cur.get("down_" + cid, false))
		f["monk_unanswered"] = int(cur.get("hits_monk", 0)) - int(cur.get("fired_kid_stab", 0))
	return f


func _names_where(pred: Callable) -> String:
	var out := []
	for cid in ["hero"] + COMPANIONS:
		if pred.call(cid):
			out.append(data.names[cid])
	return "、".join(out)


func _healer_present(b) -> bool:
	for u in b.allies():
		if u.kind == "healer" and not u.down:
			return true
	return false


func _has_bread_debt() -> bool:
	for d in debts:
		if d["debtor"] == "xiaoke" and d["creditor"] == "monk":
			return true
	return false


# ---------------------------------------------------------------- 画面构造

func _line(entry: Array, facts: Dictionary) -> Dictionary:
	var who: String = entry[0]
	var name := ""
	if who == "hero":
		name = "你"
	elif who != "":
		name = data.names.get(who, who)
	var text: String = entry[1]
	if text.contains("{"):
		for k in facts:
			var v = facts[k]
			text = text.replace("{%s}" % k, cn_number(v) if typeof(v) == TYPE_INT else str(v))
	return {"who": who, "name": name, "text": text}


## 展开对白：每项可以是 [说话人, 文字]，也可以是 {"if": 条件, "lines": [...], "else": [...]}。
## 说话人已经离队的行会被略过。
func _lines(list: Array, facts: Dictionary) -> Array:
	var out := []
	for item in list:
		if typeof(item) == TYPE_DICTIONARY:
			if _cond_ok(item.get("if", {}), facts):
				out.append_array(_lines(item.get("lines", []), facts))
			else:
				out.append_array(_lines(item.get("else", []), facts))
		else:
			var who: String = item[0]
			if COMPANIONS.has(who) and not present(who):
				continue
			out.append(_line(item, facts))
	return out


func _options(list: Array, facts: Dictionary) -> Array:
	return list.filter(func(o): return _cond_ok(o.get("if", {}), facts))


func _set_screen(kind: String, title: String, lines: Array, raw_options: Array, extra: Dictionary = {}) -> void:
	var s := {"kind": kind, "title": title, "lines": lines, "_raw_options": raw_options,
		"options": raw_options.map(func(o): return o["text"]), "card": null, "refusal": null}
	s.merge(extra, true)
	_screen = s


func _camp_section() -> Dictionary:
	return data.story["campfire%d" % night]


func _nodes(where: String) -> Dictionary:
	return data.story["inn"]["nodes"] if where == "inn" else _camp_section()["nodes"]


func _enter_node(where: String, nid: String) -> void:
	stage = where
	node_id = nid
	var node: Dictionary = _nodes(where)[nid]
	var facts := all_facts()
	var extra := {}
	if node.get("refusal", false) and not last_refusal.is_empty():
		extra["refusal"] = {"who": last_refusal["who"], "name": data.names.get(last_refusal["who"], "你"),
			"text": _refusal_text(last_refusal)}
	if node.get("card", false):
		if node.has("pact"):
			tentative = {"pact": node["pact"], "pay_debt": false}
		extra["card"] = _card_for(tentative)
	var title: String = data.story["inn"]["title"] if where == "inn" else _camp_section()["title"]
	var opts := _options(node["options"], facts)
	_set_screen("story" if where == "inn" else "camp", title, _lines(node.get("lines", []), facts), opts, extra)


func _card_for(t: Dictionary) -> Dictionary:
	if t.has("revoke"):
		var pid: String = t["revoke"]
		var also: Array = data.pacts[pid].get("revoke_with", []).filter(func(x): return held_pacts.has(x))
		var text := "撤回这一句。%s" % data.card_text(pid)
		for a in also:
			text += "\n连带撤回：%s" % data.card_text(a)
		return {"text": text, "speaker": data.names[data.pacts[pid]["speaker"]], "line": data.pacts[pid]["line"], "revoke": true}
	var p: String = t["pact"]
	var text: String = data.card_text(p)
	if t.get("replace", "") != "":
		text = "换掉一句。原来：%s\n改成：%s" % [data.card_text(t["replace"]), text]
	if t.get("pay_debt", false):
		text += "\n代价：先花 %d 个铜子还清面包账（钱袋剩 %d，就不够买 %d 个铜子的金疮药了）。" % [DEBT_PRICE, money - DEBT_PRICE, MEDICINE_PRICE]
		if debt_wounds.has("xiaoke"):
			text += "\n账清之后，修士当晚就给小柯把伤包好，他明天不带伤上场。"
	return {"text": text, "speaker": data.names[data.pacts[p]["speaker"]], "line": data.pacts[p]["line"]}


func _refusal_text(r: Dictionary) -> String:
	var who: String = data.names.get(r["who"], "你")
	match r["line"]:
		"full":
			return "%s已经记着两句话了，记不住更多。" % who
		"poor":
			return "钱不够：还账要 %d 个铜子，钱袋里只有 %d 个。" % [DEBT_PRICE, money]
		"said":
			return "%s说过的话还作数：「%s」" % [who, data.pacts[r["pact"]]["line"]]
	return "触犯%s的底线：%s" % [who, data.bottom_line_text(r["who"], r["line"])]


func _beats_lines(section: String, facts: Dictionary, apply_effects: bool) -> Array:
	var lines := []
	for beat in data.story[section]["beats"]:
		for v in beat["variants"]:
			if _cond_ok(v.get("if", {}), facts):
				lines.append_array(_lines(v.get("lines", []), facts))
				if apply_effects and v.has("spontaneous"):
					_add_spontaneous(v["spontaneous"])
				break
	return lines


## 条件：键以 > 或 < 结尾按数值比较；布尔按真假；其余按字符串相等。所有键都满足才算。
static func _cond_ok(cond: Dictionary, facts: Dictionary) -> bool:
	for k in cond:
		var key: String = k
		if key.ends_with(">"):
			if not (float(facts.get(key.trim_suffix(">"), 0)) > float(cond[k])):
				return false
		elif key.ends_with("<"):
			if not (float(facts.get(key.trim_suffix("<"), 0)) < float(cond[k])):
				return false
		elif key.ends_with("!"):
			if str(facts.get(key.trim_suffix("!"), "")) == str(cond[k]):
				return false
		else:
			var have = facts.get(key, null)
			if typeof(cond[k]) == TYPE_BOOL:
				if bool(have if have != null else false) != cond[k]:
					return false
			elif typeof(cond[k]) == TYPE_INT or typeof(cond[k]) == TYPE_FLOAT:
				if have == null or not (typeof(have) in [TYPE_INT, TYPE_FLOAT]) or float(have) != float(cond[k]):
					return false
			elif str(have) != str(cond[k]):
				return false
	return true


# ---------------------------------------------------------------- 推进

func _apply(opt: Dictionary) -> void:
	if opt.has("set"):
		inn_choice = str(opt["set"].get("inn", inn_choice))
	if opt.has("buy"):
		_buy_medicine(opt["buy"])
		_goto_stage(stage)
		return
	if opt.has("stage"):
		_goto_stage(opt["stage"])
		return
	match stage:
		"inn":
			if opt.get("next", false):
				debts = [BREAD_DEBT.duplicate()]
				_goto_stage("ditch_battle")
			else:
				_enter_node("inn", opt["goto"])
		"skip_inn":
			debts = [BREAD_DEBT.duplicate()]
			_resolve_battle("ditch")
			_goto_stage("skip_recap")
		"pick":
			var t: Dictionary = opt["target"]
			camps[str(night)] = {"target": t["id"], "with": t["with"], "act": "none", "pact": "none", "hub": t.get("hub", t["start"])}
			_enter_node("camp", t["start"])
		"camp":
			_apply_camp(opt)


func _apply_camp(opt: Dictionary) -> void:
	if opt.get("end", false):
		_goto_stage("morning%d" % night)
		return
	if opt.get("confirm", false):
		_confirm_tentative()
		_goto_stage("morning%d" % night)
		return
	if opt.get("retract", false):
		tentative = {}
	if opt.has("propose"):
		var prop: Dictionary = opt["propose"]
		var res := _check(prop)
		if res.is_empty():
			last_refusal = {}
			if prop.has("pact"):
				tentative = {"pact": prop["pact"], "pay_debt": prop.get("pay_debt", false), "replace": prop.get("replace", "")}
			elif prop.has("revoke"):
				tentative = {"revoke": prop["revoke"]}
			_enter_node("camp", _resolve_goto(opt["accepted"]))
		else:
			last_refusal = res
			var by: Dictionary = opt.get("refused_by", {})
			_enter_node("camp", _resolve_goto(by.get(res["line"], opt["refused"])))
		return
	_enter_node("camp", _resolve_goto(opt["goto"]))


## 「@hub」表示回到当前谈话对象的主选单。
func _resolve_goto(nid: String) -> String:
	if nid == "@hub":
		return camps[str(night)].get("hub", "")
	return nid


func _check(prop: Dictionary) -> Dictionary:
	var proposal := {}
	var test_debts := debts.duplicate(true)
	if prop.has("pact"):
		proposal["pact"] = data.make_pact(prop["pact"])
		if prop.get("pay_debt", false):
			proposal["pay_debt"] = true
			test_debts = test_debts.filter(func(d): return not (d["debtor"] == "xiaoke" and d["creditor"] == "monk"))
	elif prop.has("revoke"):
		proposal["revoke"] = data.make_pact(prop["revoke"])
	else:
		proposal = prop.duplicate()
	# 换一句：先看旧的那句能不能撤（说出口的自发约定，守「不说谎」的人不撤），再按换掉之后的格数与说过的话检查新的。
	var held_now := held_pacts.duplicate()
	if prop.get("replace", "") != "":
		var rev := _check({"revoke": prop["replace"]})
		if not rev.is_empty():
			return rev
		held_now.erase(prop["replace"])
	var counts := {}
	var held_objs := []
	for pid in held_now:
		var sp: String = data.pacts[pid]["speaker"]
		counts[sp] = int(counts.get(sp, 0)) + 1
		held_objs.append(data.make_pact(pid))
	var ctx := {"lied": inn_choice == "cover", "money": money, "debt_price": DEBT_PRICE, "held": held_objs,
		"spontaneous": spontaneous.values(), "held_ids": held_now}
	return BottomLines.check(proposal, data.party["companions"], test_debts, counts, ctx)


func _confirm_tentative() -> void:
	if tentative.is_empty():
		return
	var c: Dictionary = camps[str(night)]
	if tentative.has("revoke"):
		var pid: String = tentative["revoke"]
		held_pacts.erase(pid)
		for a in data.pacts[pid].get("revoke_with", []):
			held_pacts.erase(a)
		c["act"] = "revoke:" + pid
	else:
		if tentative.get("pay_debt", false):
			money -= DEBT_PRICE
			paid_night = night
			debts = debts.filter(func(d): return not (d["debtor"] == "xiaoke" and d["creditor"] == "monk"))
			# 账清了，修士当晚就给小柯把伤包好（只限因欠账才没包的挂彩）。
			if debt_wounds.has("xiaoke"):
				wounds.erase("xiaoke")
				debt_wounds.erase("xiaoke")
		var old: String = tentative.get("replace", "")
		if old != "":
			held_pacts.erase(old)
			for a in data.pacts[old].get("revoke_with", []):
				held_pacts.erase(a)
		held_pacts.append(tentative["pact"])
		c["act"] = ("swap:%s>" % old if old != "" else "pact:") + tentative["pact"]
		c["pact"] = tentative["pact"]
	tentative = {}


func _add_spontaneous(pact_id: String) -> void:
	var sp: String = data.pacts[pact_id]["speaker"]
	if spontaneous.has(sp) or left_party.has(sp) or held_pacts.has(pact_id):
		return
	var count := held_pacts.filter(func(pid): return data.pacts[pid]["speaker"] == sp).size()
	if count >= Rules.MAX_PACTS_PER_COMPANION:
		return
	spontaneous[sp] = pact_id
	held_pacts.append(pact_id)


func _buy_medicine(cid: String) -> void:
	if money < MEDICINE_PRICE or not wounds.get(cid, false):
		return
	money -= MEDICINE_PRICE
	wounds.erase(cid)
	meds.append({"morning": night, "who": cid})


func _morning_options(next_stage: String) -> Array:
	var opts := []
	if money >= MEDICINE_PRICE:
		for cid in ["hero"] + COMPANIONS:
			if wounds.get(cid, false) and present(cid):
				var nm: String = data.names[cid]
				opts.append({"text": "花 %d 个铜子，给%s敷金疮药（%s就不带伤上场；钱袋剩 %d）" % [MEDICINE_PRICE, nm, nm, money - MEDICINE_PRICE], "buy": cid})
	var keep := "上路（钱袋里有 %d 个铜子）" % money
	if not opts.is_empty():
		keep = "不买药，上路（钱袋留着 %d 个铜子）" % money
	opts.append({"text": keep, "stage": next_stage})
	return opts


func _goto_stage(next: String) -> void:
	stage = next
	node_id = ""
	match next:
		"ditch_battle":
			_set_screen("battle", data.story["ditch_intro"]["title"], _lines(data.story["ditch_intro"]["lines"], all_facts()),
				[{"text": "观看战斗", "stage": "ditch_report"}], {"battle": "ditch"})
		"ditch_report", "slope_report", "ferry_report":
			var bid := next.trim_suffix("_report")
			_resolve_battle(bid)
			_set_screen("report", "战后清单 · %s" % data.battles[bid]["name"], [],
				[{"text": "继续", "stage": bid + "_after"}], {"report": results[bid]["report"], "log": results[bid]["log"]})
		"ditch_after":
			_set_screen("story", data.story["ditch_aftermath"]["title"],
				_beats_lines("ditch_aftermath", all_facts("ditch"), true), [{"text": "继续", "stage": "notice1"}])
		"skip_inn":
			var sk: Dictionary = data.story["skip"]
			var opts := []
			for o in data.story["inn"]["nodes"]["inn0"]["options"]:
				opts.append({"text": o["text"], "set": o["set"]})
			_set_screen("story", sk["title"], _lines(sk["lines"], all_facts()), opts)
		"skip_recap":
			var sk2: Dictionary = data.story["skip"]
			var f := all_facts("ditch")
			var inn_node: String = {"return": "inn_return", "cover": "inn_cover", "silent": "inn_silent"}[inn_choice]
			var lines := _lines(data.story["inn"]["nodes"][inn_node]["lines"], f)
			lines.append_array(_lines(sk2["recap"], f))
			lines.append_array(_beats_lines("ditch_aftermath", f, true))
			_set_screen("story", sk2["recap_title"], lines, [{"text": "继续", "stage": "notice1"}],
				{"report": results["ditch"]["report"]})
		"notice1", "notice2":
			_set_screen("story", data.story[next]["title"], _beats_lines(next, all_facts(), false),
				[{"text": "去篝火边", "stage": "pick" + next.right(1)}])
		"pick1", "pick2":
			night = int(next.right(1))
			stage = "pick"
			var sec := _camp_section()
			var lines := _lines(sec["intro"], all_facts())
			if sec.has("openers"):
				lines.append_array(_beats_lines_from(sec["openers"], all_facts(), true))
			var opts := []
			for t in sec["targets"]:
				if t["with"].all(func(cid): return present(cid)):
					opts.append({"text": t["label"], "target": t})
			_set_screen("pick", sec["title"], lines, opts)
		"morning1", "morning2":
			var nxt := "slope_battle" if next == "morning1" else "ferry_battle"
			_set_screen("story", data.story[next]["title"], _beats_lines(next, all_facts(), false), _morning_options(nxt))
		"slope_battle", "ferry_battle":
			var bid2 := next.trim_suffix("_battle")
			var sec2: Dictionary = data.story[bid2 + "_intro"]
			_set_screen("battle", sec2["title"], _lines(sec2["lines"], all_facts()),
				[{"text": "观看战斗", "stage": bid2 + "_report"}], {"battle": bid2})
		"slope_after":
			_set_screen("story", data.story["slope_aftermath"]["title"],
				_beats_lines("slope_aftermath", all_facts("slope"), true), [{"text": "继续", "stage": "notice2"}])
		"ferry_after":
			_set_screen("story", data.story["ferry_aftermath"]["title"],
				_beats_lines("ferry_aftermath", all_facts("ferry"), true), [{"text": "看结尾清单", "stage": "summary"}])
		"summary":
			var lines2 := _beats_lines("ending", all_facts("ferry"), false)
			_set_screen("summary", data.story["ending"]["title"], lines2,
				[{"text": "重开一局（从第一天开始）", "stage": "restart"}, {"text": "重开一局（跳过第一天，只重选面包那一句）", "stage": "restart_skip"}],
				{"report": summary_lines()})
		"restart":
			_reset(false)
		"restart_skip":
			_reset(true)
		_:
			push_error("未知的流程阶段：%s" % next)


func _beats_lines_from(beats: Array, facts: Dictionary, apply_effects: bool) -> Array:
	var lines := []
	for beat in beats:
		for v in beat["variants"]:
			if _cond_ok(v.get("if", {}), facts):
				lines.append_array(_lines(v.get("lines", []), facts))
				if apply_effects and v.has("spontaneous"):
					_add_spontaneous(v["spontaneous"])
				break
	return lines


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


## 战后按 3.5 规则结算伤势、倒下与附言。
func _apply_battle_aftermath(b) -> void:
	for ev in b.events:
		if ev["type"] == "rider" and ev["rider"] == "debt_life":
			var rel := {"type": "debt_life", "debtor": ev["debtor"], "creditor": ev["creditor"]}
			if not relations.has(rel):
				relations.append(rel)
	# 兑现过的「还命」约定，把对应的命债清掉。
	for p in b.pacts:
		var clears: Array = data.pacts[p.id].get("clears", [])
		if p.fired > 0 and clears.size() == 2:
			relations = relations.filter(func(r): return not (r["debtor"] == clears[0] and r["creditor"] == clears[1]))
	wounds = next_wounds(b, debts)
	debt_wounds = []
	for u in b.allies():
		if wounds.get(u.id, false) and u.hurt_seen and not u.near_death_seen and not u.down:
			for d in debts:
				if d["debtor"] == u.id and d["creditor"] == "monk" and _healer_present(b):
					debt_wounds.append(u.id)
	for u in b.allies():
		if u.down:
			falls[u.id] = int(falls.get(u.id, 0)) + 1
			if falls[u.id] >= 2 and COMPANIONS.has(u.id) and not left_party.has(u.id):
				left_party.append(u.id)
				wounds.erase(u.id)
				held_pacts = held_pacts.filter(func(pid): return data.pacts[pid]["speaker"] != u.id and data.pacts[pid]["subject"] != u.id)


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
	for bid in BATTLE_ORDER:
		if results.has(bid):
			var bf: Dictionary = results[bid]["facts"]
			out.append("%s：%s，用时 %.1f 秒" % [data.battles[bid]["name"], bf["outcome"], bf["duration"]])
	for cid in COMPANIONS:
		# 「带伤」= 战后仍有伤；「挂过彩，已包好」= 最后一仗跌破过一半、战后包好了。
		var last := ""
		for bid in BATTLE_ORDER:
			if results.has(bid):
				last = bid
		var hurt_last: bool = last != "" and results[last]["facts"].get("hurt_" + cid, false)
		var st := "无恙"
		if left_party.has(cid):
			st = "永久离队（本局倒下 %d 次）" % falls.get(cid, 0)
		else:
			if wounds.get(cid, false):
				st = "带伤（战后仍有伤）"
			elif hurt_last:
				st = "挂过彩，已包好"
			if falls.get(cid, 0) > 0:
				st = ("本局倒下过 %d 次" % falls[cid]) if st == "无恙" else "%s，本局倒下过 %d 次" % [st, falls[cid]]
		out.append("%s：%s" % [data.names[cid], st])
	for pid in held_pacts:
		var tag := "（自发）" if spontaneous.values().has(pid) else ""
		out.append("还作数的约定%s：%s「%s」" % [tag, data.names[data.pacts[pid]["speaker"]], data.pacts[pid]["line"]])
	for r in relations:
		out.append("欠命：%s欠%s一条命" % [data.names[r["debtor"]], data.names[r["creditor"]]])
	if _has_bread_debt():
		out.append("账：小柯还欠修士%s" % BREAD_DEBT["what"])
	elif paid_night > 0:
		out.append("账：面包账在第%s夜由你还清" % cn_number(paid_night))
	var spent := []
	if paid_night > 0:
		spent.append("还账 %d" % DEBT_PRICE)
	for m in meds:
		spent.append("给%s买药 %d" % [data.names[m["who"]], MEDICINE_PRICE])
	out.append("钱袋：剩 %d 个铜子%s" % [money, ("（" + "，".join(spent) + "）") if not spent.is_empty() else "（一个没花）"])
	return out


## 画面侧栏与文字版都能看到的公开信息：同伴职能与底线、已立约定、钱、账与欠命、伤势。
func public_status() -> Array[String]:
	var out: Array[String] = []
	for c in data.party["companions"]:
		if left_party.has(c["id"]):
			out.append("%s：已永久离队" % c["name"])
			continue
		var bl: Array = c["bottom_lines"].map(func(b): return b["text"])
		out.append("%s（%s）底线：%s" % [c["name"], c["role"], "；".join(bl)])
	for pid in held_pacts:
		out.append("约定：" + data.card_text(pid))
	out.append("钱袋：%d 个铜子（金疮药 %d 个一贴；面包账 %d 个）" % [money, MEDICINE_PRICE, DEBT_PRICE])
	for d in debts:
		out.append("账：%s欠%s%s" % [data.names[d["debtor"]], data.names[d["creditor"]], d["what"]])
	for r in relations:
		out.append("欠命：%s欠%s一条命" % [data.names[r["debtor"]], data.names[r["creditor"]]])
	for cid in ["hero"] + COMPANIONS:
		if wounds.get(cid, false) and present(cid):
			out.append("%s带伤（下一场开场只有一半血）" % data.names[cid])
		if falls.get(cid, 0) == 1 and present(cid):
			out.append("%s已经倒下过一次：再倒下就永久离队" % data.names[cid])
	return out


# ---------------------------------------------------------------- 遍历用：保存与恢复整局状态

const _STATE_KEYS := ["choices", "choices_all", "stage", "node_id", "night", "money", "debts", "debt_wounds", "relations", "held_pacts",
	"spontaneous", "wounds", "falls", "left_party", "inn_choice", "skipped_day1", "camps", "paid_night", "meds",
	"tentative", "last_refusal", "results", "_screen"]


func snapshot() -> Dictionary:
	var s := {}
	for k in _STATE_KEYS:
		var v = get(k)
		s[k] = v.duplicate(true) if typeof(v) == TYPE_ARRAY or typeof(v) == TYPE_DICTIONARY else v
	return s


func restore(s: Dictionary) -> void:
	for k in _STATE_KEYS:
		var v = s[k]
		set(k, v.duplicate(true) if typeof(v) == TYPE_ARRAY or typeof(v) == TYPE_DICTIONARY else v)


## 不含选项历史的状态指纹，用来在遍历时合并走到同一处的不同路径。
func state_key() -> String:
	var s := snapshot()
	s.erase("choices")
	s.erase("choices_all")
	s.erase("_screen")
	var res := {}
	for bid in results:
		res[bid] = results[bid]["facts"]
	s["results"] = res
	return JSON.stringify(s, "", true)
