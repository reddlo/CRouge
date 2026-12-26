class_name RunMorning
## 清早那一屏（14 第 9 条）：这天新开了什么，一句话，对着哪件能马上试。
## 存在状态的 morning 里，界面看完发 {"do":"morning_read"} 才清（契约四第三轮补充）。

const LINES := {
	"merge": ["合档", "同名同档的两件放到一起，合成高一档的一件。"],
	"nest": ["肚子", "小件能装进大件的肚里，托付也装在这儿。"],
	"plank": ["板材", "清早挑一块铺在板上，压的时候整场都在。"],
	"lining": ["衬", "衬垫进一件的肚底，改它接水的样子。"],
}


## 一天开始时算：第一局按放开的表；第五族开了的头一个清早也讲。没有新东西就是 null。
static func build(s: Dictionary) -> Variant:
	var items: Array = []
	if int(s.get("run_no", 1)) <= 1:
		var day := int(s["day"])
		for what in ["merge", "nest", "plank", "lining"]:
			if int(RunRules.FIRST_RUN_DAY.get(what, 0)) == day:
				items.append(_item(s, what))
	if str(s.get("fam5", "")) != "" and not bool(s.get("fam5_told", false)):
		s["fam5_told"] = true
		items.append({"what": "fam5", "name": str(s["fam5"]), "line": "以后摊上会多出：%s" % s["fam5"], "try_uid": 0, "try_text": ""})
	if items.is_empty():
		return null
	return {"title": "第%s天清早" % RunEvents.count_words(int(s["day"])), "items": items}


static func _item(s: Dictionary, what: String) -> Dictionary:
	var row: Array = LINES[what]
	var out := {"what": what, "name": str(row[0]), "line": str(row[1]), "try_uid": 0, "try_text": ""}
	match what:
		"merge":
			for h in s["shelf"] + s["bag"]:
				var ps: Array = RunSys.merge_partners(s, int(h["uid"]))
				if not ps.is_empty():
					out["try_uid"] = int(h["uid"])
					out["try_text"] = "把两件%s放到一起试试" % _name(h)
					break
		"nest":
			for host in s["shelf"] + s["bag"]:
				if RunScenesData.belly_kind(host) != "空":
					continue
				for small in s["shelf"] + s["bag"]:
					if int(small["uid"]) != int(host["uid"]) and RunShelf.cells_of(small) < RunShelf.cells_of(host):
						out["try_uid"] = int(host["uid"])
						out["try_text"] = "把%s拖进%s肚里试试" % [_name(small), _name(host)]
						return out
	return out


static func _name(h: Dictionary) -> String:
	return str(RunData.item(str(h["id"])).get("name", ""))
