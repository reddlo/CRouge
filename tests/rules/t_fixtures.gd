## 和原型导出的真实对局逐行比日志（tests/fixtures/battles/*.json）。
extends RefCounted

const Battle_ := preload("res://src/rules/battle.gd")
const IO := preload("res://src/rules/data_io.gd")
const LT := preload("res://src/rules/log_text.gd")


static func first_diff(want: Array, got: Array) -> String:
	for i in maxi(want.size(), got.size()):
		var w: String = LT.canon_line(want[i]) if i < want.size() else "—"
		var g: String = LT.canon_line(got[i]) if i < got.size() else "—"
		if w != g:
			return "第 %d 行\n      该是 %s\n      实际 %s" % [i + 1, w, g]
	return ""


static func run() -> bool:
	var ok := true
	for path in IO.list_json("res://tests/fixtures/battles"):
		var f: Dictionary = IO.load_json(path)
		var r := Battle_.run(f["me"], f["foe"], {"line": f["line"], "nails": f.get("nails", 0), "log": true})
		var diff := first_diff(f["log"], r["log"])
		var res: Dictionary = f["result"]
		var same: bool = diff == "" and r["winner"] == res["winner"] and r["ticks"] == res["ticks"] and r["reason"] == res["reason"]
		print("  %s：%s（%d 条）" % [path.get_file(), "一字不差" if same else "对不上", r["log"].size()])
		if diff != "":
			print("    " + diff)
		ok = ok and same
	return ok
