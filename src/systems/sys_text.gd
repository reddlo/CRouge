## 功能系统给玩家看的字：把数据里的 {n}、{pct} 换成算好的数（11 第 1 节：字不许骗人，分量写算好的数）。
##   SysText.plank_text(id, day)        板材：按当天的平均档算 {n}
##   SysText.part_text(id, host)        零件：口写「出几成力」（装在 host 上算；不给 host 按 5 秒接满的件算）
##   SysText.dent_text(ref)             凹痕：前头接一句来历（From delivering ……）
##   SysText.flaw_off_text(n, id, tier) 毛病：卸掉以后每次出几成力
##   SysText.pct(n)                     100 → 十成力，55 → 五成半力，170 → 1.7 倍力
class_name SysText
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const B := preload("res://src/systems/budget.gd")
const PL := preload("res://src/systems/planks.gd")
const FX := preload("res://src/systems/fx.gd")
const SECS_ACTS := ["open", "goo", "lid"]
const CUP_ACTS := ["pour", "drain"]


static func _db(data: Dictionary) -> Dictionary:
	return data if not data.is_empty() else D.db()


## 效果的说法：「60%」「150%」，按五个百分点取整（15 换词表：不再写「几成力」）。
static func pct(n: int) -> String:
	return "%d%%" % n   # 写真数，不再凑到 5 的倍数（第五轮试玩：说明和实际差超过 2 个点算错）


## 板材：{n} 换成当天的数。分量照写，水写几杯，口上的状态写几秒。
static func plank_text(id: String, day: int, data: Dictionary = {}) -> String:
	var db := _db(data)
	var row: Dictionary = db.get("planks", {}).get(id, {})
	if row.is_empty():
		return ""
	var text := str(row.get("text", ""))
	if not text.contains("{n}"):
		return text
	var laid := PL.lay([{"id": id, "seg": 2}], day, db)
	if laid.is_empty():
		return text
	var n_text := _first_n(laid[0]["def"], int(laid[0]["tier"]))
	text = text.replace(" a {n}", " %s {n}" % preload("res://src/rules/phrase_acts.gd").a_an(n_text)).replace("{n}", n_text)
	if text.contains("{m}"):                         # 倒退之后我方快进几秒：抽来的灌过去隔一格漏两成（统筹 12-27：两件事、两个真数）
		text = text.replace("{m}", _drain_to(laid[0]["def"], int(laid[0]["tier"])))
	return text


static func _drain_to(def: Dictionary, tier: int) -> String:
	var c: Variant = preload("res://src/rules/catalog.gd").default_catalog().call("get_def", def, tier)
	if c != null:
		for ab in c.abils:
			for a in ab.acts:
				if str(a.get("a", "")) == "drain":
					return "%ss" % _tenth(float(preload("res://src/rules/phrase_acts.gd").arrive(int(a["n"]), 1)) / 1000.0)
	return "some"


static func _first_n(def: Dictionary, tier: int) -> String:
	var Cat := preload("res://src/rules/catalog.gd")
	if Cat.check_item(def, "板材") != "":
		return "some"               # 引擎还不认的触发（req-sys.json 里等着的），先写「some」
	var cat: RefCounted = Cat.default_catalog()
	var c: Variant = cat.call("get_def", def, tier)
	if c == null:
		return "some"
	for ab in c.abils:
		for a in ab.acts:
			if int(a.get("n", 0)) > 0:
				if str(a.get("a", "")) == "goo":
					return _goo_text(int(a["n"]), tier, cat.rules)
				return _unit(str(a.get("a", "")), int(a["n"]))
	return "some"


## 减速写真到手的：一次至多 goo_cap 拍，多出的当场变成一团泥巴（和 b_water._goo_spill 同一个算法，审查四 3）。
static func _goo_text(n: int, tier: int, rules: Dictionary) -> String:
	var cap := int(rules.get("goo_cap", 50))
	if n <= cap:
		return _unit("goo", n)
	var tps := int(rules.get("ticks_per_sec", 10))
	var pct: Array = preload("res://src/rules/catalog.gd").default_catalog().prices.get("tier", [100, 150, 225, 340])
	var w := int(rules.get("goo_spill", 5)) * (n - cap) * int(pct[clampi(tier, 0, pct.size() - 1)]) / (100 * tps)
	var head := "%ss" % _tenth(float(cap) / 10.0)
	return head if w <= 0 else "%s and drop %d mud" % [head, w]


## 一位小数，正好是整数的不写「.0」。
static func _tenth(x: float) -> String:
	return ("%.1f" % x).trim_suffix(".0")


static func _unit(kind: String, n: int) -> String:
	if CUP_ACTS.has(kind):
		return "%ss" % _tenth(float(n) / 1000.0)  # 灌 N 杯说成快进 N 秒（15 换词表）；按 1 格算，不写「约」（统筹 12-27）
	if SECS_ACTS.has(kind):
		return "%ss" % _tenth(float(n) / 10.0)
	return str(n)


## 零件：口的 {pct} 是装上以后每次出几成力（和原来的接满比）。
static func part_text(id: String, host: Dictionary = {}, data: Dictionary = {}) -> String:
	var db := _db(data)
	var p: Dictionary = db.get("parts", {}).get(id, {})
	var text := str(p.get("text", ""))
	if not text.contains("{pct}"):
		return text
	var secs := 5
	var old := {"on": "full"}
	if not host.is_empty():
		var A := preload("res://src/systems/assemble.gd")
		var b := A.build(host, {}, db)
		if not b.has("error"):
			secs = int(b["def"].get("secs", 5))
			var abil: Array = b["def"].get("abil", [])
			if not abil.is_empty():
				old = B.mouth_of(abil[FX.main_index(b["def"])])
	var r := B.mouth_ratio(old, p.get("mouth", {}), secs, db)
	if str(p.get("slot", "")) == "lining":
		r = [_secs_ratio(secs, int(p.get("fx", {}).get("secs_pct", 100)), db), 100]
	var real := 0
	if not host.is_empty() and str(p.get("slot", "")) in ["mouth", "lining"]:
		# 装在这件上按编好的真数比（自带「每场一次」这类次数限制的，口价折算会偏，审查三 规则 43）
		var h2: Dictionary = host.duplicate(true)
		if str(p["slot"]) == "mouth":
			h2["mouth"] = {"part": id}
		else:
			h2["lining"] = id
		real = _main_ratio(host, h2, int(host.get("tier", 0)), db)
	return text.replace("{pct}", pct(real if real > 0 else int(r[0])))


## 计时变短以后每次的力道（百分数）：一次的预算 ∝ 秒数 × 整场秒数 ÷（整场秒数 − 秒数），不是跟秒数同比例（勤快垫，第五轮试玩）。
static func _secs_ratio(secs: int, secs_pct: int, db: Dictionary) -> int:
	var bs := int(preload("res://src/rules/catalog.gd").default_catalog().prices.get("battle_secs", 60))
	var s2 := clampi(secs * secs_pct / 100, 2, 14)
	return 100 * s2 * (bs - secs) / maxi(1, secs * (bs - s2))


## 凹痕：交货来的前头接一句来历。
static func dent_text(ref: Variant, data: Dictionary = {}) -> String:
	var db := _db(data)
	var r: Dictionary = ref if ref is Dictionary else {"id": str(ref)}
	var dent: Dictionary = db.get("dents", {}).get(str(r.get("id", "")), {})
	var text := str(dent.get("text", ""))
	var q: Dictionary = db.get("quests", {}).get(str(r.get("from", "")), {})
	if not q.is_empty():
		text = "From delivering %s. %s" % [q["name"], text]
	return text


## 毛病：卸掉以后每次出几成力（按这件物品的秒数算 k）。
static func flaw_off_text(n: int, item_id: String, data: Dictionary = {}, tier: int = 0) -> String:
	var db := _db(data)
	var f: Dictionary = db.get("flaws", {}).get(str(n), {})
	var text := str(f.get("text_off", ""))
	var FL := preload("res://src/systems/flaw.gd")
	var A := preload("res://src/systems/assemble.gd")
	var base := D.item_def(item_id, db)
	var cur := A.resolve_star(base, tier)
	cur["flaw"] = base.get("flaw", "")
	var p := FL.power_after(cur, db)
	if p == 0:
		return "This flaw can't be fixed."
	var real := _real_ratio(item_id, tier, db)  # 按编好的真数比（审查三 规则 33）；算不出才用折算的
	return text.replace("{pct}", pct(real if real > 0 else p))


## 两种装法下主效果里那个主要动作每次的真数之比（百分数），算不出返回 0。
static func _main_ratio(h0: Dictionary, h1: Dictionary, tier: int, db: Dictionary) -> int:
	var A := preload("res://src/systems/assemble.gd")
	var cat: RefCounted = preload("res://src/rules/catalog.gd").default_catalog()
	var acts: Array = []
	for h in [h0, h1]:
		var b := A.build(h, {"day": 5}, db)
		if b.has("error"):
			return 0
		var bi: Dictionary = b["bi"]
		var c: Variant = cat.call("get_def", bi["def"], tier) if bi.has("def") else cat.call("get_c", str(h["id"]), tier)
		if c == null:
			return 0
		var main := int(b["def"].get("_main", 0))
		if main < 0 or main >= c.abils.size():
			return 0
		acts.append(c.abils[main].acts)
	var a: Dictionary = {}
	for x in acts[0]:
		if int(x.get("n", 0)) >= 20 and str(x.get("a", "")) in ["fall", "gas", "stash", "knock", "push", "swallow"]:
			a = x
			break
	if a.is_empty():
		return 0
	for x in acts[1]:
		if str(x.get("a", "")) == str(a["a"]):
			return 100 * int(x.get("n", 0)) / maxi(1, int(a["n"]))
	return 0


## 修好缺陷前后，主效果里那个主要动作（放块、气泡、存、削、推、吃）每次的真数之比，百分数；算不出返回 0。
static func _real_ratio(item_id: String, tier: int, db: Dictionary) -> int:
	var A := preload("res://src/systems/assemble.gd")
	var cat: RefCounted = preload("res://src/rules/catalog.gd").default_catalog()
	var acts: Array = []
	for off in [false, true]:
		var b := A.build({"uid": 1, "id": item_id, "tier": tier, "cell": 1, "flaw_off": off}, {"day": 5}, db)
		if b.has("error"):
			return 0
		var bi: Dictionary = b["bi"]
		var c: Variant = cat.call("get_def", bi["def"], tier) if bi.has("def") else cat.call("get_c", item_id, tier)
		if c == null:
			return 0
		var main := int(b["def"].get("_main", 0))
		if main < 0 or main >= c.abils.size():
			return 0
		acts.append(c.abils[main].acts)
	var a: Dictionary = {}
	for x in acts[0]:
		if int(x.get("n", 0)) >= 20 and str(x.get("a", "")) in ["fall", "gas", "stash", "knock", "push", "swallow"]:
			a = x
			break
	if a.is_empty():
		return 0
	for x in acts[1]:
		if str(x.get("a", "")) == str(a["a"]):
			return 100 * int(x.get("n", 0)) / maxi(1, int(a["n"]))
	return 0
