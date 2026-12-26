## 审查二「卡面与真效果」1、4、9 那几件，逐件真打一场，卡上每一行（这一档用的那套效果）都得真发生过。
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/items/fight_cards.gd
## 每件打 SEEDS 场不同的离水值，合起来看：每一行至少响过一次，行里每个动作至少成过一次。失败以 1 退出。
extends SceneTree

const Battle := preload("res://src/rules/battle.gd")
const D := preload("res://src/systems/sys_data.gd")

const LINES := [60, 80, 100, 120, 140]
## 每个动作成了在日志里记成哪几种
const KINDS := {"fall": ["落"], "fall_as": ["落"], "stash": ["攒"], "dump": ["倒"], "push": ["移", "减"],
	"goo": ["口"], "lid": ["口"], "pour": ["灌"], "boost_next": ["加"], "nail": ["钉"], "seat": ["加"], "shake": ["*"]}

const FOE_PLAIN := [["lengbandeng", 1], ["damenguo", 1], ["gundan", 1], ["menban", 1]]
const FOE_LIGHT := [["gundan", 0], ["gundan", 0], ["gundan", 0]]
const FOE_SLOW := [["lengbandeng", 0], ["menban", 0], ["gundan", 1]]
const FOE_GOO := [["lengbandeng", 1], ["jianghu", 1], ["nuomituan", 1], ["shangqiangni", 1], ["gundan", 1]]

## 每件：主角、在第几个位置（从里往外）、同架的、对面。inner 是主角肚里套的。
const CASES := [
	{"id": "xuanhu", "tier": 0, "inner": "gundan", "me": [["gundan", 1], ["@", 0], ["menban", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "jiacenghu", "tier": 0, "inner": "gundan", "me": [["gundan", 1], ["@", 0], ["daoguaping", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "kaqiao", "tier": 0, "inner": "gundan", "me": [["lengbandeng", 1], ["@", 0], ["menban", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "kaqiao", "tier": 2, "inner": "gundan", "me": [["lengbandeng", 1], ["@", 0], ["menban", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "chouti", "tier": 0, "me": [["kaqiao", 0, "gundan"], ["@", 0], ["xuanhu", 0, "gundan"]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "tangxitan", "tier": 0, "me": [["lengbandeng", 1], ["@", 0], ["menban", 1]], "foe": [FOE_GOO, FOE_LIGHT]},
	{"id": "tangxitan", "tier": 2, "me": [["lengbandeng", 1], ["@", 0], ["menban", 1]], "foe": [FOE_GOO, FOE_LIGHT]},
	{"id": "xiangjiaopi", "tier": 1, "me": [["lengbandeng", 1], ["@", 0], ["menban", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "tuowang", "tier": 0, "me": [["lengbandeng", 1], ["@", 0], ["menban", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "tuowang", "tier": 2, "me": [["lengbandeng", 1], ["@", 0], ["menban", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "qiancengbing", "tier": 2, "me": [["lengbandeng", 1], ["@", 0], ["gundan", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "tiehuan", "tier": 3, "nights": 3, "me": [["lengbandeng", 1], ["@", 0], ["menban", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	# 板放平要离上一回歪过两秒才应得上，另加一副随机对局里撞到过的阵容
	{"id": "yaoyi", "tier": 2, "me": [["lengbandeng", 1], ["@", 0], ["gundan", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW],
		"also": [[[["modaoshi", 1], ["guochan", 1], ["@", 0], ["dulunche", 1], ["reshuiweng", 1], ["zhutongdaodouzi", 1]],
			[["banjiadan", 1], ["pingsai", 1], ["dashuipiao", 1], ["poshuipen", 1], ["gunang", 1], ["konglibao", 1]], 120, 2, 2]]},
	# 离了邻居出不了全力的三件（模拟台「单摆不过两成」之后改的）：外侧空着，里侧挨着会落块的、会攒的
	{"id": "guntong", "tier": 1, "me": [["gundan", 1], ["@", 0]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "guntong", "tier": 2, "me": [["gundan", 1], ["@", 0]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "biandan", "tier": 1, "me": [["gundan", 1], ["@", 0]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "biandan", "tier": 2, "me": [["gundan", 1], ["@", 0]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
	{"id": "migang", "tier": 1, "me": [["chouti", 1], ["@", 0], ["tangxitan", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW],
		"also": [[[["chouti", 0], ["@", 0]], FOE_PLAIN], [[["@", 0]], FOE_PLAIN]]},
	{"id": "migang", "tier": 2, "me": [["chouti", 1], ["@", 0], ["tangxitan", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW],
		"also": [[[["@", 0]], FOE_PLAIN], [[["@", 0]], FOE_SLOW], [[["@", 0]], FOE_GOO]]},
	# 砂锅 3 级：被对方封住、解封时抖里面那件；对面正对着放瓶塞
	{"id": "shaguo", "tier": 2, "inner": "gundan", "me": [["lengbandeng", 1], ["@", 0]],
		"foe": [[["gundan", 0], ["gundan", 0], ["pingsai", 0]]], "also": [[[["@", 0]], [["pingsai", 0]]], [[["@", 0]], [["pingsai", 1], ["gundan", 0]]]]},
	{"id": "qiuqian", "tier": 2, "me": [["lengbandeng", 1], ["@", 0], ["gundan", 1]], "foe": [FOE_PLAIN, FOE_LIGHT, FOE_SLOW]},
]


static func _side(rows: Array, db: Dictionary, case: Dictionary, money: int = 2) -> Dictionary:
	var items := []
	var cell := 1
	var hero := -1
	for r in rows:
		var id: String = str(r[0])
		var it := {"id": id, "tier": int(r[1]), "cell": cell}
		if id == "@":
			it = {"id": case["id"], "tier": int(case["tier"]), "cell": cell, "ctx": {"nights": int(case.get("nights", 0))}}
			if case.has("inner"):
				it["inner"] = {"id": case["inner"], "tier": 0}
			hero = cell
		elif r.size() > 2:
			it["inner"] = {"id": r[2], "tier": 0}
		items.append(it)
		cell += int(db[it["id"]]["cells"])
	return {"cells": 9, "money": money, "items": items, "hero": hero}


static func _rows(def: Dictionary, tier: int) -> Array:
	var st: Dictionary = def.get("star", {})
	if not st.is_empty() and tier >= int(st["tier"]):
		return st["abil"]
	return def["abil"]


## 一场里主角那几行各响几次、各动作成了几次。
static func _tally(log: Array, me: String, rows: Array, got: Array) -> void:
	var kids := {}
	for e in log:
		var c := int(e["c"])
		if c >= 0:
			if not kids.has(c):
				kids[c] = []
			kids[c].append(e)
	for e in log:
		if str(e["s"]) != me or not (str(e["k"]) in ["响", "应"]):
			continue
		var on := "full" if str(e["k"]) == "响" else str(e.get("x", {}).get("on", ""))
		for r in rows.size():
			if str(rows[r]["on"]) != on:
				continue
			var ks := []
			for ch in kids.get(int(e["i"]), []):
				if str(ch["k"]) != "没成" and str(ch["k"]) != "到头":
					ks.append(str(ch["k"]))
			if ks.is_empty():
				continue
			got[r]["fired"] += 1
			for a in rows[r]["do"]:
				var want: Array = KINDS.get(str(a["a"]), ["*"])   # 没列的动作：这一下引出任何一件事就算成
				for k in ks:
					if want.has("*") or want.has(k):
						got[r]["acts"][str(a["a"])] = int(got[r]["acts"].get(str(a["a"]), 0)) + 1
						break


func _initialize() -> void:
	var db: Dictionary = D.db()["items"]
	var fails := []
	for case in CASES:
		var def: Dictionary = db[case["id"]]
		var rows := _rows(def, int(case["tier"]))
		var got := []
		for r in rows:
			got.append({"fired": 0, "acts": {}})
		var plays := []
		for f in case["foe"]:
			plays.append([case["me"], f])
		plays.append_array(case.get("also", []))
		for pair in _plays(plays):
			var me := _side(pair[0], db, case, pair[3])
			var tag := "0:%d" % int(me["hero"])
			var foe := _side(pair[1], db, case, pair[4])
			var line: int = pair[2]
			var res := Battle.run(me, foe, {"line": line, "log": true})
			if res.has("error"):
				fails.append("%s：%s" % [def["name"], res["error"]])
				break
			_tally(res["log"], tag, rows, got)
			if OS.get_cmdline_user_args().has("--dump=%s" % case["id"]):
				print("---- line %d winner %d ticks %d" % [line, res["winner"], res["ticks"]])
				for e in res["log"]:
					if not (str(e["k"]) in ["水", "压"]):
						print("    ", e)
		var tier_name: String = ["薄", "厚", "实", "沉"][int(case["tier"])]
		for r in rows.size():
			var miss := []
			for a in rows[r]["do"]:
				if int(got[r]["acts"].get(str(a["a"]), 0)) == 0:
					miss.append(str(a["a"]))
			var ok: bool = got[r]["fired"] > 0 and miss.is_empty()
			print("  %s %s（%s档）第 %d 行 %s：响 %d 次 %s%s" % ["✓" if ok else "✗", def["name"], tier_name, r + 1,
				rows[r]["on"], got[r]["fired"], got[r]["acts"], "" if miss.is_empty() else " 没成过 %s" % [miss]])
			if not ok:
				fails.append("%s（%s档）第 %d 行" % [def["name"], tier_name, r + 1])
	print("逐件真打：%d 件次，没发生过的 %d 行" % [CASES.size(), fails.size()])
	fails.append_array(_probes(db))
	for f in fails:
		print("  ✗ ", f)
	quit(1 if fails.size() > 0 else 0)


static func _plays(pairs: Array) -> Array:
	var out := []
	for p in pairs:
		if p.size() > 2:                       # 给定离水值和两边的钱的一局
			out.append(p)
			continue
		for line in LINES:
			out.append([p[0], p[1], line, 2, 2])
	return out


# ---------- 光看「发生过」看不出来的几条，量数 ----------

## 打一场，回 [日志, 主角在日志里的写法]。
static func _log_of(db: Dictionary, me_rows: Array, foe_rows: Array, case: Dictionary, line: int) -> Array:
	var me := _side(me_rows, db, case)
	var res := Battle.run(me, _side(foe_rows, db, case), {"line": line, "log": true})
	return [res.get("log", []), "0:%d" % int(me["hero"])]


## 主角引出来的事件，按种类挑。
static func _by_hero(got: Array, kind: String) -> Array:
	var mine := {}
	var out := []
	for e in got[0]:
		if str(e["s"]) == got[1] and str(e["k"]) in ["响", "应"]:
			mine[int(e["i"])] = true
		elif mine.has(int(e["c"])) and str(e["k"]) == kind:
			out.append(e)
	return out


static func _sum(evs: Array) -> int:
	var n := 0
	for e in evs:
		n += int(e["n"])
	return n


static func _probes(db: Dictionary) -> Array:
	var bad := []
	var mid := [["lengbandeng", 1], ["@", 0], ["menban", 1]]
	# 香蕉皮厚档：对面中段的只往里推（到近段），一次也不往梢段推
	var inward := 0
	for line in LINES:
		for f in [FOE_PLAIN, FOE_SLOW]:
			for e in _by_hero(_log_of(db, mid, f, {"id": "xiangjiaopi", "tier": 1}, line), "移"):
				var src := str(e["o"])
				var dst := str(e["x"].get("to", ""))
				if src.begins_with("1/2/") and dst.begins_with("1/3/"):
					bad.append("香蕉皮厚档把对面中段推到了梢段：%s" % [e])
				if src.begins_with("1/2/") and dst.begins_with("1/1/"):
					inward += 1
	if inward == 0:
		bad.append("香蕉皮厚档一次也没把对面中段往里推")
	# 拖网实档：只把梢段的拖下水，不往梢段送；兜回来的落在我近段
	for line in LINES:
		var got := _log_of(db, mid, FOE_SLOW, {"id": "tuowang", "tier": 2}, line)
		for e in _by_hero(got, "移"):
			if str(e["x"].get("to", "")).begins_with("1/3/"):
				bad.append("拖网实档把对面的块送到了梢段：%s" % [e])
		for e in _by_hero(got, "落"):
			if not str(e["o"]).begins_with("0/1/"):
				bad.append("拖网实档兜回来的没落在我近段：%s" % [e])
	# 铁环沉档：钉的数随晚数涨
	var nail := []
	for nights in [0, 3]:
		var nails := _by_hero(_log_of(db, mid, FOE_SLOW, {"id": "tiehuan", "tier": 3, "nights": nights}, 120), "钉")
		nail.append(int(nails[0]["n"]) if nails.size() > 0 else 0)   # 头一次钉：后面几次跟着局面走，不好比
	if nail[1] <= nail[0]:
		bad.append("铁环沉档捎了三晚钉的 %d 不比没捎的 %d 多" % [nail[1], nail[0]])
	# 抽屉：我这边套着的越多攒得越多
	var plain := [["lengbandeng", 0], ["@", 0], ["menban", 0]]
	var nested := [["kaqiao", 0, "gundan"], ["@", 0], ["xuanhu", 0, "gundan"]]
	var st := []
	for me in [plain, nested]:
		var evs := _by_hero(_log_of(db, me, FOE_SLOW, {"id": "chouti", "tier": 0}, 140), "攒")
		st.append(int(evs[0]["n"]) if evs.size() > 0 else 0)
	if st[1] <= st[0]:
		bad.append("抽屉旁边套着两件时一次攒 %d，不比没套的 %d 多" % [st[1], st[0]])
	# 套着的滚蛋真动了：主角落的是方，滚蛋落的是圆
	for id in ["xuanhu", "jiacenghu", "kaqiao"]:
		var me := [["gundan", 1], ["@", 0], ["daoguaping" if id == "jiacenghu" else "menban", 1]]
		var round := 0
		for line in LINES:
			for e in _by_hero(_log_of(db, me, FOE_SLOW, {"id": id, "tier": 0, "inner": "gundan"}, line), "落"):
				if str(e["o"]).ends_with("/圆"):
					round += 1
		if round == 0:
			bad.append("%s 肚里的滚蛋一次也没落圆" % db[id]["name"])
	print("量数：香蕉皮往里推 %d 次，铁环钉 %s，抽屉攒 %s" % [inward, nail, st])
	return bad
