extends RefCounted
## 退出重进（长跑验收用，tests/shell/longplay.py 驱动）：自动玩每走到一种还没试过的页面，记下这一刻的局面，
## 走外壳自己的「保存并退出」；下一次带同一个 --data 启动时点「继续」，进来以后跟记下的局面逐项对。
## 计划和结果都在 --exits 指的那个 JSON 里：{"todo":[种类…], "done":{种类:{ok,…}}, "pending":{kind, snap}}。

const KINDS := ["开场","地图","商店","木板店","配件店","改装台","事件","托付","睡前","战斗中","战斗结算","过夜","结局","图鉴"]

var path: String = ""
var data: Dictionary = {}

func _init(file: String) -> void:
	path = file
	var text := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	data = parsed if parsed is Dictionary else {"todo": KINDS.duplicate(), "done": {}}
	if not data.has("done"):
		data["done"] = {}

func save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, " "))

func pending() -> Dictionary:
	return data.get("pending", {}) if data.get("pending") is Dictionary else {}

func wants(kind: String) -> bool:
	return kind != "" and (data.get("todo", []) as Array).has(kind) and not (data.done as Dictionary).has(kind) and pending().is_empty()

## 这张画面算哪一种（外壳的层和界面上开着的层都看）。
static func kind_of(m: Node) -> String:
	var v: Dictionary = m.shown
	var phase := str(v.get("phase", ""))
	var page: Control = m.stage.page()
	var overlay := str(page.get("overlay")) if page != null and "overlay" in page else ""
	if phase == "seen":
		return "图鉴"
	if overlay == "quests":
		return "托付"
	if phase == "shop" and overlay == "service":
		return "配件店"
	if phase == "shop" and overlay in ["swap", "unflaw", "scrap"]:
		return "改装台"
	if phase == "map" and not m.state.is_empty() and int(m.state.get("day", 0)) == 1 and int(m.state.get("step", 0)) <= 1:
		return "开场"   # 新一局的头一页（开了难度时是「弯法」页 handle）
	return {"handle": "开场", "map": "地图", "shop": "商店", "plank": "木板店", "event": "事件", "rack": "睡前",
		"night": "过夜", "end": "结局"}.get(phase, "")

## 局面：骨架状态按存盘那样过一遍 JSON（数字统一成整数），再挑出玩家看得见的几样单独写。
static func snap(m: Node, kind: String) -> Dictionary:
	var s: Dictionary = RunData._ints(JSON.parse_string(JSON.stringify(m.state))) if not m.state.is_empty() else {}
	# 当晚对手从骨架的那一页取（开着图鉴这类外壳层时 m.shown 是那一层，没有对手）
	var v: Dictionary = RunFlow.view(m.state) if not m.state.is_empty() else {}
	var top: Dictionary = v.get("top", {})
	var foe: Variant = top.get("foe", top.get("tonight", ""))
	var now: Dictionary = s.get("now", {}) if s.get("now") is Dictionary else {}
	return {"kind": kind, "phase": str(s.get("phase", "")), "day": int(s.get("day", 0)), "step": int(s.get("step", 0)),
		"money": int(s.get("money", 0)), "high": int(s.get("high", 0)),
		"shelf": _items(s.get("shelf", [])), "bag": _items(s.get("bag", [])),
		"foe": str(foe.get("show", foe.get("name", ""))) if foe is Dictionary else str(foe),
		"event": "%s/%s" % [now.get("scene", now.get("id", "")), now.get("step", now.get("line", ""))],
		"log": hash(JSON.stringify(now.get("log", now.get("battle", null)))),
		"state": JSON.stringify(s, "", true).sha256_text()}

static func _items(list: Variant) -> Array:
	var out: Array = []
	if list is Array:
		for c: Variant in list:
			if c is Dictionary:
				out.append("%s/%d/%d" % [c.get("id", ""), int(c.get("tier", 0)), int(c.get("cell", 0))])
	return out

## 记下来，准备退出。
func leave(m: Node, kind: String) -> void:
	data["pending"] = {"kind": kind, "snap": snap(m, kind), "page": kind_of(m), "at": Time.get_unix_time_from_system()}
	save()

## 重进以后比：同一处（页面种类回到同一个骨架阶段）、金币、架子、背包、当晚对手、事件进度、整份状态。
func check(m: Node) -> Dictionary:
	var p := pending()
	var before: Dictionary = RunData._ints(p.get("snap", {}))   # 从 JSON 读回来的数是小数，统一成整数再比
	var after := snap(m, str(p.get("kind", "")))
	var diffs: Array = []
	for k: String in ["phase", "day", "step", "money", "high", "shelf", "bag", "foe", "event", "log", "state"]:
		if str(before.get(k)) != str(after.get(k)):
			diffs.append("%s：%s → %s" % [k, before.get(k), after.get(k)])
	var page_now := kind_of(m)
	var r := {"ok": diffs.is_empty(), "diffs": diffs, "page_before": p.get("page", ""), "page_after": page_now,
		"phase": after.phase, "day": after.day, "money": after.money}
	data.done[str(p.get("kind", ""))] = r
	data.erase("pending")
	save()
	return r
