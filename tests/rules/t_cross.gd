## 随机对局两边各跑一遍逐行比（tests/rules/cross_cases.json，由 tools/proto 的 heavy.crosscheck 生成）。
## 对不上的第一场把 GDScript 的规范日志写到 .scratch/cross_<K>.txt，再用
##   py -3 -m heavy.crosscheck --show K   （在 tools/proto 下）拿原型那份来 diff。
extends RefCounted

const Battle_ := preload("res://src/rules/battle.gd")
const IO := preload("res://src/rules/data_io.gd")
const LT := preload("res://src/rules/log_text.gd")


static func run() -> bool:
	var data: Variant = IO.load_json("res://tests/rules/cross_cases.json")
	if not data is Dictionary:
		print("  没有 cross_cases.json，先在 tools/proto 下跑 py -3 -m heavy.crosscheck")
		return false
	var bad: Array = []
	var no_end: Array = []   # 日志最后一条不是「完」的：两份实现一起漏，逐行比看不出来（2026-12-27 雨停收场漏过一次）
	var cases: Array = data["cases"]
	var t0 := Time.get_ticks_msec()
	for k in cases.size():
		var c: Dictionary = cases[k]
		var opts: Dictionary = c["opts"].duplicate()
		opts["log"] = true
		var r := Battle_.run(c["me"], c["foe"], opts)
		var text := LT.canon_text(r["log"])
		var log: Array = r["log"]
		if log.is_empty() or str(log[-1]["k"]) != "完":
			no_end.append(k)
		if text.md5_text() != c["md5"] or r["winner"] != c["winner"] or r["ticks"] != c["ticks"]:
			if bad.is_empty():
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.scratch"))
				var f := FileAccess.open("res://.scratch/cross_%d.txt" % k, FileAccess.WRITE)
				f.store_string(text)
			bad.append(k)
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	print("  %d 场（带日志，%.1f 秒）：差错 %d 场%s" % [cases.size(), secs, bad.size(),
		"" if bad.is_empty() else "，第一场是 %d，日志在 .scratch/cross_%d.txt" % [bad[0], bad[0]]])
	if not no_end.is_empty():
		print("  日志没有收场「完」的 %d 场，第一场是 %d" % [no_end.size(), no_end[0]])
	return bad.is_empty() and no_end.is_empty()
