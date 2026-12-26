## 卸毛病：物品这边把那条限制拿掉，数字按预算公式重算（毛病换来的那份预算退回去）。
## 人那边的代价归一局的骨架去落实，数据在 flaws.json 的 person。
extends RefCounted

const FX := preload("res://src/systems/fx.gd")
const B := preload("res://src/systems/budget.gd")


## 原地改 def。毛病编号 0 或表里没有就什么都不做。
static func strip(def: Dictionary, n: int, data: Dictionary) -> void:
	if n == 0:
		return
	var f: Dictionary = data.get("flaws", {}).get(str(n), {})
	if f.is_empty():
		return
	var s: Dictionary = f.get("strip", {})
	var abil: Array = def.get("abil", [])
	if abil.is_empty():
		return
	var m := FX.main_index(def)
	match str(s.get("op", "")):
		"unmax":
			abil[m].erase("max")
		"unmod":
			_unmod(def)
		"drop_act":
			_drop(abil[m], str(s.get("a", "")), str(s.get("who", "")))
		"uncond":
			FX._strip_cond(def, str(s.get("cond", "")))
		"unseg":
			for a in abil[m].get("do", []):
				if a.get("a", "") == "fall" and str(a.get("seg", "")) == str(s.get("seg", "")):
					a.erase("seg")
		"ring":
			def["rain"] = "ring"
			abil[m]["on"] = "full"
		"refull":
			abil[m]["on"] = "full"
		"add_dump":
			abil.append({"on": "full", "if": "has_stash", "do": [{"a": "dump", "shape": str(s.get("shape", "方")), "seg": "here"}]})
		"eng_off":
			def.erase(str(s.get("key", "")))
	abil = def["abil"]          # _unmod 换了一个新数组，要重新取，不然折价落在旧数组上
	m = FX.main_index(def)
	var k := k_of(f, int(def.get("secs", 5)))
	abil[m]["do"] = B.scale(abil[m].get("do", []), 100, k)


## 卸掉以后 share 除以 k。「每场只响一次」按秒数算：一场里本来能多响几次，k 就越大（审查 break should 0）。
static func k_of(f: Dictionary, secs: int) -> int:
	var table: Array = f.get("k_by_secs", [])
	if table.is_empty():
		return maxi(100, int(f.get("k", 100)))
	var k := int(table[0][1])
	for row in table:
		if secs >= int(row[0]):
			k = int(row[1])
	return maxi(100, k)


## 「每响三次歇一次」写成两条带 mod 的同一效果；卸掉就并回一条。
static func _unmod(def: Dictionary) -> void:
	var abil: Array = def["abil"]
	var keep: Array = []
	var seen := false
	for ab in abil:
		if ab.has("mod"):
			if seen:
				continue
			seen = true
			var c: Dictionary = ab.duplicate(true)
			c.erase("mod")
			keep.append(c)
		else:
			keep.append(ab)
	def["abil"] = keep


static func _drop(ab: Dictionary, kind: String, who: String) -> void:
	var out: Array = []
	for a in ab.get("do", []):
		if str(a.get("a", "")) == kind and (who == "" or str(a.get("who", a.get("side", ""))) == who):
			continue
		out.append(a)
	ab["do"] = out
