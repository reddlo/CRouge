## 逐件真打（随机阵容版）：每件按 1 级和解锁那一级，放进随机阵容打 GAMES 场，卡上每一行都得真发生过。
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/items/fight_all.gd [-- id1 id2 …]
## 不写编号就查全表。阵容、离水值、钱都由固定种子定，重跑结果不变。没发生过的行列出来，以 1 退出。
## 有的行只在特定局面才会发生（比如「右边没有物品时」），随机阵容碰不上就列出来人工看，不算错就写进 KNOWN。
extends SceneTree

const Battle := preload("res://src/rules/battle.gd")
const D := preload("res://src/systems/sys_data.gd")
const F := preload("res://tests/items/fight_cards.gd")

const GAMES := 60
const CELLS := 9
## 要多打几场才碰得上的（自己的气泡被戳破、我方水白白流掉时对方外侧正好有块；半截墙 1 级要打到水位过半、
## 破车轮 3 级要第三下时内侧正好有圆球，60 场碰不上、300 场都发生过：是测试场数旧了，物品没坏）
const MORE := {"guduping": 300, "wagou": 300, "jiacenghu": 300, "maoqiu": 300, "pianshi": 300, "banjieqiang": 300, "pochelun": 300, "beihuangweng": 300}
## 随机阵容碰不上、人工看过确实会发生的行：编号 → 行号（从 1 数）
## 随机阵容碰不上、另外核过的行：砂锅 3 级解封那行（fight_cards 里摆了瓶塞专门打过）；
## 备荒瓮「装水装到一半断了」、箍桶 4 级「相邻物品里面那件」要特定局面，这两件这次没改那几行。
const KNOWN := {"shaguo": [2], "beihuangweng": [2, 3], "gutong": [3]}


func _initialize() -> void:
	var db: Dictionary = D.db()["items"]
	var ids: Array = OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = db.keys()
		ids.sort()
	var pool: Array = db.keys().filter(func(i): return not str(i).begins_with("blank"))
	pool.sort()
	var fails := []
	for id in ids:
		var def: Dictionary = db[id]
		var tiers := [0]
		var st: Dictionary = def.get("star", {})
		if not st.is_empty():
			tiers.append(int(st["tier"]))
		for tier in tiers:
			var rows := F._rows(def, tier)
			var got := []
			for r in rows:
				got.append({"fired": 0, "acts": {}})
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(id) + str(tier))
			for g in int(MORE.get(id, GAMES)):
				var me := _lineup(rng, pool, db, str(id), tier, g % 3)
				var foe := _lineup(rng, pool, db, "", 0, 0)
				var res := Battle.run(me["side"], foe["side"], {"line": 60 + rng.randi() % 100, "log": true})
				if res.has("error"):
					continue
				F._tally(res["log"], "0:%d" % int(me["hero"]), rows, got)
			for r in rows.size():
				var miss := []
				for a in rows[r]["do"]:
					if int(got[r]["acts"].get(str(a["a"]), 0)) == 0:
						miss.append(str(a["a"]))
				if (got[r]["fired"] == 0 or not miss.is_empty()) and not (KNOWN.get(id, []) as Array).has(r + 1):
					fails.append("%s「%s」%d级 第 %d 行 %s：响 %d 次，没成过 %s" % [id, def["name"], tier + 1, r + 1, rows[r]["on"], got[r]["fired"], miss])
	for f in fails:
		print("  ✗ ", f)
	print("随机阵容真打：%d 件，没发生过的 %d 行" % [ids.size(), fails.size()])
	quit(1 if fails.size() > 0 else 0)


## 一边随机阵容；hero 不空就把它放在第 where+1 个位置（0 最里，1 中间，2 尽量靠外）。
static func _lineup(rng: RandomNumberGenerator, pool: Array, db: Dictionary, hero: String, tier: int, where: int) -> Dictionary:
	var items := []
	var cell := 1
	var hero_cell := -1
	var hero_at: int = [1, 4, 7][where]
	var guard := 0
	while cell <= CELLS and guard < 40:
		guard += 1
		var id: String = pool[rng.randi() % pool.size()]
		var t := rng.randi() % 3
		if hero != "" and hero_cell < 0 and cell >= hero_at:
			id = hero
			t = tier
		var c := int(db[id]["cells"])
		if cell + c - 1 > CELLS:
			if id == hero:
				hero_at = 1
			continue
		if id == hero:
			hero_cell = cell
		var it := {"id": id, "tier": t, "cell": cell}
		if id == hero and c > 1 and JSON.stringify(db[id]).contains("\"shake\""):
			it["inner"] = {"id": "gundan", "tier": 0}     # 要抖肚里那件的，里面放一个木蛋
		if rng.randi() % 4 == 0:
			cell += c + 1                       # 偶尔空一格，好让「没有物品时」这类有机会
		else:
			cell += c
		items.append(it)
	if hero != "" and hero_cell < 0:            # 没放下就挤到最里
		items = [{"id": hero, "tier": tier, "cell": 1}]
		hero_cell = 1
	return {"side": {"cells": CELLS, "money": rng.randi() % 8, "items": items}, "hero": hero_cell}
