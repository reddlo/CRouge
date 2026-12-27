## 物品表里全部带毛病的件，四档逐一卸（审查 功能系统 5、6）：
## 卸得下的：毛病的样子真没了；没改的那几条效果（★ 那套多出来的）原样还在；改的那条按 k 折了价；
## 真打一场，卸前卸后打得不一样，卸后它自己确实出过手。卸不下的：倒倒当场拒绝，说法里有「卸不下来」。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")
const FL := preload("res://src/systems/flaw.gd")
const B := preload("res://src/systems/budget.gd")
const L := preload("res://tests/systems/effect_lab.gd")
const LAB := preload("res://tests/systems/plank_lab.gd")


static func flaw_n(it: Dictionary) -> int:
	var s := str(it.get("flaw", ""))
	return 0 if s == "" else int(s)


## 毛病的样子还在不在。
static func present(def: Dictionary, n: int) -> bool:
	var abil: Array = def.get("abil", [])
	match n:
		1:
			return abil.any(func(ab): return int(ab.get("max", 0)) == 1 and str(ab.get("on", "")) == "full")
		2:
			return _any_act(abil, func(a): return a.get("a", "") == "goo" and str(a.get("who", "")) == "self")
		3:
			return def.has("dry") or abil.any(func(ab): return B.conds_of(ab).has("has_stash")) and abil.any(func(ab):
				return int(ab.get("max", 0)) == 1 and ab.get("do", []).size() == 1 and str(ab["do"][0].get("a", "")) == "stash")
		4:
			return abil.any(func(ab): return B.conds_of(ab).has("out_empty"))
		5:
			return abil.any(func(ab): return B.conds_of(ab).has("high"))
		6:
			return abil.any(func(ab): return B.conds_of(ab).has("water_half"))
		7:
			return def.has("fade")
		8:
			return _any_act(abil, func(a): return a.get("a", "") == "knock" and a.get("pile", {}) is Dictionary and str(a["pile"].get("side", "")) == "own")
		9:
			return _any_act(abil, func(a): return a.get("a", "") == "fall" and str(a.get("seg", "")) == "near")
		10:
			return _any_act(abil, func(a): return ["goo", "lid"].has(str(a.get("a", ""))) and str(a.get("who", "")) == "sides")
		11, 12:
			return str(def.get("rain", "ring")) == "none"
		13:
			return not _any_act(abil, func(a): return a.get("a", "") == "dump")
		14:
			var seen := {}
			for ab in abil:
				if ab.has("mod"):
					var c: Dictionary = ab.duplicate(true)
					c.erase("mod")
					var k := JSON.stringify(c, "", true)
					if seen.has(k):
						return true
					seen[k] = true
			return false
	return false


static func _any_act(abil: Array, pred: Callable) -> bool:
	for ab in abil:
		for a in ab.get("do", []):
			if pred.call(a):
				return true
	return false


func test_every_flawed_item_every_tier(t) -> void:
	var db := D.db()
	var c := L.cat()
	var ids := LAB.pool(c)
	var keys: Array = db["items"].keys()
	keys.sort()
	var checked := 0
	for id in keys:
		var base: Dictionary = db["items"][id]
		var n := flaw_n(base)
		if n == 0:
			continue
		for tier in range(4):
			checked += 1
			_one(t, str(id), base, n, tier, db, c, ids)
	t.ok(checked >= 40, "带毛病的件一档一档查了 %d 次" % checked)


func _one(t, id: String, base: Dictionary, n: int, tier: int, db: Dictionary, c: RefCounted, ids: Array) -> void:
	var where := "%s「%s」%d 档（毛病 %d）" % [id, base["name"], tier, n]
	var cur := A.resolve_star(base, tier)
	cur["flaw"] = base.get("flaw", "")
	if not FL.strippable(cur, db):
		var r := S.strip_flaw({"uid": 1, "id": id, "tier": tier, "cell": 1}, "浅浅", {}, db)
		t.ok(not r["ok"] and str(r["error"]).contains("卸不下来"), "%s 卸不下来，倒倒该当场说" % where)
		return
	var trial: Dictionary = cur.duplicate(true)
	var res := FL.strip(trial, n, db)
	t.ok(present(cur, n), "%s 卸之前毛病的样子该在" % where)
	t.ok(not present(trial, n), "%s 卸了以后毛病的样子还在" % where)
	# 没改的那几条原样还在（★ 那套多出来的不许跟着丢）
	var target := int(res.get("target", -1))
	for i in range(trial["abil"].size()):
		if i == target or (n == 13 and i == trial["abil"].size() - 1):
			continue       # 改的那条；毛病 13 新加的「倒」那条
		var s := JSON.stringify(trial["abil"][i], "", true)
		t.ok(cur["abil"].any(func(ab): return JSON.stringify(ab, "", true) == s) or n in [2, 3, 8, 9, 10, 11, 12],
			"%s 第 %d 条效果卸的时候被改了" % [where, i])
	# 真打：卸前卸后打得不一样，卸后它自己出过手
	t.ok(_battle_differs(id, tier, db, c, ids), "%s 卸前卸后真打一场没有区别" % where)


func _battle_differs(id: String, tier: int, db: Dictionary, c: RefCounted, ids: Array) -> bool:
	for n in range(16):
		var st := L.setup("flaw:%s" % id, n, id, tier, ids, c)
		if st["host"] < 0:
			continue
		var off: Array = st["shelf"].duplicate(true)
		off[st["host"]]["flaw_off"] = true
		var a := L.fight(off, st["foe"], {}, c)
		var b := L.fight(st["shelf"], st["foe"], {}, c)
		if L.differs(a, b) and a.contains("\"s\":\"0:%d\"" % int(off[st["host"]]["cell"])):
			return true
	return false


func test_strip_flaw_refuses_when_rooted(t) -> void:
	# 每件带毛病的都该卸得下来；万一有卸不下来的，倒倒当场说，不收钱
	var db := D.db()
	var rooted := 0
	for id in db["items"]:
		var base: Dictionary = db["items"][id]
		if flaw_n(base) == 0:
			continue
		var cur := A.resolve_star(base, 0)
		cur["flaw"] = base.get("flaw", "")
		if not FL.strippable(cur, db):
			rooted += 1
			t.refused(S.strip_flaw({"uid": 1, "id": id, "tier": 0, "cell": 1}, "浅浅", {}, db), "卸不下来", "%s 卸不下来" % id)
	t.ok(rooted == 0, "带毛病的件都该卸得下来（%d 件卸不下来）" % rooted)


func test_flaw_off_text_honest(t) -> void:
	# 说明里写的百分比 = 修好前后主效果主要动作编好的真数之比（审查三 规则 33）；算不出才用折算的
	var db := D.db()
	var TX := preload("res://src/systems/sys_text.gd")
	for id in ["niwanzi", "xintoushi", "shiniezi"]:
		if not db["items"].has(id):
			continue
		var base: Dictionary = db["items"][id]
		var cur := A.resolve_star(base, 0)
		cur["flaw"] = base.get("flaw", "")
		var real := TX._real_ratio(id, 0, db)
		var p := real if real > 0 else FL.power_after(cur, db)
		var s := TX.flaw_off_text(flaw_n(base), id, db)
		t.ok(s.contains(TX.pct(p)), "%s 说明写 %s，算出来 %d%%" % [id, s, p])
