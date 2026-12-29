class_name RunLevels
## 物品按 1 级卡面难易分三档：0 简单、1 一般、2 复杂（主人 12-26「看不懂」：头几天只给简单的）。
## 名单以引擎线的 data/items_level.json 为准；没有这份或名单里没有这件时，按卡面估：
## 有冒号的句子（什么时候：做什么）至多一句、总共至多两句、没有括号的是简单；至多两句有冒号、三句以内是一般；其余复杂。

const PATH := "res://data/items_level.json"
const WORDS := {"简单": 0, "一般": 1, "复杂": 2}
## 货池少于这么多件就从别的族补（不出空店，也不三天都是同几件）。
const MIN_POOL := 10

static var _cache: Dictionary = {}


## 这一件是第几档。
static func level(id: String) -> int:
	if _cache.has(id):
		return int(_cache[id])
	var lv := _from_file(id)
	if lv < 0:
		lv = estimate(id)
	_cache[id] = lv
	return lv


static func _from_file(id: String) -> int:
	if not FileAccess.file_exists(PATH):
		return -1
	var d: Variant = RunData.cached_json(PATH, {})
	if not d is Dictionary:
		return -1
	var table: Dictionary = d
	for k in ["items", "levels", "level"]:
		if d.get(k) is Dictionary:
			table = d[k]
	if not table.has(id):
		return -1
	var v: Variant = table[id]
	if v is Dictionary:
		v = v.get("level", v.get("lv", ""))
	if v is int or v is float:
		return clampi(int(v), 0, 2)
	return int(WORDS.get(str(v), -1))


## 按 1 级卡面估（名单到之前用）。
static func estimate(id: String) -> int:
	var says: Array = Phrase.item_card(id, 0).get("says", [])
	var texts: Array = says.map(func(x): return str(x.get("text", "")) if x is Dictionary else str(x))
	var acts: int = texts.filter(func(t): return str(t).contains(": ")).size()
	var paren: bool = texts.any(func(t): return str(t).contains("("))
	if acts <= 1 and texts.size() <= 2 and not paren:
		return 0
	if acts <= 2 and texts.size() <= 3:
		return 1
	return 2


## 这一天给玩家的物品至多到第几档。第一局：1、2 天简单，3、4 天到一般，第 5 天起全开；
## 第二局：第 1 天简单，2、3 天到一般；第三局起不限。
static func max_level(state: Dictionary) -> int:
	var day := int(state.get("day", 1))
	match int(state.get("run_no", 1)):
		1:
			return 0 if day <= 2 else (1 if day <= 4 else 2)
		2:
			return 0 if day <= 1 else (1 if day <= 3 else 2)
	return 2


## 头两天对手架上的东西至多到第几档（简单和一般）。
static func foe_max_level(state: Dictionary) -> int:
	return 1 if int(state.get("day", 1)) <= 2 else 2


static func allowed(state: Dictionary, id: String) -> bool:
	return level(id) <= max_level(state) and (not solo_only(state) or solo(id))


## 单独挂着会不会自己动（items_level.json 的 solo 表：{"solo": {id: true/false}}）。表还没到、或表里没有这件时按会动算。
static func solo(id: String) -> bool:
	if not FileAccess.file_exists(PATH):
		return true
	var d: Variant = RunData.cached_json(PATH, {})
	if not d is Dictionary or not d.get("solo") is Dictionary:
		return true
	return bool(d["solo"].get(id, true))


## 第一局第 1、2 天只给单独挂着也会动的（统筹 12-27）；第 3 天起不限。
static func solo_only(state: Dictionary) -> bool:
	return int(state.get("run_no", 1)) <= 1 and int(state.get("day", 1)) <= 2


## 头两天的预制阵容（data/foes 的 d1、d2 和路边战斗的第 1、2 天）里超出简单、一般的：「套 编号 物品 档」，交给模拟台换。
static func foe_offenders() -> Array:
	var out: Array = []
	for d in [1, 2]:
		var path := "res://data/foes/d%d.json" % d
		if FileAccess.file_exists(path):
			for x in RunData.cached_json(path, []):
				for u in x.get("items", []):
					if level(str(u["id"])) > 1:
						out.append("%s %s：%s（复杂）" % [x.get("id", ""), x.get("who", ""), u["id"]])
	if FileAccess.file_exists("res://data/foes/wild.json"):
		for w in RunData.cached_json("res://data/foes/wild.json", []):
			for d in ["1", "2"]:
				for u in w.get("by_day", {}).get(d, []):
					if level(str(u["id"])) > 1:
						out.append("路边 %s 第%s天：%s（复杂）" % [w.get("id", ""), d, u["id"]])
	return out
