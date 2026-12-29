class_name RunMorning
## 清早那一屏（14 第 9 条）：这天新开了什么，一句话，对着哪件能马上试。
## 存在状态的 morning 里，界面看完发 {"do":"morning_read"} 才清（契约四第三轮补充）。

const LINES := {
	"merge": ["Merge", "Put two of the same together to make one, a level higher."],
	"nest": ["Put inside", "A big item can hold a small one. Deliveries go there too."],
	"plank": ["Planks", "Pick one in the morning. It stays for the whole run."],
	"lining": ["Bonus part", "Fit it on an item to change what it does."],
}


## 一天开始时算：第一局按放开的表；第五族开了的头一个清早也讲。没有新东西就是 null。
static func build(s: Dictionary) -> Variant:
	var items: Array = []
	if int(s.get("run_no", 1)) <= 1:
		var day := int(s["day"])
		for what in ["merge", "nest", "plank", "lining"]:
			if int(_topic(what).get("day", RunRules.FIRST_RUN_DAY.get(what, 0))) == day:
				items.append(_item(s, what))
		for what in _rule_topics():  # 规则页（剧情线 teach.json 里 rule 为 true 的，统筹 12-28）
			var tp := _topic(what)
			if int(tp.get("day", 0)) == day:
				items.append({"what": what, "name": str(tp.get("name", "")), "who": "", "line": str(tp.get("text", "")),
					"pic": str(tp.get("pic", "")), "try_uid": 0, "try_text": str(tp.get("try", ""))})
	if str(s.get("fam5", "")) != "" and not bool(s.get("fam5_told", false)):
		s["fam5_told"] = true
		var f5: Dictionary = _topic("fam5")
		var fn := RunWords.fam_name(str(s["fam5"]))
		items.append({"what": "fam5", "name": fn, "who": str(f5.get("who", "")),
			"line": str(f5.get("text", "Shops now also sell: {fam}")).replace("{fam}", fn),
			"pic": str(f5.get("pic", "")), "try_uid": 0, "try_text": str(f5.get("try", "")),
			"fam": str(s["fam5"]), "show": _fam_show(str(s["fam5"]))})
	if items.is_empty():
		return null
	return {"title": "Morning of day %d" % int(s["day"]), "items": items}


static func _item(s: Dictionary, what: String) -> Dictionary:
	var row: Array = LINES[what]
	var tp := _topic(what)
	var out := {"what": what, "name": str(row[0]), "who": str(tp.get("who", "")), "line": str(tp.get("text", row[1])),
		"pic": str(tp.get("pic", "")), "try_uid": 0, "try_text": str(tp.get("try", ""))}
	match what:
		"merge":
			for h in s["shelf"] + s["bag"]:
				var ps: Array = RunSys.merge_partners(s, int(h["uid"]))
				if not ps.is_empty():
					out["try_uid"] = int(h["uid"])
					out["try_text"] = out["try_text"] if out["try_text"] != "" else "Try putting your two %s together" % _name(h)
					break
		"nest":
			for host in s["shelf"] + s["bag"]:
				if RunScenesData.belly_kind(host) != "空":
					continue
				for small in s["shelf"] + s["bag"]:
					if int(small["uid"]) != int(host["uid"]) and RunShelf.cells_of(small) < RunShelf.cells_of(host):
						out["try_uid"] = int(host["uid"])
						out["try_text"] = out["try_text"] if out["try_text"] != "" else "Try dragging %s into %s" % [_name(small), _name(host)]
						return out
	return out


## 第五族那一课的小图：这一族里一件两格的大件、一件一格的小件（套娃族先拿套盒，画成大盒里套着小件）。
static func _fam_show(fam: String) -> Array:
	var ids: Array = RunData.fam_items(fam)
	var big := "taohe" if fam == "套" and ids.has("taohe") else ""
	var small := ""
	for id in ids:
		var cells := int(RunData.item(str(id)).get("cells", 1))
		if big == "" and cells == 2:
			big = str(id)
		elif small == "" and cells == 1:
			small = str(id)
	var out: Array = []
	for id in [big, small]:
		if id != "":
			var it: Dictionary = RunData.item(id)
			out.append({"id": id, "name": str(it.get("name", "")), "cells": int(it.get("cells", 1)), "tier": 0})
	return out


static func _name(h: Dictionary) -> String:
	return str(RunData.item(str(h["id"])).get("name", ""))


static func _rule_topics() -> Array:
	var path := "res://data/story/teach.json"
	if not FileAccess.file_exists(path):
		return []
	var d: Variant = RunData.cached_json(path, {})
	var out: Array = []
	if d is Dictionary:
		for k in d.get("topics", {}):
			if bool(d["topics"][k].get("rule", false)):
				out.append(str(k))
	return out


## 剧情线写的那一屏（data/story/teach.json 的 topics）：who 说、text 是话、pic 给界面画小图、try 是「现在就能试」。
static func _topic(what: String) -> Dictionary:
	var path := "res://data/story/teach.json"
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = RunData.cached_json(path, {})
	return d.get("topics", {}).get(what, {}) if d is Dictionary else {}
