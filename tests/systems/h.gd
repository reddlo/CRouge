## 测试用的小工具：造一件手里的物品（契约四的结构），拿真数据。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")


static func db() -> Dictionary:
	return D.db()


static func hand(uid: int, id: String, tier: int = 0, cell: int = 1, more: Dictionary = {}) -> Dictionary:
	var h := {"uid": uid, "id": id, "tier": tier, "cell": cell, "mouth": null, "bottom": null,
		"lining": "", "inner": null, "quest": "", "dents": [], "nights": 0, "beside": {}, "flaw_off": false}
	for k in more:
		h[k] = more[k]
	return h


## 一份改过的数据：给物品表加几件假的（测毛病、改规则件用），其余照旧。
static func with_items(extra: Array) -> Dictionary:
	var d: Dictionary = D.db().duplicate()
	var items: Dictionary = d["items"].duplicate()
	for it in extra:
		items[it["id"]] = it
	d["items"] = items
	return d
