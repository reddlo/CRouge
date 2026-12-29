class_name RunDao
## 倒倒的摊：散装零件、换件、拆件、卸毛病（07 第 5 节）。价钱在 data/systems/rules.json 的 service_price。

const SLOT_CN := {"mouth": "trigger part", "bottom": "effect part", "lining": "bonus part"}
const ONLY_DAO := "Trading an item for a part only works at Flip's"


static func is_dao(s: Dictionary) -> bool:
	# 货郎是倒倒时只背着三件货路过，不带改装、拆件、修缺陷（审查三 没验证成的怀疑）
	return str(s["phase"]) == "shop" and str(s["now"].get("keeper", "")) == "倒倒" and not bool(s["now"].get("peddler", false))


static func service_price(what: String) -> int:
	return int(SysData.rule(SysData.db(), "service_price", {}).get(what, 2))


## 进倒倒的摊时摆三件散装零件。
static func roll_parts(s: Dictionary) -> Array:
	var all: Array = SysData.db().get("parts", {}).values().filter(func(p): return RunSys.unlocked(s, "lining" if str(p["slot"]) == "lining" else "swap"))
	all.sort_custom(func(a, b): return str(a["id"]) < str(b["id"]))
	var out: Array = []
	for p in RunRng.shuffled(s, "shop", all).slice(0, 3):
		out.append({"id": p["id"], "name": p["name"], "slot": p["slot"], "text": str(p.get("text", "")), "price": int(p.get("price", 3)), "sold": false})
	return out


static func buy_part(s: Dictionary, i: int) -> String:
	var parts: Array = s["now"].get("parts", [])
	if i < 0 or i >= parts.size():
		return "No such part"
	var p: Dictionary = parts[i]
	if bool(p["sold"]):
		return "Sold"
	if s["loose"].size() >= RunSys.LOOSE_MAX:
		return "No room for more parts (6 at most)"
	var err := RunDay.pay(s, "part", int(p["price"]))
	if err != "":
		return err
	s["now"]["parts"][i]["sold"] = true  # 付过钱状态换了一份，重新取
	s["loose"].append({"part": p["id"]})
	return ""


## 装零件。from 是拿整件换（倒倒的换件服务，收钱）；loose 是装背囊里的散件（哪儿都能装，不收钱）。
static func swap(s: Dictionary, a: Dictionary) -> String:
	var slot := str(a.get("slot", "bottom"))
	if a.has("from"):
		if not is_dao(s):
			return ONLY_DAO
		var err := RunDay.pay(s, "service", service_price("swap"))
		return err if err != "" else RunSys.swap_part(s, int(a.get("uid", 0)), slot, a)
	if slot == "lining" and is_dao(s):
		var err2 := RunDay.pay(s, "service", service_price("lining"))
		return err2 if err2 != "" else RunSys.swap_part(s, int(a.get("uid", 0)), slot, a)
	return RunSys.swap_part(s, int(a.get("uid", 0)), slot, a)


static func scrap(s: Dictionary, a: Dictionary) -> String:
	if not is_dao(s):
		return "Only Flip can scrap items"
	var err := RunDay.pay(s, "service", service_price("scrap"))
	return err if err != "" else RunSys.scrap(s, int(a.get("uid", 0)), str(a.get("slot", "bottom")))


static func unflaw(s: Dictionary, a: Dictionary) -> String:
	if not is_dao(s):
		return "Only Flip can fix flaws"
	var to := str(a.get("to", ""))
	if to == "":
		for name in s["people"]:
			if RunPeople.available(s, name) and str(s["people"][name].get("flaw", "")) in ["", "0"] and not ["垫子", "封口"].has(name):
				to = name
				break
	if to == "":
		return "Nobody will take this flaw"
	var paid := RunDay.pay(s, "service", service_price("strip_flaw"))
	if paid != "":
		return paid
	var err := RunSys.strip_flaw(s, int(a.get("uid", 0)), to)
	if err == "":
		s["notes"].append("%s took the flaw" % RunWords.who_show(to))
	return err


static func service_view(s: Dictionary) -> Variant:
	if not is_dao(s):
		return null
	var out := {}
	for k in ["swap", "scrap", "strip_flaw", "lining"]:
		var what: String = {"swap": "swap", "scrap": "scrap", "strip_flaw": "flaw", "lining": "lining"}[k]
		if not RunSys.unlocked(s, what):
			continue  # 没放开的连灰格子都不露
		# 价签和真付走同一个算价（Day.pay，煎蛋输了一晚便宜之类都算上），原价另给
		var q := RunView.quote(s, "service", service_price(k))
		out[k] = {"price": int(q["price"]), "list_price": service_price(k), "ok": bool(q["ok"]), "why": str(q["why"])}
	return out if not out.is_empty() else null


static func loose_view(s: Dictionary) -> Array:
	var out: Array = []
	for i in s.get("loose", []).size():
		var ref: Dictionary = s["loose"][i]
		out.append(part_card(ref, i))
	return out


static func part_card(ref: Dictionary, i: int) -> Dictionary:
	if ref.has("part"):
		var p: Dictionary = SysData.db().get("parts", {}).get(str(ref["part"]), {})
		return {"i": i, "id": str(ref["part"]), "name": str(p.get("name", ref["part"])), "slot": str(p.get("slot", "")), "text": SysText.part_text(str(ref["part"]))}
	var it := RunData.item(str(ref.get("from", "")))
	# 新引用记着 slot；旧存档没有时才去猜（以前按有没有 act 猜，永远猜成底，审查 功能系统 4）
	var slot := str(ref.get("slot", "bottom"))
	return {"i": i, "id": str(ref.get("from", "")), "name": "%s %s" % [it.get("name", ""), SLOT_CN.get(slot, "")], "slot": slot, "text": str(it.get("text", ""))}
