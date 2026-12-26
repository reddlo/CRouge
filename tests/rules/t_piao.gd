## 斗里的水论瓢不论格（剧情线 7ddccdc3）：架子论格，斗里的水论瓢。
## 扫全部物品、零件、板材、凹痕、托付、毛病、住户、野物、对手的说明，和每件每档拼出来的卡面，
## 出现「舀…格」「洒…格」「斗…格」或指水的「第几格」就算没过。
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")
const Live := preload("res://src/rules/phrase_live.gd")
const IO := preload("res://src/rules/data_io.gd")

const DIRS := ["res://data/items", "res://data/foes", "res://data/parts"]
const FILES := ["res://data/systems/parts.json", "res://data/systems/planks.json", "res://data/systems/dents.json",
	"res://data/systems/quests.json", "res://data/systems/flaws.json", "res://data/systems/handles.json",
	"res://data/run/people.json", "res://data/run/wilds.json", "res://data/run/quests.json",
	"res://data/run/planks.json"]
## 指水的「格」：舀、洒、斗、退后面几个字内的格；没有「架」字挡着的「第几格」也算（架上的位置写「架上第几格」）
const WATER := "(舀|洒|斗|退)[^。，、；！？\"架]{0,6}格"
const NTH := "(?<!架上)(?<!架子)第[一二两三四五六七八九十0-9{}a-z ]+格"


static func run() -> bool:
	var water := RegEx.create_from_string(WATER)
	var nth := RegEx.create_from_string(NTH)
	var bad: Array = []
	var paths: Array = FILES.duplicate()
	for d in DIRS:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".json"):
				paths.append("%s/%s" % [d, f])
	var strings := 0
	for p in paths:
		if not FileAccess.file_exists(p):
			bad.append("%s：文件不在" % p)
			continue
		var found: Array = []
		_walk(IO.load_json(p), found)
		strings += found.size()
		for s in found:
			var why := _hit(str(s), water, nth)
			if why != "":
				bad.append("%s：%s" % [p.get_file(), why])
	var cards := 0
	var cat: RefCounted = CatalogT.default_catalog()
	for id in cat.items.keys():
		for tier in 4:
			if cat.get_c(id, tier) == null:
				continue
			var side := {"cells": 9, "items": [{"id": "blank1", "tier": 1, "cell": 3}, {"id": id, "tier": tier, "cell": 4}]}
			var c: Dictionary = Live.side_cards(side)[1]
			cards += 1
			var text := ""
			for l in c["lines"]:
				text += "%s：%s %s（%s）\n" % [l["on"], l["do"], l["to"], l["limit"]]
			for t in c["terms"]:
				text += str(t) + "\n"
			var why := _hit(text, water, nth)
			if why != "":
				bad.append("%s 档%d 卡面：%s" % [c["name"], tier, why])
	for line in bad.slice(0, 12):
		print("    " + line)
	print("  带「格」的说明 %d 条、卡面 %d 张：斗里的水写成格 %d 处" % [strings, cards, bad.size()])
	return bad.is_empty()


static func _walk(v: Variant, out: Array) -> void:
	if v is Dictionary:
		for k in v:
			if k != "id":
				_walk(v[k], out)
	elif v is Array:
		for x in v:
			_walk(x, out)
	elif v is String and str(v).contains("格"):
		out.append(v)


static func _hit(s: String, water: RegEx, nth: RegEx) -> String:
	for re in [water, nth]:
		var m: RegExMatch = re.search(s)
		if m:
			var at := m.get_start()
			return "「%s」在「%s」" % [m.get_string(), s.substr(maxi(0, at - 10), 30)]
	return ""
