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


# ---------- 按性质挑物品（物品线还在安毛病，测试不写死编号） ----------

## 物品表里按编号排序，头一件满足 pred 的；一件都没有就报错并返回空串。
static func pick(pred: Callable, what: String) -> String:
	var items: Dictionary = D.db()["items"]
	var ids: Array = items.keys()
	ids.sort()
	for id in ids:
		if pred.call(items[id]):
			return str(id)
	push_error("物品表里挑不到：" + what)
	return ""


static func clean(it: Dictionary) -> bool:
	return str(it.get("flaw", "")) in ["", "0"]


static func _main_do(it: Dictionary) -> Array:
	var FX := preload("res://src/systems/fx.gd")
	return FX.main_do(it)


static func _plain(it: Dictionary, cells: int) -> bool:
	if not clean(it) or int(it.get("cells", 0)) != cells or str(it.get("rain", "ring")) != "ring":
		return false
	if not D.swappable(it, D.db()).has("mouth") or not D.swappable(it, D.db()).has("bottom"):
		return false
	for ab in it.get("abil", []):
		if ab.has("max") or ab.has("mod"):
			return false
		for a in ab.get("do", []):
			if ["stash", "swallow", "dump"].has(str(a.get("a", ""))):
				return false
	return str(it["abil"][0].get("on", "")) == "full"


## 没毛病、口底都能拆、接满就响、主效果只落一块的一格件。
static func faller1() -> String:
	return pick(func(it: Dictionary) -> bool:
		var acts := _main_do(it)
		return _plain(it, 1) and it["abil"].size() == 1 and acts.size() == 1 \
			and str(acts[0].get("a", "")) == "fall" and acts[0].has("share") and not acts[0].has("per"), "没毛病的一格落块件")


## 没毛病、口底都能拆、肚子不攒不吞的三格件（当宿主、拆底用）。
static func host3() -> String:
	return pick(func(it: Dictionary) -> bool: return _plain(it, 3), "没毛病的三格件")


## 没毛病、★ 从厚档或更高起的件。
static func star_item() -> String:
	return pick(func(it: Dictionary) -> bool:
		return clean(it) and it.get("star", null) is Dictionary and int(it["star"].get("tier", 0)) >= 1, "没毛病、带★的件")


## 主效果第一个动作的 share（测试按它现算期望值）。
static func main_share(id: String) -> int:
	return int(_main_do(D.db()["items"][id])[0].get("share", 0))
