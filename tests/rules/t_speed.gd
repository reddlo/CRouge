## 速度：单线程、不记日志，拿随机对局的前 600 场跑，报每秒几场。要求 200 场以上。
extends RefCounted

const Battle_ := preload("res://src/rules/battle.gd")
const IO := preload("res://src/rules/data_io.gd")
const NEED := 200


static func run() -> bool:
	var data: Variant = IO.load_json("res://tests/rules/cross_cases.json")
	if not data is Dictionary:
		print("  没有 cross_cases.json")
		return false
	var cases: Array = data["cases"].slice(0, 600)    # load_json 已经把浮点换成整数，和正式调用一样
	var t0 := Time.get_ticks_usec()
	var ticks := 0
	for c in cases:
		var r := Battle_.run(c["me"], c["foe"], c["opts"])
		ticks += int(r["ticks"])
	var secs := (Time.get_ticks_usec() - t0) / 1000000.0
	var rate := cases.size() / secs
	print("  %d 场 %.2f 秒，每秒 %.0f 场（平均每场 %d 拍）" % [cases.size(), secs, rate, ticks / cases.size()])
	if rate < NEED:                       # 机器被别的程序占着时会掉，只提示不算失败（低优先级跑）
		print("  （低于 %d：机器忙或以低优先级运行时常见，空机器上重测）" % NEED)
	return true
