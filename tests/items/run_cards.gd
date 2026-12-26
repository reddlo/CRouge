## 物品线的卡面闸：卡上写的事，规则里得真能发生。一条命令：
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/items/run_cards.gd
## 失败就以 1 退出。真打逐行核对在 tests/items/cards_fight.py。
extends SceneTree

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")
const D := preload("res://src/systems/sys_data.gd")


static func _acts(it: Dictionary) -> Array:
	var out := []
	for blk in [it.get("abil", []), (it.get("star", {}) as Dictionary).get("abil", [])]:
		for ab in blk:
			out.append(ab)
	return out


static func _wants_inner(it: Dictionary) -> bool:
	for ab in _acts(it):
		var c = ab.get("if", [])
		var conds: Array = c if c is Array else [c]
		if conds.has("belly_item"):
			return true
		for a in ab.get("do", []):
			if str(a.get("a", "")) == "shake" and str(a.get("who", "self")) == "self":
				return true
	return false


func _initialize() -> void:
	var fails := []
	var db := D.db()
	var n := 0
	for id in db["items"]:
		var it: Dictionary = db["items"][id]
		# 一、写着「肚里那件」的，真能往里套一件一格的
		if _wants_inner(it) and int(it["cells"]) > 1:
			n += 1
			var r := S.nest(H.hand(1, str(id), 0, 1), H.hand(2, "gundan", 0, 4))
			if not r.get("ok", false):
				fails.append("%s「%s」写着肚里那件，却套不进：%s" % [id, it["name"], r.get("error", "")])
		# 二、有「被糊住」的效果，就不许带「滑」（糊不上）
		var gooed := false
		for ab in _acts(it):
			if str(ab.get("on", "")) == "gooed":
				gooed = true
		if gooed and str(it.get("tags", "")).contains("滑"):
			fails.append("%s「%s」有被糊住的效果，却带滑，永远糊不上" % [id, it["name"]])
	fails.append_array(_star_checks(db["items"]))
	for f in fails:
		print("  ✗ ", f)
	print("物品卡面闸：查了 %d 件要套的，失败 %d 处" % [n, fails.size()])
	quit(1 if fails.size() > 0 else 0)


static func _star_acts(it: Dictionary, a: String) -> Array:
	var out := []
	for ab in (it.get("star", {}) as Dictionary).get("abil", []):
		for x in ab.get("do", []):
			if str(x.get("a", "")) == a:
				out.append(x)
	return out


## 三、★ 那行手写的字得和 ★ 的效果对得上（审查第二轮「卡面与真效果」9、4）。
static func _star_checks(items: Dictionary) -> Array:
	var bad := []
	for id in items:
		var it: Dictionary = items[id]
		var st: Dictionary = it.get("star", {})
		if st.is_empty():
			continue
		var tx := str(st.get("text", ""))
		var tag := "%s「%s」★「%s」" % [id, it["name"], tx]
		# 条件表里没有「对面梢段空着」，写了就是空话
		if tx.contains("空着就") or tx.contains("拖空了"):
			bad.append(tag + "：没有「梢段空着」这个条件")
		# 把对面中段的往外推＝推到梢段替对面加压，字上不写明就不许
		for x in _star_acts(it, "push"):
			var pl = x.get("pile", {})
			var seg := str(pl.get("seg", "")) if pl is Dictionary else ""
			var opp := pl is Dictionary and str(pl.get("side", "")) == "opp"
			if opp and seg in ["mid", "away"] and str(x.get("dir", "in")) == "out" and not tx.contains("往梢段"):
				bad.append(tag + "：会把对面中段推到梢段，字上没写")
		for x in _star_acts(it, "goo"):
			if str(x.get("who", "")) == "front" and tx.contains("糊它的那件"):
				bad.append(tag + "：糊的是正对面那件，不一定是糊它的那件")
		if tx.contains("钉得越多"):
			for x in _star_acts(it, "nail"):
				if not x.has("per"):
					bad.append(tag + "：钉的数不随什么变多")
		if tx.contains("邻居") and tx.contains("形状") and _star_acts(it, "fall_as").size() > 0 and _star_acts(it, "seat").size() > 0:
			bad.append(tag + "：借座只改落在哪，不改形状")
		if tx.contains("也加重") and _boosts_self(it.get("abil", [])):
			if not _boosts_self((it.get("star", {}) as Dictionary).get("abil", [])):
				bad.append(tag + "：自己不再加重，不是「也」")
		if tx.contains("半杯"):
			bad.append(tag + "：灌的不是半杯")
	return bad


static func _boosts_self(abil: Array) -> bool:
	for ab in abil:
		for x in ab.get("do", []):
			if str(x.get("a", "")) == "boost_next" and str(x.get("who", "self")) == "self":
				return true
	return false
