class_name RunPeople
## 居民：谁住哪儿、帮了谁开哪一族、这一局来哪十二位。数据在 data/run/people.json，没有就用这张底表。

const FALLBACK := [
	{"name": "垫子", "place": "当中", "main": true, "fam5": "晃", "first_run": true},
	{"name": "一堆", "place": "当中", "main": true, "fam5": "套", "first_run": true},
	{"name": "倒倒", "place": "当中", "main": true, "fam5": "溢", "first_run": true},
	{"name": "浅浅", "place": "当中", "main": true, "fam5": "捞", "first_run": true},
	{"name": "封口", "place": "最低处", "main": true, "fam5": "憋", "first_run": true},
	{"name": "晒两天", "place": "晒场", "main": false, "fam5": "顶", "first_run": true},
	{"name": "一肚子", "place": "晒场", "main": false, "fam5": "顶", "first_run": false},
	{"name": "响得很", "place": "晒场", "main": false, "fam5": "顶", "first_run": true},
	{"name": "隔代", "place": "晒场", "main": false, "fam5": "顶", "first_run": true},
	{"name": "撑着", "place": "水口", "main": false, "fam5": "攒", "first_run": true},
	{"name": "拿着呢", "place": "水口", "main": false, "fam5": "攒", "first_run": false},
	{"name": "沾光", "place": "水口", "main": false, "fam5": "攒", "first_run": false},
	{"name": "漏网", "place": "板缝", "main": false, "fam5": "滚", "first_run": true},
	{"name": "别晃", "place": "板缝", "main": false, "fam5": "滚", "first_run": false},
	{"name": "两片", "place": "板缝", "main": false, "fam5": "滚", "first_run": false},
	{"name": "挨个儿", "place": "当中", "main": false, "fam5": "粘", "first_run": false},
	{"name": "先押着", "place": "当中", "main": false, "fam5": "粘", "first_run": false},
	{"name": "过堂", "place": "当中", "main": false, "fam5": "粘", "first_run": true},
	{"name": "没拆", "place": "当中", "main": false, "fam5": "粘", "first_run": true},
	{"name": "掂掂", "place": "当中", "main": false, "fam5": "粘", "first_run": false},
]
## 摆摊的人（摊子去处的摊主），按住处挑。
## 剧情线 stalls.json 给了开口、场面会改摊价的都在这里（审查二 剧情 9：挨个儿、两片、响得很、一肚子、没拆、沾光补上）。
## 不在这一局名单里的照旧不摆（第一局没有掂掂，和剧情线「垫子背上」那段一致）。
## 地点编号给玩家看的英文（22 号「地点」那段）。编号本身不动。
const PLACE_SHOW := {"当中": "Main Street", "当中上头": "Above Main Street", "当中偏高的一边": "High Street", "晒场": "The Yard", "水口": "The Waterside",
	"板缝": "Under the Planks", "板底下": "Under the Planks", "最低处": "The Bottom", "封口家门口": "The Bottom", "盖子上": "The Bottom"}


static func place_show(place: String) -> String:
	return str(PLACE_SHOW.get(place, place))


const STALLS := ["浅浅", "倒倒", "一堆", "撑着", "漏网", "晒两天", "隔代", "掂掂", "先押着",
	"挨个儿", "两片", "响得很", "一肚子", "没拆", "沾光"]


static func all() -> Array:
	var data: Array = RunData.get_all()["people"]
	return data if not data.is_empty() else FALLBACK


static func get_person(name: String) -> Dictionary:
	for p in all():
		if str(p["name"]) == name:
			return p
	return {}


static func fam5_of(name: String) -> String:
	return str(get_person(name).get("fam5", ""))


static func place_of(name: String) -> String:
	return str(get_person(name).get("place", "当中"))


## 这一局来的十二位：第一局固定（06 第 5.4 节），以后五位主角加随机七位。
static func cast(state: Dictionary) -> Array:
	var out: Array = []
	if int(state.get("run_no", 1)) <= 1:
		for p in all():
			if bool(p.get("first_run", false)):
				out.append(str(p["name"]))
		return out
	var rest: Array = []
	for p in all():
		if bool(p.get("main", false)):
			out.append(str(p["name"]))
		else:
			rest.append(str(p["name"]))
	rest = RunRng.shuffled(state, "event", rest)
	return out + rest.slice(0, 12 - out.size())


static func stall_keepers(state: Dictionary) -> Array:
	var day := int(state.get("day", 1))
	var out: Array = STALLS.filter(func(n): return available(state, n) and int(state["people"].get(n, {}).get("closed", 0)) < day)
	return out if not out.is_empty() else ["浅浅"]


static func ensure(state: Dictionary, name: String) -> Dictionary:
	if not state["people"].has(name):
		state["people"][name] = {"met": 0, "flaw": "", "help": 0, "got": [], "away": false, "hollow": false, "closed": 0, "shy": 0, "here": false}
	return state["people"][name]


## 这一局这位在场、没走、说话有人听、没在躲你。
static func available(state: Dictionary, name: String) -> bool:
	var p: Dictionary = state["people"].get(name, {})
	if p.is_empty() or not bool(p.get("here", false)):
		return false
	if bool(p.get("away", false)) or bool(p.get("hollow", false)):
		return false
	return int(p.get("shy", 0)) < int(state.get("day", 1))


## person 动词：away 这一局不再出现；hollow 说话没人听见；closed/shy 记到第几天为止。
static func set_state(state: Dictionary, name: String, key: String, v: Variant, days: int) -> void:
	var p := ensure(state, name)
	match key:
		"closed", "shy":
			p[key] = int(state["day"]) + maxi(1, days) - 1
		_:
			p[key] = v if v != null else true


static func flaw_takers(state: Dictionary) -> int:
	var n := 0
	for name in state["people"]:
		if available(state, name) and str(state["people"][name].get("flaw", "")) == "":
			n += 1
	return n
