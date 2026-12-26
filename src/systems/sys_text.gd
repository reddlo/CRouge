## 功能系统给玩家看的字：把数据里的 {n}、{pct} 换成算好的数（11 第 1 节：字不许骗人，分量写算好的数）。
##   SysText.plank_text(id, day)        板材：按当天的平均档算 {n}
##   SysText.part_text(id, host)        零件：口写「出几成力」（装在 host 上算；不给 host 按 5 秒接满的件算）
##   SysText.dent_text(ref)             凹痕：前头接半句来历（捎过「某某」，）
##   SysText.flaw_off_text(n, id, tier) 毛病：卸掉以后每次出几成力
##   SysText.pct(n)                     100 → 十成力，55 → 五成半力，170 → 1.7 倍力
class_name SysText
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const B := preload("res://src/systems/budget.gd")
const PL := preload("res://src/systems/planks.gd")
const FX := preload("res://src/systems/fx.gd")
const CN := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
const SECS_ACTS := ["open", "goo", "lid"]
const CUP_ACTS := ["pour", "drain"]


static func _db(data: Dictionary) -> Dictionary:
	return data if not data.is_empty() else D.db()


## 出力的说法：按五个百分点取整。
static func pct(n: int) -> String:
	if n >= 100:
		if n % 100 == 0:
			return "%d 倍力" % (n / 100) if n > 100 else "十成力"
		return "%.1f 倍力" % (float(n) / 100.0)
	var half := (n + 2) / 5          # 以五为一档
	var c := half / 2
	if half % 2 == 1:
		return ("%s成半力" % CN[c]) if c > 0 else "半成力"
	return "%s成力" % CN[maxi(c, 1)]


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
	return text.replace("{n}", _first_n(laid[0]["def"], int(laid[0]["tier"])))


static func _first_n(def: Dictionary, tier: int) -> String:
	var Cat := preload("res://src/rules/catalog.gd")
	if Cat.check_item(def, "板材") != "":
		return "一些"               # 引擎还不认的触发（req-sys.json 里等着的），先写「一些」
	var cat: RefCounted = Cat.default_catalog()
	var c: Variant = cat.call("get_def", def, tier)
	if c == null:
		return "一些"
	for ab in c.abils:
		for a in ab.acts:
			if int(a.get("n", 0)) > 0:
				return _unit(str(a.get("a", "")), int(a["n"]))
	return "一些"


static func _unit(kind: String, n: int) -> String:
	if CUP_ACTS.has(kind):
		return "%.1f 杯水" % (float(n) / 1000.0)
	if SECS_ACTS.has(kind):
		return "%.1f 秒" % (float(n) / 10.0)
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
	return text.replace("{pct}", pct(int(r[0])))


## 凹痕：交货来的前头接一句来历。
static func dent_text(ref: Variant, data: Dictionary = {}) -> String:
	var db := _db(data)
	var r: Dictionary = ref if ref is Dictionary else {"id": str(ref)}
	var dent: Dictionary = db.get("dents", {}).get(str(r.get("id", "")), {})
	var text := str(dent.get("text", ""))
	var q: Dictionary = db.get("quests", {}).get(str(r.get("from", "")), {})
	if not q.is_empty():
		text = "捎过「%s」。%s" % [q["name"], text]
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
		return "这条毛病长在它身上了，卸不下来。"
	return text.replace("{pct}", pct(p))
