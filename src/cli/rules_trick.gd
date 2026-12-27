## 住户的招和真打对不对得上（试玩三第 4 条，给剧情线用）。
## 每套带 trick 的住户阵容（data/foes/d*.json，野物 data/foes/wild.json 按天各一套），对随机的我真打 FIGHTS 场，
## 列出它对我这边做过什么（按物品分），再拿 trick 那句里的动词、物品名去对：
##   - 招里说的动作，二十场一次也没对我做过；
##   - 招里点名的物品，二十场一次也没动过；
##   - 招里说「不碰你」，却碰过；
##   - 对我做得最多的那件事，招里一个字没提（只列出来，算提醒）。
## 用法：Godot_console --headless --path . --script res://src/cli/rules_trick.gd [-- --only=d3-01] [-- --all] [-- --json=res://路径]
## 默认只印对不上的；--all 每套都印。
extends SceneTree

const T := preload("res://src/rules/types.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const Battle_ := preload("res://src/rules/battle.gd")
const Core := preload("res://src/rules/b_core.gd")
const IO := preload("res://src/rules/data_io.gd")

const FIGHTS := 20
## 对我做的事：日志的 k、how → 人话。没列的照「k·how」原样印。
const SAY := {
	"落": "往我这边落块", "落·气": "往我板底顶气", "口·糊": "糊住我的物品", "口·盖": "盖住我的物品", "口·敞": "让我的物品敞开",
	"减·敲": "敲掉我的块", "减·推": "把我的块推进水里", "移·推": "推我的块", "减·吞": "吞掉我的块", "减·戳": "戳破我的气",
	"移·裂": "劈开我的块", "减·裂": "劈开我的块（掉水）", "移·吹": "吹走我的气", "移·换": "和我对换块", "移·滚": "让我的圆块滚",
	"减·滚": "让我的圆块滚进水里", "变": "把我的块变了形", "加·按住": "按住我的一段", "抽": "抽走我的水", "臂": "改我那段的倍数",
	"减·掉": "让我的块掉进水里", "移·并": "并我的块", "钉": "钉住我的块", "加·钉": "钉住我的块", "抢": "抢我的声",
	"减·漏": "漏掉我的块", "落·糊掉下来": "糊掉下来的软泥落在我这边", "加·百分比": "改我物品的力道", "断": "洒掉我斗里的水", "斗": "改我的斗",
}
## 招里的字 → 要见到的事（任一）
const WORDS := {
	"糊": ["口·糊"], "盖": ["口·盖"], "敲": ["减·敲"], "劈": ["移·裂", "减·裂"], "裂": ["移·裂", "减·裂"],
	"吞": ["减·吞"], "抽": ["抽"], "换": ["移·换"], "戳": ["减·戳"], "按住": ["加·按住"], "吹": ["移·吹"],
	"推": ["减·推", "移·推"], "冲": ["减·推", "移·推", "减·敲"], "钉": ["钉", "加·钉"], "洒": ["断"],
	# 15-plain-text 的新说法
	"减速": ["口·糊"], "封住": ["口·盖"], "固定": ["钉", "加·钉"], "削": ["减·敲"], "吃掉": ["减·吞"],
	"拆": ["移·裂", "减·裂"], "戳破": ["减·戳"], "倒退": ["抽"], "交换": ["移·换"], "气泡": ["落·气", "减·戳", "移·吹"],
	"推不走": ["加·按住"],
}
const HANDS_OFF := ["不碰你", "不动你", "不惹你", "碰都不碰"]


func _init() -> void:
	var only := ""
	var all := false
	var json_out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
		elif a == "--all":
			all = true
		elif a.begins_with("--json="):
			json_out = a.substr(7)
	var cat: RefCounted = CatalogT.default_catalog()
	var sets := _sets()
	var bad := 0
	var rows: Array = []
	for s in sets:
		if only != "" and s["id"] != only:
			continue
		var seen := _fight(cat, s)
		var why := _judge(cat, s, seen)
		rows.append({"id": s["id"], "who": s["who"], "day": s["day"], "trick": s["trick"], "did": seen, "bad": why})
		if not why.is_empty():
			bad += 1
		if all or not why.is_empty():
			_print(cat, s, seen, why)
	print("共 %d 套带招的住户、野物，各真打 %d 场：对不上 %d 套" % [rows.size(), FIGHTS, bad])
	if json_out != "":
		var f := FileAccess.open(json_out, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows, " "))
	quit(0)


## 全部带招的阵容：{id, who, day, trick, items}
func _sets() -> Array:
	var out: Array = []
	for day in range(1, 9):
		var path := "res://data/foes/d%d.json" % day
		if not FileAccess.file_exists(path):
			continue
		for x in IO.load_json(path):
			if str(x.get("trick", "")) != "":
				out.append({"id": x["id"], "who": x.get("who", ""), "day": day, "trick": x["trick"], "items": x["items"]})
	if FileAccess.file_exists("res://data/foes/wild.json"):
		for w in IO.load_json("res://data/foes/wild.json"):
			if str(w.get("trick", "")) == "":
				continue
			for d in w.get("by_day", {}):
				out.append({"id": "%s@%s" % [w["id"], d], "who": w.get("name", ""), "day": int(d), "trick": w["trick"],
					"items": w["by_day"][d]})
	return out


## 打 FIGHTS 场：物品格 → {事 → 次数}；"any" 记它动过几回（响、应之外做成了的事）。
func _fight(cat: RefCounted, s: Dictionary) -> Dictionary:
	var foe_items: Array = []
	var cell := 1
	for g in s["items"]:
		foe_items.append({"id": g["id"], "tier": int(g.get("tier", 0)), "cell": cell})
		cell += int(cat.items[g["id"]]["cells"]) if cat.items.has(g["id"]) else 1
	var pool: Array = cat.items.keys()
	pool.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(s["id"]))
	var lines: Array = cat.rules["water_line"]
	var line := int(lines[mini(int(s["day"]) - 1, lines.size() - 1)])
	var tier := 0 if int(s["day"]) <= 2 else (1 if int(s["day"]) <= 5 else 2)
	var seen := {}
	for n in FIGHTS:
		var me := {"cells": 9, "money": rng.randi_range(0, 20), "items": _random_side(rng, cat, pool, tier)}
		var foe := {"cells": 9, "items": foe_items}
		var b := Core.new()
		var err := Battle_.setup(b, IO.norm(me), IO.norm(foe), {"line": line, "log": true}, cat)
		if err == "":
			b.run_all()
			_collect(b.events, seen)
		b.release()
	return seen


func _random_side(rng: RandomNumberGenerator, cat: RefCounted, pool: Array, tier: int) -> Array:
	var out: Array = []
	var cell := 1
	while cell <= 9:
		var id: String = pool[rng.randi_range(0, pool.size() - 1)]
		var w := int(cat.items[id]["cells"])
		if cell + w - 1 > 9 or rng.randi_range(0, 5) == 0:
			cell += 1
			continue
		out.append({"id": id, "tier": tier, "cell": cell})
		cell += w
	return out


const QUIET := ["没成", "到头", "应", "响", "压", "开场", "水", "白流"]


func _collect(log: Array, seen: Dictionary) -> void:
	for ev in log:
		var who: String = str(ev["s"])
		if not who.begins_with("1:"):
			continue
		var k: String = ev["k"]
		if k in QUIET:
			continue
		if not seen.has(who):
			seen[who] = {"any": 0}
		seen[who]["any"] = int(seen[who]["any"]) + 1
		var o := str(ev.get("o", ""))
		if not (o.begins_with("0/") or o.begins_with("0:") or o == "0"):
			continue
		var how: String = str(ev.get("x", {}).get("how", ""))
		var label := k if how == "" else "%s·%s" % [k, how]
		if k == "落" and o.ends_with("气"):
			label = "落·气"
		seen[who][label] = int(seen[who].get(label, 0)) + 1


## 对不上的说明（空的就是对得上）。
func _judge(cat: RefCounted, s: Dictionary, seen: Dictionary) -> Array:
	var out: Array = []
	var trick: String = s["trick"]
	var on_me := {}
	for who in seen:
		for label in seen[who]:
			if label != "any":
				on_me[label] = int(on_me.get(label, 0)) + int(seen[who][label])
	for w in WORDS:
		if _says_to_me(trick, w) and not WORDS[w].any(func(l): return on_me.has(l)):
			out.append("招里说「%s」，%d 场一次也没对我这么做过" % [w, FIGHTS])
	var by_name := {}                                  # 同名几件合起来看
	var cell := 1
	for g in s["items"]:
		var name := str(cat.items.get(g["id"], {}).get("name", g["id"]))
		var ref := "1:%d" % cell
		cell += int(cat.items.get(g["id"], {}).get("cells", 1))
		if not by_name.has(name):
			by_name[name] = {"any": 0, "me": {}}
		by_name[name]["any"] = int(by_name[name]["any"]) + int(seen.get(ref, {}).get("any", 0))
		for label in seen.get(ref, {}):
			if label != "any":
				by_name[name]["me"][label] = int(by_name[name]["me"].get(label, 0)) + int(seen[ref][label])
	for name in by_name:
		if trick.contains(name) and int(by_name[name]["any"]) == 0:
			out.append("招里点名的%s，%d 场一次也没动过" % [name, FIGHTS])
	for h in HANDS_OFF:                                # 「某某不碰你」只管同一句里点名的那几件；没点名就管整套
		if not trick.contains(h):
			continue
		var clause := ""
		for part in RegEx.create_from_string("[，。；！？]").sub(trick, "|", true).split("|"):
			if part.contains(h):
				clause = part
		var named: Array = by_name.keys().filter(func(n): return clause.contains(n))
		var touched := {}
		for name in (named if not named.is_empty() else by_name.keys()):
			for label in by_name[name]["me"]:
				touched[label] = int(touched.get(label, 0)) + int(by_name[name]["me"][label])
		if not touched.is_empty():
			out.append("招里说「%s」，可它对我做过：%s" % [h, _list(touched)])
	return out


## 这句里「你」是被做的那个：「糊你」「你最重那堆」算；「你推它」「你舀到半截」里你是动手的，不算。
const YOU_DO := ["推", "敲", "舀", "拿", "摆", "挂", "压", "多", "就", "也", "要", "会", "能", "一", "买"]


func _you_object(c: String) -> bool:
	var at := c.find("你")
	while at >= 0:
		if not c.substr(at + 1, 1) in YOU_DO:
			return true
		at = c.find("你", at + 1)
	return false


## 招里说它对「你」做了 w：按逗号句号分句，句子里有「你」、而且「你」不是打头的主语（「你推它敲它的块」是说你），
## 才算。「不糊你」「糊不上」这类否定，「敲洒」里的敲（是敲锣），不算。
func _says_to_me(trick: String, w: String) -> bool:
	for part in RegEx.create_from_string("[，。；、！？]").sub(trick, "|", true).split("|"):
		var c: String = part
		var at := c.find(w)
		if at < 0 or not _you_object(c):
			continue
		if at > 0 and c.substr(at - 1, 1) in ["不", "没", "别"]:
			continue
		if c.substr(at + w.length(), 1) == "不" or (w == "敲" and c.substr(at + 1, 1) == "洒"):
			continue
		return true
	return false


func _list(d: Dictionary) -> String:
	var keys: Array = d.keys()
	keys.sort_custom(func(a, b): return int(d[a]) > int(d[b]))
	return "、".join(keys.map(func(k): return "%s %d 次" % [SAY.get(k, k), int(d[k])]))


func _print(cat: RefCounted, s: Dictionary, seen: Dictionary, why: Array) -> void:
	print("【%s %s 第 %d 晚】招：%s" % [s["id"], s["who"], s["day"], s["trick"]])
	var cell := 1
	for g in s["items"]:
		var it: Dictionary = cat.items.get(g["id"], {})
		var ref := "1:%d" % cell
		cell += int(it.get("cells", 1))
		var did: Dictionary = seen.get(ref, {}).duplicate()
		var any := int(did.get("any", 0))
		did.erase("any")
		print("    %s%s：%s" % [it.get("name", g["id"]), "薄厚实沉"[int(g.get("tier", 0))],
			("对我：" + _list(did)) if not did.is_empty() else ("只顾自己（动过 %d 回）" % any if any else "一回没动")])
	for w in why:
		print("  ✗ " + w)
