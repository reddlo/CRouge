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
	var key := JSON.stringify([s["shelf"], s["planks"], s["quests"], s["day"], s.get("switches", []), s["money"], s.get("handle", ""), s.get("history", []).size()])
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
	return {"ok": true, "error": "", "cards": _diff(now, after), "drops": _drops(state, s2), "money": int(s2.get("money", 0))}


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
