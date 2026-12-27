class_name RunLive
## 按当前架子算好的卡片数（契约四 2.3）：shelf.live 和预览。规则只在这边算，界面不还原阵容。

## 同一副架子的卡片缓存，记最近八副（预览前后两副、画面一副来回问，单格缓存会被互相挤掉）。
const CACHE_MAX := 8
static var _cache: Dictionary = {}
static var _order: Array = []
## 计数：真算了几副、命中几次。测试拿它断言，不看绝对时间。
static var built := 0
static var hits := 0


static func money_pressure(s: Dictionary) -> int:
	var r := RunData.rules()
	return mini(int(s.get("money", 0)), int(r.get("money_max", 20))) * int(r.get("money_w", 4))


## 这一边每件一张卡：PhraseLive.side_cards 原样。同一副架子算过就用缓存（预览鼠标停上去就问）。
static func cards(s: Dictionary) -> Array:
	if s["shelf"].is_empty() and s["planks"].is_empty():
		return []
	# 先拿影响阵容的那几样做键，命中就不必再拼阵容（预览一次要在 10 毫秒内）
	# 阵容上下文读的也要进键：今天花了多少、交了几件（半截墙、大沙发读它们，审查二 covered 2）
	var key := JSON.stringify([s["shelf"], s["planks"], s["quests"], s["day"], s.get("switches", []), s["money"], s.get("handle", ""), s.get("history", []),
		s.get("spent", 0), s.get("spent_total", 0), s.get("delivered", 0), s.get("rank", 0), s.get("flags", {})])
	if _cache.has(key):
		hits += 1
		return _cache[key].duplicate(true)
	var out := PhraseLive.side_cards(RunFoes.my_side(s))
	built += 1
	_cache[key] = out
	_order.append(key)
	if _order.size() > CACHE_MAX:
		_cache.erase(_order.pop_front())
	return out.duplicate(true)


static func _key(c: Dictionary) -> String:
	return "%s|%s|%s" % [c.get("cell", 0), c.get("plank", false), c.get("id", "")]


## act 之前问一声：{"ok","error","cards":[{cell,id,plank,now,after}],"drops":[…],"money"}。
static func preview(state: Dictionary, action: Dictionary) -> Dictionary:
	var r := RunFlow.act(state, action)
	if not r["ok"]:
		return {"ok": false, "error": r["error"], "cards": [], "drops": [], "money": int(state.get("money", 0))}
	var s2: Dictionary = r["state"]
	var now := cards(state) if int(state.get("day", 0)) > 0 else []
	var after := cards(s2) if int(s2.get("day", 0)) > 0 else []
	var rows := _diff(now, after)
	for row in rows:
		row["where"] = "shelf"
	rows += _bag_rows(state, s2)
	var out := {"ok": true, "error": "", "cards": rows, "drops": _drops(state, s2), "money": int(s2.get("money", 0))}
	if str(action.get("do", "")) == "merge":
		var ma := RunShelf.get_item(state, int(action.get("a", 0)))
		var mb := RunShelf.get_item(state, int(action.get("b", 0)))
		out["lose"] = merge_loses(ma, mb)
		out["lose_text"] = merge_lose_text(ma, mb)
	return out


## 合成会不会丢东西（审查、试玩四 7：照 SysOps.merge 真的怎么并来判断）：
## 配件、加成配件、强化、里面装的都会并过去，只有两件同一处都装了配件时，放上去那件（b）的那个配件没了；
## 强化加起来超过上限要挑，挑掉的也算丢。返回空串是不丢，否则是丢了什么的那句话。
static func merge_lose_text(a: Dictionary, b: Dictionary) -> String:
	var bits: Array = []
	var nm := str(RunData.item(str(b.get("id", ""))).get("name", ""))
	for slot in ["mouth", "bottom"]:
		if a.get(slot) is Dictionary and b.get(slot) is Dictionary and JSON.stringify(a[slot]) != JSON.stringify(b[slot]):
			bits.append("%s的%s" % [nm, "触发配件" if slot == "mouth" else "效果配件"])
	var seen := {}
	for d in a.get("dents", []) + b.get("dents", []):
		seen[str(d.get("id", "")) if d is Dictionary else str(d)] = true
	if seen.size() > 3:
		bits.append("多出来的强化（要挑 3 个留下）")
	return ("合成以后会丢掉：" + "、".join(bits)) if not bits.is_empty() else ""


static func merge_loses(a: Dictionary, b: Dictionary) -> bool:
	return merge_lose_text(a, b) != ""


## 背囊里变了的（两件都在背囊的合档）：按静态卡给「现在」和「之后」，where 是 bag（契约四 2.3 补充）。
static func _bag_rows(a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	var after := {}
	for h in b.get("bag", []):
		after[int(h["uid"])] = h
	for h in a.get("bag", []):
		var uid := int(h["uid"])
		if after.has(uid):
			var x := static_card(h)
			var y := static_card(after[uid])
			if JSON.stringify(x) != JSON.stringify(y):
				out.append({"cell": 0, "id": str(after[uid]["id"]), "plank": false, "where": "bag", "uid": uid, "now": x, "after": y})
		elif RunShelf.find(b, uid)["where"] == "":
			out.append({"cell": 0, "id": str(h["id"]), "plank": false, "where": "bag", "uid": uid, "now": static_card(h), "after": null})
	# 新进背包的（合成以后进了背包的那件、从架上挪进来的）：给它的 after；原来在架上的 now 写架上那张
	var before := {}
	for h in a.get("bag", []):
		before[int(h["uid"])] = true
	for uid in after:
		if before.has(uid):
			continue
		var old := RunShelf.get_item(a, uid)
		out.append({"cell": 0, "id": str(after[uid]["id"]), "plank": false, "where": "bag", "uid": uid,
			"now": static_card(old) if not old.is_empty() else null, "after": static_card(after[uid])})
	return out


## 不在架上的那件，按它自己的静态卡（物品表拼好的句子）给 {lines, n}；每次现算，不存常量（卡面的字还在改）。
static func static_card(h: Dictionary) -> Dictionary:
	var lines: Array = RunCards.card(h).get("lines", [])
	var n := 0
	var re := RegEx.create_from_string("\\d+")
	for l in lines:
		var m := re.search(str(l.get("do", "")))
		if m != null:
			n = int(m.get_string())
			break
	return {"lines": lines, "n": n}


static func _diff(now: Array, after: Array) -> Array:
	var a := {}
	var b := {}
	for c in now:
		a[_key(c)] = c
	for c in after:
		b[_key(c)] = c
	var out: Array = []
	for k in a:
		var x: Dictionary = a[k]
		if not b.has(k):
			out.append({"cell": x.get("cell", 0), "id": x.get("id", ""), "plank": x.get("plank", false), "now": _ln(x), "after": null})
		elif JSON.stringify(_ln(x)) != JSON.stringify(_ln(b[k])):
			out.append({"cell": x.get("cell", 0), "id": x.get("id", ""), "plank": x.get("plank", false), "now": _ln(x), "after": _ln(b[k])})
	for k in b:
		if not a.has(k):
			var y: Dictionary = b[k]
			out.append({"cell": y.get("cell", 0), "id": y.get("id", ""), "plank": y.get("plank", false), "now": null, "after": _ln(y)})
	return out


static func _ln(c: Dictionary) -> Dictionary:
	return {"lines": c.get("lines", []), "n": c.get("n", 0)}


## 被顶掉的板材，和换件时退回来的口底。
static func _drops(a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	var left: Array = b["planks"].map(func(p): return "%s@%d" % [p["id"], int(p["seg"])])
	for p in a["planks"]:
		if not left.has("%s@%d" % [p["id"], int(p["seg"])]):
			out.append(str(RunPlanks.row(str(p["id"])).get("name", p["id"])))
	if b.get("loose", []).size() > a.get("loose", []).size():
		for ref in b["loose"].slice(a.get("loose", []).size()):
			out.append(str(RunDao.part_card(ref, 0)["name"]))
	return out
