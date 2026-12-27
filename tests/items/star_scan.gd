## ★档不许比上一档弱：每件有★的，★那一档（T）和不带★的上一档（T−1）各编出来，按一轮接满
## （接满算一次、每两秒算 秒数/2 次）把主效果折成「份」加起来，★的不许少。
## 折份：编出来的数 ÷ 同一个动作在上一档 100 份该编出多少 × 100，这样落块、盖住的秒数、灌的杯数能放一起比，
## 四舍五入吃掉的零头也算进去（冰淇淋★每两秒那 15 份只编出 0.2 秒，就照 0.2 秒算）。
## 一次落到两件、三件上的（两侧、外侧三件、对面最快的两件）按件数乘回来。
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/items/star_scan.gd
extends SceneTree

const CatalogT := preload("res://src/rules/catalog.gd")

const MAIN_ON := ["full", "tick2"]


## 一件动作一次落到几件上：split 把数分开了，这里乘回来。
const WHO_N := {"sides": 2, "outs3": 3, "opp_fast2": 2, "opp_fast3": 3, "ins": 3, "outs": 3}   # 里侧、外侧全部按三件算
## 写死数（v）也能折份的：都是按单价算的秒数、杯数。
const NEUTRAL_V := ["pour", "drain", "goo", "lid", "open"]
## 没有单价、折不成份、又是拿来顶主效果的动作：★在这上头和上一档不一样的，只列出来，不判。
## 别的没单价的（倒、揭、性子、滚）是添头，不算。
const NO_PRICE := ["copy", "hurry", "shake", "seat"]


## 一轮接满里主效果按 price_tier 那一档的单价折成份。abil 用 tune_pct 编到 tier 档。
static func cycle_shares(cat: RefCounted, it: Dictionary, abil: Array, tune_pct: int, tier: int, price_tier: int) -> float:
	var c: RefCounted = cat.compile_item(_with_abil(it, abil, tune_pct), tier, "scan")
	var budget: int = cat.budget100(it, price_tier)
	var total := 0.0
	for r in abil.size():
		var ab: Dictionary = abil[r]
		if not (str(ab["on"]) in MAIN_ON):
			continue
		var times: float = 1.0 if ab["on"] == "full" else float(it["secs"]) / 2.0
		for k in ab["do"].size():
			var src: Dictionary = ab["do"][k]
			if not src.has("share") and not (src.has("v") and str(src["a"]) in NEUTRAL_V):
				continue
			var priced := src.duplicate()
			priced["share"] = 100
			var unit: int = cat.amount(priced, 100, budget, int(it.get("tune", 100)), price_tier)
			var n := float(c.abils[r].acts[k]["n"]) * float(WHO_N.get(str(src.get("who", "")), 1))
			total += 100.0 * n / float(maxi(1, unit)) * times
	return total


static func _unpriced(abil: Array) -> String:
	var out := []
	for ab in abil:
		if not (str(ab["on"]) in MAIN_ON):
			continue
		for x in ab["do"]:
			if str(x["a"]) in NO_PRICE:
				out.append("%s/%s/%s" % [x["a"], x.get("who", ""), x.get("v", "")])
	out.sort()
	return ",".join(out)


## 拿这套效果当基础效果、不带★的一份物品；★的系数乘进去。
static func _with_abil(it: Dictionary, abil: Array, tune_pct: int = 100) -> Dictionary:
	var out := it.duplicate()
	out.erase("star")
	out["abil"] = abil
	out["tune"] = int(it.get("tune", 100)) * tune_pct / 100
	return out


func _initialize() -> void:
	var cat: RefCounted = CatalogT.default_catalog()
	var ids: Array = cat.items.keys()
	ids.sort()
	var bad := []
	var skipped := []
	var n := 0
	for id in ids:
		var it: Dictionary = cat.items[id]
		var st: Variant = it.get("star", null)
		if not st is Dictionary or not (st as Dictionary).has("abil"):
			continue
		var t := int(st["tier"])
		if t < 1:
			continue
		var sa: Array = st["abil"]
		if _unpriced(sa) != _unpriced(it["abil"]):
			skipped.append("%s「%s」" % [id, it["name"]])
			continue
		var lo := cycle_shares(cat, it, it["abil"], 100, t - 1, t - 1)
		var hi := cycle_shares(cat, it, sa, int(st.get("tune", 100)), t, t - 1)
		n += 1
		var room := 0.95 if _pour_capped(cat, it, t - 1) else 0.98
		if lo > 0.0 and hi < lo * room:          # 差百分之二以内的零头不算；上一档灌水已顶到肚量九成的，★一次灌的总数也不许过九成，给百分之五
			bad.append("%s「%s」★在%s档一轮 %.0f，%s档 %.0f（按%s档的单价折成份）" % [id, it["name"], "薄厚实沉"[t], hi, "薄厚实沉"[t - 1], lo, "薄厚实沉"[t - 1]])
	for b in bad:
		print("  ✗ ", b)
	print("★档比上一档：查了 %d 件，弱的 %d 件；★里有照做、催这类没单价的，不判 %d 件：%s" % [n, bad.size(), skipped.size(), "、".join(skipped)])
	quit(1 if bad.size() > 0 else 0)


## 上一档一次灌出去的已经顶到肚量九成（规则层按一次封顶，tools/proto 的 lint 按一次合计核）。
static func _pour_capped(cat: RefCounted, it: Dictionary, tier: int) -> bool:
	var c: RefCounted = cat.compile_item(_with_abil(it, it["abil"]), tier, "scan")
	if c.cap <= 0:
		return false
	for ab in c.abils:
		for act in ab.acts:
			if str(act["a"]) == "pour" and int(act["n"]) * 100 >= c.cap * 88:
				return true
	return false
