class_name RunSys
## 一局的骨架和功能系统（src/systems/ 的 SysOps、Assemble）之间的接头。
## 升档、套、取出、换件、拆件、凹痕、托付、板材、毛病、提法全走功能系统；这里只管把结果放回状态。

const LOOSE_MAX := 6
const NO_ITEM := "No such item"


static func db() -> Dictionary:
	return SysData.db()


## 提法带来的规则（data/systems/handles.json 的 rule）。
static func opts(state: Dictionary) -> Dictionary:
	for h in handles():
		if str(h["id"]) == str(state.get("handle", "plain")):
			return h.get("rule", {})
	return {}


static func handles() -> Array:
	var arr: Variant = RunData.cached_json("res://data/systems/handles.json", [])
	return arr if arr is Array else []


static func first_run(state: Dictionary) -> bool:
	return int(state.get("run_no", 1)) <= 1


static func unlocked(state: Dictionary, what: String) -> bool:
	return RunRules.teach_open(state, what)


## 用功能系统返回的新物品换掉手里同 uid 的那件（架上或背囊）。
static func put_back(state: Dictionary, item: Dictionary) -> void:
	var f := RunShelf.find(state, int(item["uid"]))
	if f["where"] != "":
		state[f["where"]][f["i"]] = item


static func merge(state: Dictionary, a: int, b: int, keep: Array) -> String:
	var ha := RunShelf.get_item(state, a)
	var hb := RunShelf.get_item(state, b)
	if ha.is_empty() or hb.is_empty() or a == b:
		return "You need 2 items"
	if not unlocked(state, "merge"):
		return RunRules.lock_text(state, "merge")
	for h in [ha, hb]:
		if borrowed_why(h) != "":
			return "Can't merge a borrowed item"
	var r := SysOps.merge(ha, hb, keep, {}, opts(state))
	if not r["ok"]:
		return str(r["error"])
	put_back(state, r["item"])
	RunShelf.take(state, b)
	for ev in r["events"]:
		if bool(ev.get("star", false)):
			var tier := int(r["item"]["tier"])          # 真多了一种效果才写「解锁」，只是数字变大的写「更强：176 → 277」（第五轮试玩）
			state["notes"].append("%s is now level %d. %s" % [RunData.item(str(ha["id"]))["name"], tier + 1, PhraseStar.star_note(str(ha["id"]), tier)])
	# b 没了：凡是指着 b 的托付（含挂着的）和欠条都改到 a（审查 功能系统 8）
	for q in state["quests"]:
		if int(q["uid"]) == b:
			q["uid"] = a
	if state.get("debt", null) is Dictionary and int(state["debt"].get("iou", 0)) == b:
		state["debt"]["iou"] = a
	state["merges"] = int(state.get("merges", 0)) + 1
	if int(r["item"]["tier"]) >= 3:
		state["tier3_made"] = int(state.get("tier3_made", 0)) + 1
	var h := RunShelf.get_item(state, a)
	if RunShelf.find(state, a)["where"] == "shelf" and not RunShelf.fits(state, int(h["cell"]), RunShelf.cells_of(h), a):
		return RunShelf.to_bag(state, a)
	return ""


static func nest(state: Dictionary, uid: int, into: int, force: bool = false) -> String:
	if not force and not unlocked(state, "nest"):
		return RunRules.lock_text(state, "nest")
	var host := RunShelf.get_item(state, into)
	var inner := RunShelf.get_item(state, uid)
	if host.is_empty() or inner.is_empty():
		return NO_ITEM
	for u in [uid, into]:
		var lock := item_lock(state, u)
		if lock != "":
			return lock
	var r := SysOps.nest(host, inner, {}, opts(state))
	if not r["ok"]:
		return str(r["error"])
	RunShelf.take(state, uid)
	put_back(state, r["item"])
	state["nests"] = int(state.get("nests", 0)) + 1
	return ""


static func take_out(state: Dictionary, uid: int) -> String:
	var host := RunShelf.get_item(state, uid)
	if host.is_empty():
		return NO_ITEM
	if bool(host.get("inner_locked", false)):
		return "It's stuck shut"
	var r := SysOps.take_out(host, {})
	if not r["ok"]:
		return str(r["error"])
	var back: Dictionary = r["out"]
	if not RunShelf.bag_free(state) and RunShelf.free_cell(state, RunShelf.cells_of(back)) == 0:
		return "No room to take it out"
	put_back(state, r["item"])
	RunShelf.place_new(state, back)
	return ""


## 托付进肚：功能系统查能不能放，状态里记一条。
static func accept(state: Dictionary, uid: int, qid: String) -> String:
	var host := RunShelf.get_item(state, uid)
	if host.is_empty():
		return NO_ITEM
	if borrowed_why(host) != "":
		return "A borrowed item can't carry a delivery"
	var r := SysOps.accept_quest(host, RunQuests.sys_id(qid), int(state["day"]), {})
	if not r["ok"] and not _sys_has(qid):
		# 功能系统那份表里没有这件（编号对不上或还没收）：收下必成，只是没有肚里效果
		var q := RunQuests.by_id(qid, state)
		var out: Dictionary = host.duplicate(true)
		out["quest"] = qid
		var days := int(q.get("days", 0))
		r = {"ok": true, "item": out, "events": [{"k": "收托付", "uid": uid, "quest": qid, "since": int(state["day"]),
			"due": int(state["day"]) + days if days > 0 else 0}]}
	if not r["ok"]:
		return str(r["error"])
	put_back(state, r["item"])
	for ev in r["events"]:
		if str(ev.get("k", "")) == "收托付":
			var due := int(ev["due"])
			if due > 0 and due - int(ev["since"]) < 2:
				due = int(ev["since"]) + 2  # 期限只有一天的改成两天
			state["quests"].append({"id": qid, "n": int(RunQuests.by_id(qid, state).get("n", 0)), "uid": uid,
				"since": int(ev["since"]), "due": due})
	return ""


## 功能系统那份表里有没有这件委托。
static func _sys_has(qid: String) -> bool:
	return not (db().get("quests", {}).get(RunQuests.sys_id(qid), {}) as Dictionary).is_empty()


## replace 为空而痕满了，返回 DENT_FULL，由骨架弹出来让玩家挑。
const DENT_FULL := "dent_full"  # 只当记号用，不给玩家看


static func deliver(state: Dictionary, uid: int, replace: String = "") -> String:
	var host := RunShelf.get_item(state, uid)
	if not SysData.db().get("quests", {}).has(str(host.get("quest", ""))):
		var out: Dictionary = host.duplicate(true)
		out["quest"] = ""
		put_back(state, out)
		return ""
	var r := SysOps.deliver(host, replace, {}, opts(state))
	if not r["ok"] and replace == "" and bool(SysOps.deliver(host, "skip", {}, opts(state))["ok"]):
		# 「不留」能成、挑着换就不成：只差在强化满了（不看报错里写的字）
		return DENT_FULL
	if not r["ok"]:
		return str(r["error"])
	put_back(state, r["item"])
	for ev in r.get("events", []):
		if str(ev.get("k", "")) == "没留痕":
			state["notes"].append("No perk this time: %s" % ev.get("why", "no room"))
	return ""


static func expire(state: Dictionary, uid: int) -> void:
	var host := RunShelf.get_item(state, uid)
	if host.is_empty():
		return
	var r := SysOps.expire(host, {})
	if r["ok"]:
		r["item"]["quest_dead"] = true
		put_back(state, r["item"])


## 这件收不收得下这件托付（挑肚子时只列收得下的）。
static func can_accept(state: Dictionary, uid: int, qid: String) -> bool:
	var host := RunShelf.get_item(state, uid)
	if host.is_empty() or borrowed_why(host) != "":
		return false
	var r := SysOps.accept_quest(host, RunQuests.sys_id(qid), int(state["day"]), {})
	return bool(r["ok"]) or not _sys_has(qid)


## 加一道凹痕：名字（尖）或编号（jian）都认。满了就不加，不顶掉旧的。
static func add_dent(state: Dictionary, h: Dictionary, dent: String) -> bool:
	if h.is_empty():
		return false
	var id := dent_id(dent)
	var r := SysOps.add_dent(h, {"id": id}, "", {}, opts(state))
	if not r["ok"]:
		return false
	put_back(state, r["item"])
	return true


## 改名前的叫法（renames-systems.md）：剧情和委托数据里还按老名字写的照认。
const DENT_OLD_NAMES := {"尖": "jian", "带气": "daiqi", "沿": "yan", "服软": "furuan", "滑": "gai", "隔着": "gezhe", "倒流": "daoliu", "贴着": "tiezhe", "抢声": "qiangsheng", "不算": "busuan", "急": "ji", "站住": "zhanzhu", "赊": "she", "带小": "daixiao", "空响": "kongxiang", "照着": "zhaozhe", "小声": "xiaosheng", "添头": "tiantou", "闷": "men", "挨数": "aishu", "熬过": "duban", "熟": "shu", "让": "rang", "念": "nian"}


static func dent_id(name_or_id: String) -> String:
	var dents: Dictionary = db().get("dents", {})
	if dents.has(name_or_id):
		return name_or_id
	if DENT_OLD_NAMES.has(name_or_id):
		return str(DENT_OLD_NAMES[name_or_id])
	for k in dents:
		if str(dents[k].get("name", "")) == name_or_id:
			return str(k)
	return name_or_id


static func dent_info(d: Variant) -> Dictionary:
	var id := str(d.get("id", "")) if d is Dictionary else str(d)
	var row: Dictionary = db().get("dents", {}).get(dent_id(id), {})
	return {"id": id, "name": str(row.get("name", id)), "text": SysText.dent_text(d),
		"with": str(d.get("with", "")) if d is Dictionary else ""}


## 每晚之后：nights、挨着的邻居、挨满三晚的痕；输了再压一道。返回要说的话。
static func after_night(state: Dictionary, lost: bool, cause: String, rang: Array) -> Array:
	var shelf: Array = state["shelf"]
	var r := SysOps.after_night(shelf, {}, opts(state))
	state["shelf"] = r["shelf"]
	var events: Array = RunBonds.strip_auto(state, r.get("events", []))  # 认熟改由玩家在小结里点
	if lost:
		var r2 := SysOps.after_loss(state["shelf"], {"cause": cause, "rang": rang}, {}, opts(state))
		state["shelf"] = r2["shelf"]
		events += r2.get("events", [])
	var out: Array = []
	for ev in events:
		var h := RunShelf.get_item(state, int(ev.get("uid", 0)))
		var nm := str(RunData.item(str(h.get("id", ""))).get("name", ""))
		if ev.has("dent") or str(ev.get("k", "")) == "痕":
			out.append("%s gets the %s perk" % [nm, dent_info(ev.get("dent", ev.get("id", "")))["name"]])
		elif str(ev.get("k", "")) == "没压出痕":
			out.append("%s got no perk: %s" % [nm, ev.get("why", "")])
	return out


## 拆一件旧东西：口或底进 loose（最多 6 个，多的折钱），物品没了。
static func scrap(state: Dictionary, uid: int, slot: String) -> String:
	if not unlocked(state, "scrap"):
		return "Scrapping opens on day 4"
	var h := RunShelf.get_item(state, uid)
	if h.is_empty():
		return NO_ITEM
	var lock := item_lock(state, uid)
	if lock != "":
		return lock
	var r := SysOps.scrap(h, slot, {}, opts(state))
	if not r["ok"]:
		return str(r["error"])
	RunShelf.take(state, uid)
	# parts 已经含 part（part 就是 parts[0]），只收 parts（审查 功能系统 3）
	var got: Array = r.get("parts", [])
	if got.is_empty() and r.get("part", null) is Dictionary:
		got = [r["part"]]
	for p in got:
		add_loose(state, p)
	place_out(state, r.get("out", []))
	state["scraps"] = int(state.get("scraps", 0)) + 1
	return ""


## 拆掉的那件肚里套着的东西：放回架上或背囊，放不下就折钱，都说一句。
static func place_out(state: Dictionary, items: Array) -> void:
	for back in items:
		var nm := str(RunData.item(str(back.get("id", ""))).get("name", ""))
		if RunShelf.place_new(state, back) != "":
			var pay := RunEconomy.sell_value(back)
			state["money"] = int(state["money"]) + pay
			state["notes"].append("No room for %s. Sold it for %s." % [nm, Plural.of(pay, "coin")])
		else:
			state["notes"].append("Took out %s" % nm)


static func add_loose(state: Dictionary, ref: Dictionary) -> void:
	if state["loose"].size() >= LOOSE_MAX:
		var pay := 1
		state["money"] = int(state["money"]) + pay
		state["notes"].append("No room for the part. Sold it for %s." % Plural.of(pay, "coin"))
		return
	state["loose"].append(ref)


## 装零件：from 是另一件物品的 uid（倒倒的换件服务，那件没了），或者 loose 里第几个。
static func swap_part(state: Dictionary, uid: int, slot: String, a: Dictionary) -> String:
	var what := "lining" if slot == "lining" else "swap"
	if not unlocked(state, what):
		return RunRules.lock_text(state, what)
	var h := RunShelf.get_item(state, uid)
	if h.is_empty():
		return NO_ITEM
	if borrowed_why(h) != "":
		return "Can't change a borrowed item's parts"
	var r: Dictionary
	if a.has("from"):
		var donor := RunShelf.get_item(state, int(a["from"]))
		if donor.is_empty() or int(a["from"]) == uid:
			return "No such item"
		var lock := item_lock(state, int(a["from"]))
		if lock != "":
			return lock
		r = SysOps.swap_from(h, slot, donor, {}, opts(state))
		if r["ok"]:
			RunShelf.take(state, int(a["from"]))
	else:
		var k := int(a.get("loose", -1))
		if k < 0 or k >= state["loose"].size():
			return "No such part"
		r = SysOps.swap_part(h, slot, state["loose"][k], {}, opts(state))
		if r["ok"]:
			state["loose"].remove_at(k)
	if not r["ok"]:
		return str(r["error"])
	var why := def_known(r["item"])
	if why != "":
		return why  # 失败时整步撤回，钱和零件都不动
	put_back(state, r["item"])
	place_out(state, r.get("out", []))  # 被拆那件肚里套着的放回来（审查 功能系统 2）
	var ret: Variant = r.get("returned", null)
	if ret is Dictionary:
		add_loose(state, ret)
	state["swaps"] = int(state.get("swaps", 0)) + 1
	return ""


static func strip_flaw(state: Dictionary, uid: int, person: String) -> String:
	if not unlocked(state, "flaw"):
		return "Fixing flaws opens in run 3"
	var h := RunShelf.get_item(state, uid)
	if borrowed_why(h) != "":
		return "Can't fix a borrowed item"
	var r := SysOps.strip_flaw(h, person, state["people"], {})
	if not r["ok"]:
		return str(r["error"])
	put_back(state, r["item"])
	state["people"] = r["people"]
	return ""


## 板材三选一的货：功能系统的 84 块里抽，铺在它允许的段上。
static func plank_options(state: Dictionary) -> Array:
	var all: Array = db().get("planks", {}).values()
	var laid: Array = state["planks"].map(func(p): return str(p["id"]))
	var cands: Array = all.filter(func(p): return not laid.has(str(p["id"])) and engine_knows(p))
	cands.sort_custom(func(a, b): return str(a["id"]) < str(b["id"]))
	cands = RunRng.shuffled(state, "event", cands).slice(0, 3)
	var out: Array = []
	for p in cands:
		var segs: Array = p.get("segs", [1, 2, 3])
		out.append({"id": p["id"], "name": p["name"], "text": str(p.get("text", "")), "seg": int(segs[RunRng.roll(state, "event", segs.size())])})
	return out


## 装完拼出来的定义，规则引擎认不认得（零件里的触发、条件、动作还没收编的先不让装）。
static func def_known(hand: Dictionary) -> String:
	var b := Assemble.build(hand, {}, db())
	if b.has("error"):
		return str(b["error"])
	var parts := RunData.parts()
	for ab in b["def"].get("abil", []):
		if not parts["triggers"].has(str(ab.get("on", ""))):
			return "That part doesn't work here (%s). Try another." % ab.get("on", "")
		var cif: Variant = ab.get("if", [])
		for c in (cif if cif is Array else [cif]):
			if not parts["conditions"].has(str(c)):
				return "That part doesn't work here (%s). Try another." % c
		for a in ab.get("do", []):
			if not parts["actions"].has(str(a.get("a", ""))):
				return "That part doesn't work here (%s). Try another." % a.get("a", "")
	return ""


## 规则引擎认得它用的触发和动作吗；带 needs（零件还没收编）的也先不出。
static func engine_knows(row: Dictionary) -> bool:
	if not (row.get("needs", []) as Array).is_empty():
		return false
	var parts := RunData.parts()
	for ab in row.get("abil", []):
		if not parts["triggers"].has(str(ab.get("on", ""))):
			return false
		for a in ab.get("do", []):
			if not parts["actions"].has(str(a.get("a", ""))):
				return false
	return true


static func lay_plank(state: Dictionary, id: String, seg: int) -> String:
	var r := SysOps.lay_plank(state["planks"], id, seg, {})
	if not r["ok"]:
		return str(r["error"])
	state["planks"] = r["planks"]
	return ""


## 我这一边：Assemble 拼好每件，加上板材、mods（foe_calls_need 写到对面，arms 写到自己）。
static func side(state: Dictionary, shelf: Array) -> Dictionary:
	# 变沉按上架压过的晚数算（11 第 7 节）：since 换算成「今天 − 压过几晚」交给功能系统
	var qs: Array = []
	for r in state["quests"]:
		var q2: Dictionary = r.duplicate()
		q2["since"] = int(state["day"]) - int(RunShelf.get_item(state, int(r["uid"])).get("quest_nights", 0))
		qs.append(q2)
	var ctx := {"day": int(state["day"]), "quests": qs, "shelf": shelf, "opts": opts(state)}
	var r := Assemble.side(shelf, state["planks"], ctx)
	# 包袱皮这类看「这件肚里有没有托付」：有托付的件写 quest: true（03 第 15 节）
	for u in r.get("items", []):
		for h in shelf:
			if int(h["cell"]) == int(u.get("cell", -1)) and str(h.get("quest", "")) != "":
				u["quest"] = true
	if r.has("errors"):
		for e in r["errors"]:
			push_error("拼装：%s" % e)
	return r


## 这件现在能不能动（合档、套、卖、拆、换件、收托付、卸毛病共用）：不能就返回一句给玩家看的话。
## 只借今晚的（tonight_only）一样都不许；身上挂着托付的（竹筏的 hook）不许卖、拆、换件、套进别人肚里。
static func item_lock(state: Dictionary, uid: int) -> String:
	var why := borrowed_why(RunShelf.get_item(state, uid))
	if why != "":
		return why
	for q in state.get("quests", []):
		if int(q.get("uid", -1)) == uid and bool(q.get("hook", false)) and not bool(q.get("dead", false)):
			return "Deliver what it's carrying first"
	return ""


static func borrowed_why(h: Dictionary) -> String:
	if bool(h.get("tonight_only", false)):
		return "It's borrowed for tonight. You can't change it."
	return ""


## 这件能和哪些件合（并脚：同族、同大小、同厚薄也算）。卡片里给界面用，界面的 twin() 照它判断（审查 功能系统 1）。
static func merge_partners(state: Dictionary, uid: int) -> Array:
	var a := RunShelf.get_item(state, uid)
	if a.is_empty() or borrowed_why(a) != "":
		return []
	var out: Array = []
	for where in ["shelf", "bag"]:
		for h in state[where]:
			var u := int(h["uid"])
			if u == uid or borrowed_why(h) != "":
				continue
			if SysOps._merge_why(a, h, db(), opts(state)) == "":
				out.append(u)
	return out
