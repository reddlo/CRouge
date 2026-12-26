class_name RunDao
## 倒倒的摊：散装零件、换件、拆件、卸毛病（07 第 5 节）。价钱在 data/systems/rules.json 的 service_price。

const SLOT_CN := {"mouth": "口", "bottom": "底", "lining": "衬"}


static func is_dao(s: Dictionary) -> bool:
	return str(s["phase"]) == "shop" and str(s["now"].get("keeper", "")) == "倒倒"


static func service_price(what: String) -> int:
	return int(SysData.rule(SysData.db(), "service_price", {}).get(what, 2))


## 进倒倒的摊时摆三件散装零件。
static func roll_parts(s: Dictionary) -> Array:
	var all: Array = SysData.db().get("parts", {}).values()
	all.sort_custom(func(a, b): return str(a["id"]) < str(b["id"]))
	var out: Array = []
	for p in RunRng.shuffled(s, "shop", all).slice(0, 3):
		out.append({"id": p["id"], "name": p["name"], "slot": p["slot"], "text": str(p.get("text", "")), "price": int(p.get("price", 3)), "sold": false})
	return out


static func buy_part(s: Dictionary, i: int) -> String:
	var parts: Array = s["now"].get("parts", [])
	if i < 0 or i >= parts.size():
		return "没有这个零件"
	var p: Dictionary = parts[i]
	if bool(p["sold"]):
		return "卖掉了"
	if s["loose"].size() >= RunSys.LOOSE_MAX:
		return "零件放不下了（最多六个）"
	if int(s["money"]) < int(p["price"]):
		return "块不够"
	s["money"] = int(s["money"]) - int(p["price"])
	s["spent"] = int(s["spent"]) + int(p["price"])
	p["sold"] = true
	s["loose"].append({"part": p["id"]})
	return ""


## 装零件。from 是拿整件换（倒倒的换件服务，收钱）；loose 是装背囊里的散件（哪儿都能装，不收钱）。
static func swap(s: Dictionary, a: Dictionary) -> String:
	var slot := str(a.get("slot", "bottom"))
	if a.has("from"):
		if not is_dao(s):
			return "拿整件换只在倒倒的摊上办"
		var price := service_price("swap")
		if int(s["money"]) < price:
			return "块不够"
		var err := RunSys.swap_part(s, int(a.get("uid", 0)), slot, a)
		if err == "":
			s["money"] = int(s["money"]) - price
			s["spent"] = int(s["spent"]) + price
		return err
	if slot == "lining" and is_dao(s):
		var price2 := service_price("lining")
		if int(s["money"]) < price2:
			return "块不够"
		var err2 := RunSys.swap_part(s, int(a.get("uid", 0)), slot, a)
		if err2 == "":
			s["money"] = int(s["money"]) - price2
		return err2
	return RunSys.swap_part(s, int(a.get("uid", 0)), slot, a)


static func scrap(s: Dictionary, a: Dictionary) -> String:
	if not is_dao(s):
		return "拆件找倒倒"
	var price := service_price("scrap")
	if int(s["money"]) < price:
		return "块不够"
	var err := RunSys.scrap(s, int(a.get("uid", 0)), str(a.get("slot", "bottom")))
	if err == "":
		s["money"] = int(s["money"]) - price
	return err


static func unflaw(s: Dictionary, a: Dictionary) -> String:
	if not is_dao(s):
		return "卸毛病找倒倒"
	var price := service_price("strip_flaw")
	if int(s["money"]) < price:
		return "块不够"
	var to := str(a.get("to", ""))
	if to == "":
		for name in s["people"]:
			if RunPeople.available(s, name) and str(s["people"][name].get("flaw", "")) in ["", "0"] and not ["垫子", "封口"].has(name):
				to = name
				break
	if to == "":
		return "没人肯接这条毛病"
	var err := RunSys.strip_flaw(s, int(a.get("uid", 0)), to)
	if err == "":
		s["money"] = int(s["money"]) - price
		s["notes"].append("毛病卸给了%s" % to)
	return err


static func service_view(s: Dictionary) -> Variant:
	if not is_dao(s):
		return null
	var m := int(s["money"])
	var out := {}
	for k in ["swap", "scrap", "strip_flaw", "lining"]:
		var what: String = {"swap": "swap", "scrap": "scrap", "strip_flaw": "flaw", "lining": "lining"}[k]
		var p := service_price(k)
		var why := ""
		if not RunSys.unlocked(s, what):
			why = "第四天才开"
		elif m < p:
			why = "块不够"
		out[k] = {"price": p, "ok": why == "", "why": why}
	return out


static func loose_view(s: Dictionary) -> Array:
	var out: Array = []
	for i in s.get("loose", []).size():
		var ref: Dictionary = s["loose"][i]
		out.append(part_card(ref, i))
	return out


static func part_card(ref: Dictionary, i: int) -> Dictionary:
	if ref.has("part"):
		var p: Dictionary = SysData.db().get("parts", {}).get(str(ref["part"]), {})
		return {"i": i, "id": str(ref["part"]), "name": str(p.get("name", ref["part"])), "slot": str(p.get("slot", "")), "text": str(p.get("text", ""))}
	var it := RunData.item(str(ref.get("from", "")))
	var slot := "mouth" if not ref.has("act") else "bottom"
	return {"i": i, "id": str(ref.get("from", "")), "name": "%s的%s" % [it.get("name", ""), SLOT_CN.get(slot, "")], "slot": slot, "text": str(it.get("text", ""))}
