extends RefCounted
## 读取 data/campfire/ 下的 JSON 数据（同伴、战斗、约定、对白），并检查数据是否完整。

const Pact := preload("res://scripts/pact/pact.gd")
const PactUnit := preload("res://scripts/pact/pact_unit.gd")
const PactBattle := preload("res://scripts/pact/pact_battle.gd")

const DATA_DIR := "res://data/campfire/"

var party := {}
var battles := {}
var pacts := {}
var story := {}
var names := {}  # id -> 显示名


static func load_default():
	var d = load("res://scripts/pact/game_data.gd").new()
	d.party = _read_json(DATA_DIR + "party.json")
	d.battles = _read_json(DATA_DIR + "battles.json")
	d.pacts = _read_json(DATA_DIR + "pacts.json")
	d.story = _read_json(DATA_DIR + "story.json")
	d.pacts.erase("_说明")
	d.battles.erase("_说明")
	for uid in d.party["units"]:
		d.names[uid] = d.party["units"][uid]["name"]
	for bid in d.battles:
		for e in d.battles[bid]["enemies"]:
			d.names[e["id"]] = e["name"]
	return d


static func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("读不到数据文件：%s" % path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("数据文件不是合法的 JSON 对象：%s" % path)
		return {}
	return parsed


func companion(cid: String) -> Dictionary:
	for c in party["companions"]:
		if c["id"] == cid:
			return c
	return {}


func bottom_line_text(cid: String, line_id: String) -> String:
	for b in companion(cid).get("bottom_lines", []):
		if b["id"] == line_id:
			return b["text"]
	return line_id


func make_pact(pact_id: String):
	return Pact.from_dict(pact_id, pacts[pact_id])


func card_text(pact_id: String) -> String:
	return make_pact(pact_id).card_text(names)


## 按数据建一场战斗。wounds：id → true 表示带伤（开场只有一半生命）。
func build_battle(battle_id: String, pact_ids: Array, debts: Array, wounds: Dictionary, absent: Array = [], owed_lives: Array = []):
	var b = PactBattle.new()
	var bd: Dictionary = battles[battle_id]
	b.battle_id = battle_id
	b.battle_name = bd["name"]
	b.climb_time = float(bd.get("climb_time", 0))
	for uid in party["order"]:
		if absent.has(uid):
			continue
		var u = PactUnit.from_dict(uid, "ally", party["units"][uid])
		if wounds.get(uid, false):
			u.hp = int(ceil(u.max_hp * 0.5))
		b.add_unit(u)
	for e in bd["enemies"]:
		b.add_unit(PactUnit.from_dict(e["id"], "enemy", e))
	for pid in pact_ids:
		b.add_pact(make_pact(pid))
	b.debts = debts.duplicate(true)
	b.owed_lives = owed_lives.duplicate(true)
	return b


## 数据自检：返回问题列表。
func validate() -> Array[String]:
	var problems: Array[String] = []
	var unit_ids: Array = party.get("order", [])
	for pid in pacts:
		problems.append_array(Pact.validate_dict(pid, pacts[pid], unit_ids))
	return problems
