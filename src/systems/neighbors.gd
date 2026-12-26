## 架上谁挨着谁：给凹痕「熟」「让」「念」「贴着」「糊了的签」那几种用，也给挨满三晚计数。
## 邻居要紧挨着（细则第 3 节），中间空一格就不算。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const FX := preload("res://src/systems/fx.gd")


static func cells_of(hand: Dictionary, data: Dictionary) -> int:
	return int(D.item_def(str(hand.get("id", "")), data).get("cells", 1))


## 架上紧挨着的里侧、外侧那件（没有就是空字典）。
static func inner_of(hand: Dictionary, shelf: Array, data: Dictionary) -> Dictionary:
	var c := int(hand.get("cell", 0))
	for x in shelf:
		var xc := int(x.get("cell", 0))
		if xc > 0 and xc + cells_of(x, data) == c:
			return x
	return {}


static func outer_of(hand: Dictionary, shelf: Array, data: Dictionary) -> Dictionary:
	var c := int(hand.get("cell", 0)) + cells_of(hand, data)
	for x in shelf:
		if int(x.get("cell", 0)) == c:
			return x
	return {}


## 架上 uid 两两挨着的对子：[[里侧 uid, 外侧 uid], …]
static func pairs(shelf: Array, data: Dictionary) -> Array:
	var out: Array = []
	for x in shelf:
		if int(x.get("cell", 0)) <= 0:
			continue
		var o := outer_of(x, shelf, data)
		if not o.is_empty():
			out.append([int(x["uid"]), int(o["uid"])])
	return out


## 一道凹痕生效时要知道的周边：外侧的形状、搭档是谁、此刻挨不挨着、谁大。
static func env_for(hand: Dictionary, dent: Dictionary, ctx: Dictionary, data: Dictionary) -> Dictionary:
	var shelf: Array = ctx.get("shelf", [])
	var env := {}
	var outer := outer_of(hand, shelf, data)
	if not outer.is_empty():
		env["outer_shape"] = FX.main_shape(D.item_def(str(outer["id"]), data))
		env["outer_tags"] = str(D.item_def(str(outer["id"]), data).get("tags", ""))
	var inner := inner_of(hand, shelf, data)
	if not inner.is_empty():
		env["inner_tags"] = str(D.item_def(str(inner["id"]), data).get("tags", ""))
	var with := str(dent.get("with", ""))
	if with != "":
		var pdef := D.item_def(with, data)
		env["partner"] = pdef
		env["beside"] = str(outer.get("id", "")) == with or str(inner.get("id", "")) == with
		env["bigger"] = cells_of(hand, data) > int(pdef.get("cells", 1))
	return env


## 一道凹痕此刻用哪份 fx：有 beside/apart 的看挨不挨着；有 big/small 的看谁大。
static func pick_fx(dent: Dictionary, env: Dictionary) -> Dictionary:
	if dent.has("fx_beside") or dent.has("fx_apart"):
		var key := "fx_beside" if bool(env.get("beside", false)) else "fx_apart"
		var fx: Dictionary = dent.get(key, {})
		if fx.has("by_size"):
			return fx["by_size"].get("big" if bool(env.get("bigger", false)) else "small", {})
		return fx
	var base: Dictionary = dent.get("fx", {})
	if bool(base.get("$neighbor_shapes", false)):
		var tags := ""
		for t in [str(env.get("outer_tags", "")), str(env.get("inner_tags", ""))]:
			for ch in t:
				if D.SHAPES.has(ch) and not tags.contains(ch):
					tags += ch
		var out := base.duplicate(true)
		out.erase("$neighbor_shapes")
		out["tags"] = str(out.get("tags", "")) + tags
		return out
	return base
