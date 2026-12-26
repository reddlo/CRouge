## 「拿掉这件会怎样」（试玩二第 19 条）：同一场再打一遍，只是把这一件拿掉，比早几秒、晚几秒、输赢翻不翻。
## 纯函数，只调规则层。界面拿 words 直接用，也可以拿数自己写。
class_name WhatIf
extends RefCounted

const Battle_ := preload("res://src/rules/battle.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const CN := ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"]


## me、foe、opts 和 Battle.run 一样；side 是拿哪一边（0 我，1 对面），cell 是那件的最里一格；
## 板材写 plank_index（在阵容 planks 里排第几），这时 cell 不看。
## 返回 {base:{winner,ticks}, without:{winner,ticks}, flip, dsec, same, name, words}：
##   dsec 是「拿掉以后」减「原来」的秒数（一位小数，负数是拿掉反而更早结束）；
##   flip 是这一边的输赢变没变；same 是结果完全一样（界面就别提它）；
##   words 站在 side 那边说：「拿掉滚蛋，反而早四秒赢」「没有门板，我会在第 14.9 秒输」，same 时是空串。
static func without(me: Dictionary, foe: Dictionary, opts: Dictionary, side: int, cell: int, plank_index: int = -1) -> Dictionary:
	var quiet := opts.duplicate()
	quiet["log"] = false
	var base := Battle_.run(me, foe, quiet)
	var sides := [me.duplicate(true), foe.duplicate(true)]
	var name := ""
	var data: Dictionary = sides[side]
	if plank_index >= 0:
		var planks: Array = data.get("planks", [])
		if plank_index < planks.size():
			name = _name_of(planks[plank_index])
			planks.remove_at(plank_index)
	else:
		var items: Array = data.get("items", [])
		for k in items.size():
			if int(items[k]["cell"]) == cell:
				name = _name_of(items[k])
				items.remove_at(k)
				break
	var other := Battle_.run(sides[0], sides[1], quiet)
	var res := {"base": {"winner": base["winner"], "ticks": base["ticks"]},
		"without": {"winner": other["winner"], "ticks": other["ticks"]}, "name": name,
		"dsec": (int(other["ticks"]) - int(base["ticks"])) / 10.0,
		"flip": base["winner"] != other["winner"],
		"same": base["winner"] == other["winner"] and base["ticks"] == other["ticks"]}
	res["words"] = words(res, side)
	return res


## 站在 side 那边说一句。
static func words(r: Dictionary, side: int) -> String:
	if r["same"] or r["name"] == "":
		return ""
	var was: int = r["base"]["winner"]
	var now: int = r["without"]["winner"]
	var sec: float = r["without"]["ticks"] / 10.0
	var won := now == side
	var lost := now == 1 - side
	if r["flip"]:
		if lost:
			return "没有%s，我会在第 %.1f 秒输" % [r["name"], sec]
		if won:
			return "拿掉%s，我反而在第 %.1f 秒赢" % [r["name"], sec]
		return "没有%s，这一晚就压平了" % r["name"]
	var d := absf(r["dsec"])
	var amount := _secs(d)
	if was == side:
		return "拿掉%s，反而早%s赢" % [r["name"], amount] if r["dsec"] < 0 else "没有%s，要晚%s才赢" % [r["name"], amount]
	if was == 1 - side:
		return "没有%s，会早%s输" % [r["name"], amount] if r["dsec"] < 0 else "拿掉%s，还能多撑%s" % [r["name"], amount]
	return ""


static func _secs(d: float) -> String:
	var whole := int(round(d))
	if absf(d - whole) < 0.05 and whole <= 10 and whole > 0:
		return "%s秒" % CN[whole]
	return " %.1f 秒" % d


static func _name_of(placed: Dictionary) -> String:
	var def: Variant = placed.get("def", null)
	if def is Dictionary and def.has("name"):
		return def["name"]
	var cat: RefCounted = CatalogT.default_catalog()
	var id: String = str(placed.get("id", ""))
	return cat.items[id]["name"] if cat.items.has(id) else id
