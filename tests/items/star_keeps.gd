## 3 级（解锁那一级）保留下一级做的每一件事：下一级的每个动作，解锁那一级在同一种时机上都还有同一个动作。
## 只看「什么时候（触发）＋做什么（动作）」：数变大、落的位置、对象换成更大的都算加强，不算丢。
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/items/star_keeps.gd
## 丢了的列出来，以 1 退出。另查解锁那一级一张卡不超过三件事。
extends SceneTree

const D := preload("res://src/systems/sys_data.gd")

const MAX_THINGS := 3


## 板歪、板平三种时机卡上写成一句，算一种。
const TILT := ["low", "high", "flat"]


static func things(abil: Array) -> Array:
	var out := []
	for ab in abil:
		var on := str(ab.get("on", ""))
		if on in TILT:
			on = "tilt"
		for x in ab.get("do", []):
			out.append("%s:%s" % [on, str(x.get("a", ""))])
	return out


func _initialize() -> void:
	var items: Dictionary = D.db()["items"]
	var ids: Array = items.keys()
	ids.sort()
	var bad := []
	var n := 0
	for id in ids:
		var it: Dictionary = items[id]
		var st: Dictionary = it.get("star", {})
		if st.is_empty() or not st.has("abil"):
			continue
		n += 1
		var lo := things(it["abil"])
		var hi := things(st["abil"])
		var lost := []
		for k in lo:
			if not hi.has(k) and not lost.has(k):
				lost.append(k)
		if not lost.is_empty():
			bad.append("%s「%s」%d 级丢了 %s" % [id, it["name"], int(st["tier"]) + 1, lost])
		var uniq := []
		for k in hi:
			if not uniq.has(k):
				uniq.append(k)
		if uniq.size() > MAX_THINGS:
			bad.append("%s「%s」%d 级一张卡 %d 件事：%s" % [id, it["name"], int(st["tier"]) + 1, uniq.size(), uniq])
	for b in bad:
		print("  ✗ ", b)
	print("解锁那一级保留下一级的事：查了 %d 件，不合的 %d 处" % [n, bad.size()])
	quit(1 if bad.size() > 0 else 0)
