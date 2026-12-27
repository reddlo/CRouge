## 十道规则题（细则第 21 节）。want 是手算的，不是引擎吐出来的。
extends RefCounted

const Battle_ := preload("res://src/rules/battle.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const IO := preload("res://src/rules/data_io.gd")
const LT := preload("res://src/rules/log_text.gd")

const SKIP := ["开场", "水", "压"]


static func got_lines(quiz: Dictionary) -> PackedStringArray:
	var base: RefCounted = CatalogT.default_catalog()
	var items: Array = []
	for it in quiz["items"]:
		var full := {"tags": "", "secs": 1}
		full.merge(it, true)
		items.append(full)
	var qrules: Dictionary = base.rules.duplicate()
	qrules["call_ramp"] = []                    # 题是按一桶一秒手算的：不开每桶最短时间
	qrules["call_ramp_late"] = []
	var cat = CatalogT.new(items, base.prices, qrules, "quiz.json")
	var end_tick: int = mini(int(quiz["until"]), int(base.rules["end_tick"]))
	var r := Battle_.run(quiz["me"], quiz["foe"], {"line": quiz["line"], "nails": quiz.get("nails", 0),
		"log": true, "catalog": cat, "end_tick": end_tick})
	var lines := PackedStringArray()
	for ev in r["log"]:
		if not ev["k"] in SKIP:
			lines.append(LT.short_line(ev))
	if int(quiz["until"]) < int(base.rules["end_tick"]) and lines.size() > 0 and lines[lines.size() - 1].split(" ")[1] == "完":
		lines.resize(lines.size() - 1)
	return lines


static func run() -> bool:
	var data: Dictionary = IO.load_json("res://tests/fixtures/quiz.json")
	var more: Variant = IO.load_json("res://tests/rules/quiz_parts.json")
	var all: Array = data["quiz"] + (more["quiz"] if more is Dictionary else [])
	var ok := true
	for quiz in all:
		var want: Array = quiz["want"]
		var got := got_lines(quiz)
		var bad: Array = []
		for i in maxi(want.size(), got.size()):
			var w: String = want[i] if i < want.size() else "—"
			var g: String = got[i] if i < got.size() else "—"
			if w != g:
				bad.append("    第 %d 条  该是 %s  实际 %s" % [i + 1, w, g])
		print("  第 %d 题 %s：%s" % [quiz["no"], quiz["title"], "对上了" if bad.is_empty() else "对不上"])
		for line in bad.slice(0, 4):
			print(line)
		ok = ok and bad.is_empty()
	return ok
